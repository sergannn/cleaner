import Foundation
import Photos

@MainActor
final class PhotoCleanerViewModel: ObservableObject {
    @Published var authorizationStatus: PHAuthorizationStatus
    @Published var results = ScanResults()
    @Published var isScanning = false
    @Published var progress = 0.0
    @Published var progressMessage = "Ready"
    @Published var selectedAssetIDs = Set<String>()
    @Published var errorMessage: String?
    @Published var didFinishFirstScan = false

    private let service = PhotoLibraryService()

    init() {
        authorizationStatus = service.authorizationStatus()
    }

    var canScan: Bool {
        authorizationStatus == .authorized || authorizationStatus == .limited
    }

    var selectedCount: Int {
        selectedAssetIDs.count
    }

    func requestAccess() {
        Task {
            authorizationStatus = await service.requestAuthorization()
            if canScan {
                await scan()
            }
        }
    }

    func scan() async {
        guard canScan, !isScanning else { return }

        isScanning = true
        progress = 0
        progressMessage = "Starting"
        selectedAssetIDs.removeAll()
        errorMessage = nil

        results = await service.scan { [weak self] value, message in
            self?.progress = value
            self?.progressMessage = message
        }

        preselectRecommendedAssets()
        didFinishFirstScan = true
        isScanning = false
    }

    func toggleSelection(for asset: CleanerAsset) {
        if selectedAssetIDs.contains(asset.id) {
            selectedAssetIDs.remove(asset.id)
        } else {
            selectedAssetIDs.insert(asset.id)
        }
    }

    func selectAllScreenshots() {
        results.screenshots.forEach { selectedAssetIDs.insert($0.id) }
    }

    func clearSelection() {
        selectedAssetIDs.removeAll()
    }

    func deleteSelected() {
        let ids = Array(selectedAssetIDs)
        guard !ids.isEmpty else { return }

        Task {
            do {
                try await service.deleteAssets(localIdentifiers: ids)
                removeDeletedAssets(ids: Set(ids))
                selectedAssetIDs.removeAll()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func preselectRecommendedAssets() {
        for group in results.similarGroups {
            group.removableAssets.forEach { selectedAssetIDs.insert($0.id) }
        }
    }

    private func removeDeletedAssets(ids: Set<String>) {
        results.screenshots.removeAll { ids.contains($0.id) }
        results.largeVideos.removeAll { ids.contains($0.id) }
        results.similarGroups = results.similarGroups.compactMap { group in
            let remaining = group.assets.filter { !ids.contains($0.id) }
            return remaining.count > 1 ? SimilarAssetGroup(id: group.id, assets: remaining) : nil
        }
    }
}
