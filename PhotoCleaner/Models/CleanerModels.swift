import Foundation
import Photos
import UIKit

enum CleanerCategory: String, CaseIterable, Identifiable {
    case similarPhotos
    case screenshots
    case largeVideos

    var id: String { rawValue }

    var title: String {
        switch self {
        case .similarPhotos: return "Similar"
        case .screenshots: return "Screenshots"
        case .largeVideos: return "Large Videos"
        }
    }

    var subtitle: String {
        switch self {
        case .similarPhotos: return "Review near-duplicate shots"
        case .screenshots: return "Old screenshots are easy wins"
        case .largeVideos: return "Long clips usually save the most space"
        }
    }

    var systemImage: String {
        switch self {
        case .similarPhotos: return "rectangle.stack"
        case .screenshots: return "iphone"
        case .largeVideos: return "video"
        }
    }
}

struct CleanerAsset: Identifiable {
    let id: String
    let localIdentifier: String
    let mediaType: PHAssetMediaType
    let creationDate: Date?
    let pixelWidth: Int
    let pixelHeight: Int
    let duration: TimeInterval
    let estimatedBytes: Int64?
    var thumbnail: UIImage?

    var megapixels: Double {
        Double(pixelWidth * pixelHeight) / 1_000_000
    }

    var detailText: String {
        if mediaType == .video {
            let minutes = Int(duration / 60)
            let seconds = Int(duration.truncatingRemainder(dividingBy: 60))
            return "\(minutes)m \(seconds)s"
        }

        return String(format: "%.1f MP", megapixels)
    }

    var storageText: String {
        guard let estimatedBytes else { return detailText }
        return ByteCountFormatter.string(fromByteCount: estimatedBytes, countStyle: .file)
    }
}

struct SimilarAssetGroup: Identifiable {
    let id: String
    var assets: [CleanerAsset]

    var keepCandidateID: String? {
        assets.max { left, right in
            if left.megapixels == right.megapixels {
                return (left.creationDate ?? .distantPast) < (right.creationDate ?? .distantPast)
            }
            return left.megapixels < right.megapixels
        }?.id
    }

    var removableAssets: [CleanerAsset] {
        guard let keepCandidateID else { return assets }
        return assets.filter { $0.id != keepCandidateID }
    }
}

struct ScanResults {
    var similarGroups: [SimilarAssetGroup] = []
    var screenshots: [CleanerAsset] = []
    var largeVideos: [CleanerAsset] = []

    var isEmpty: Bool {
        similarGroups.isEmpty && screenshots.isEmpty && largeVideos.isEmpty
    }
}
