import Foundation
import Photos
import UIKit

final class PhotoLibraryService {
    private let imageManager = PHCachingImageManager()
    private let calendar = Calendar.current

    func authorizationStatus() -> PHAuthorizationStatus {
        PHPhotoLibrary.authorizationStatus(for: .readWrite)
    }

    func requestAuthorization() async -> PHAuthorizationStatus {
        await PHPhotoLibrary.requestAuthorization(for: .readWrite)
    }

    func scan(progress: @escaping @MainActor (Double, String) -> Void) async -> ScanResults {
        await progress(0.05, "Loading screenshots")
        async let screenshots = fetchScreenshots()

        await progress(0.20, "Loading videos")
        async let largeVideos = fetchLargeVideos()

        await progress(0.35, "Comparing photos")
        async let similarGroups = findSimilarPhotoGroups { value in
            Task { @MainActor in
                progress(0.35 + value * 0.60, "Comparing photos")
            }
        }

        let results = await ScanResults(
            similarGroups: similarGroups,
            screenshots: screenshots,
            largeVideos: largeVideos
        )

        await progress(1.0, "Done")
        return results
    }

    func deleteAssets(localIdentifiers: [String]) async throws {
        let fetchResult = PHAsset.fetchAssets(withLocalIdentifiers: localIdentifiers, options: nil)
        guard fetchResult.count > 0 else { return }

        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.deleteAssets(fetchResult)
        }
    }

    private func fetchScreenshots() async -> [CleanerAsset] {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.predicate = NSPredicate(
            format: "mediaType == %d AND ((mediaSubtypes & %d) != 0)",
            PHAssetMediaType.image.rawValue,
            PHAssetMediaSubtype.photoScreenshot.rawValue
        )

        let fetchResult = PHAsset.fetchAssets(with: options)
        return await makeCleanerAssets(from: fetchResult, limit: 250, thumbnailSize: CGSize(width: 180, height: 180))
    }

    private func fetchLargeVideos() async -> [CleanerAsset] {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "duration", ascending: false)]
        options.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.video.rawValue)

        let fetchResult = PHAsset.fetchAssets(with: options)
        let videos = await makeCleanerAssets(from: fetchResult, limit: 120, thumbnailSize: CGSize(width: 220, height: 140))
        return videos
            .filter { $0.duration >= 20 }
            .sorted { left, right in
                let leftScore = left.duration * Double(left.pixelWidth * left.pixelHeight)
                let rightScore = right.duration * Double(right.pixelWidth * right.pixelHeight)
                return leftScore > rightScore
            }
            .prefix(80)
            .map { $0 }
    }

    private func findSimilarPhotoGroups(progress: @escaping (Double) -> Void) async -> [SimilarAssetGroup] {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.predicate = NSPredicate(
            format: "mediaType == %d AND ((mediaSubtypes & %d) == 0)",
            PHAssetMediaType.image.rawValue,
            PHAssetMediaSubtype.photoScreenshot.rawValue
        )

        let fetchResult = PHAsset.fetchAssets(with: options)
        let count = min(fetchResult.count, 2_000)
        guard count > 1 else { return [] }

        var hashBuckets: [Date: [(asset: PHAsset, hash: UInt64, thumbnail: UIImage)]] = [:]

        for index in 0..<count {
            if index % 40 == 0 {
                progress(Double(index) / Double(count))
            }

            let asset = fetchResult.object(at: index)
            guard let thumbnail = await requestThumbnail(for: asset, targetSize: CGSize(width: 96, height: 96)),
                  let hash = ImageHash.differenceHash(for: thumbnail) else {
                continue
            }

            let day = calendar.startOfDay(for: asset.creationDate ?? .distantPast)
            hashBuckets[day, default: []].append((asset, hash, thumbnail))
        }

        var groups: [SimilarAssetGroup] = []
        var usedIdentifiers = Set<String>()

        for bucket in hashBuckets.values {
            for item in bucket where !usedIdentifiers.contains(item.asset.localIdentifier) {
                var matched = [item]

                for candidate in bucket where candidate.asset.localIdentifier != item.asset.localIdentifier {
                    guard !usedIdentifiers.contains(candidate.asset.localIdentifier) else { continue }
                    if ImageHash.hammingDistance(item.hash, candidate.hash) <= 8 {
                        matched.append(candidate)
                    }
                }

                guard matched.count > 1 else { continue }
                matched.forEach { usedIdentifiers.insert($0.asset.localIdentifier) }

                let cleanerAssets = matched.map {
                    makeCleanerAsset(from: $0.asset, thumbnail: $0.thumbnail)
                }
                groups.append(SimilarAssetGroup(id: UUID().uuidString, assets: cleanerAssets))
            }
        }

        return groups
            .sorted { $0.assets.count > $1.assets.count }
            .prefix(80)
            .map { $0 }
    }

    private func makeCleanerAssets(from fetchResult: PHFetchResult<PHAsset>, limit: Int, thumbnailSize: CGSize) async -> [CleanerAsset] {
        let count = min(fetchResult.count, limit)
        guard count > 0 else { return [] }

        var assets: [CleanerAsset] = []
        assets.reserveCapacity(count)

        for index in 0..<count {
            let phAsset = fetchResult.object(at: index)
            let thumbnail = await requestThumbnail(for: phAsset, targetSize: thumbnailSize)
            let estimatedBytes = phAsset.mediaType == .video ? await estimatedVideoBytes(for: phAsset) : nil
            assets.append(makeCleanerAsset(from: phAsset, thumbnail: thumbnail, estimatedBytes: estimatedBytes))
        }

        return assets
    }

    private func makeCleanerAsset(from asset: PHAsset, thumbnail: UIImage?, estimatedBytes: Int64? = nil) -> CleanerAsset {
        CleanerAsset(
            id: asset.localIdentifier,
            localIdentifier: asset.localIdentifier,
            mediaType: asset.mediaType,
            creationDate: asset.creationDate,
            pixelWidth: asset.pixelWidth,
            pixelHeight: asset.pixelHeight,
            duration: asset.duration,
            estimatedBytes: estimatedBytes,
            thumbnail: thumbnail
        )
    }

    private func requestThumbnail(for asset: PHAsset, targetSize: CGSize) async -> UIImage? {
        await withCheckedContinuation { continuation in
            var didResume = false
            let options = PHImageRequestOptions()
            options.deliveryMode = .fastFormat
            options.resizeMode = .fast
            options.isNetworkAccessAllowed = false
            options.isSynchronous = false

            imageManager.requestImage(
                for: asset,
                targetSize: targetSize,
                contentMode: .aspectFill,
                options: options
            ) { image, _ in
                guard !didResume else { return }
                didResume = true
                continuation.resume(returning: image)
            }
        }
    }

    private func estimatedVideoBytes(for asset: PHAsset) async -> Int64? {
        guard let resource = PHAssetResource.assetResources(for: asset).first else { return nil }

        return await withCheckedContinuation { continuation in
            var byteCount: Int64 = 0
            var didResume = false
            let options = PHAssetResourceRequestOptions()
            options.isNetworkAccessAllowed = false

            PHAssetResourceManager.default().requestData(
                for: resource,
                options: options,
                dataReceivedHandler: { data in
                    guard !didResume else { return }
                    byteCount += Int64(data.count)
                    if byteCount > 350_000_000, !didResume {
                        didResume = true
                        continuation.resume(returning: byteCount)
                    }
                },
                completionHandler: { error in
                    guard !didResume else { return }
                    didResume = true
                    if error == nil {
                        continuation.resume(returning: byteCount)
                    } else {
                        continuation.resume(returning: nil)
                    }
                }
            )
        }
    }
}
