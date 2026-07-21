import Photos
import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = PhotoCleanerViewModel()

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.canScan {
                    ScanDashboardView(viewModel: viewModel)
                } else {
                    PermissionView(viewModel: viewModel)
                }
            }
            .navigationTitle("Photo Cleaner")
            .toolbar {
                if viewModel.canScan {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            Task { await viewModel.scan() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                        .disabled(viewModel.isScanning)
                    }
                }
            }
        }
    }
}

private struct PermissionView: View {
    @ObservedObject var viewModel: PhotoCleanerViewModel

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 60, weight: .semibold))
                .foregroundStyle(.blue)

            VStack(spacing: 10) {
                Text("Clean your camera roll")
                    .font(.title2.weight(.semibold))

                Text("The app scans photos on this iPhone. Nothing is uploaded.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }

            Button {
                viewModel.requestAccess()
            } label: {
                Label("Allow Photos Access", systemImage: "lock.open")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.horizontal)
        }
        .padding()
    }
}

private struct ScanDashboardView: View {
    @ObservedObject var viewModel: PhotoCleanerViewModel

    var body: some View {
        List {
            Section {
                if viewModel.isScanning {
                    VStack(alignment: .leading, spacing: 10) {
                        ProgressView(value: viewModel.progress)
                        Text(viewModel.progressMessage)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 8)
                } else {
                    Button {
                        Task { await viewModel.scan() }
                    } label: {
                        Label(viewModel.didFinishFirstScan ? "Scan Again" : "Start Scan", systemImage: "sparkle.magnifyingglass")
                    }
                }
            }

            if let errorMessage = viewModel.errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }

            if viewModel.didFinishFirstScan {
                Section {
                    CategoryRow(
                        category: .similarPhotos,
                        count: viewModel.results.similarGroups.reduce(0) { $0 + $1.assets.count },
                        destination: SimilarGroupsView(viewModel: viewModel)
                    )

                    CategoryRow(
                        category: .screenshots,
                        count: viewModel.results.screenshots.count,
                        destination: AssetGridView(title: "Screenshots", assets: viewModel.results.screenshots, viewModel: viewModel)
                    )

                    CategoryRow(
                        category: .largeVideos,
                        count: viewModel.results.largeVideos.count,
                        destination: AssetGridView(title: "Large Videos", assets: viewModel.results.largeVideos, viewModel: viewModel)
                    )
                }

                Section {
                    HStack {
                        Text("\(viewModel.selectedCount) selected")
                        Spacer()
                        Button("Clear") {
                            viewModel.clearSelection()
                        }
                        .disabled(viewModel.selectedCount == 0)
                    }

                    Button(role: .destructive) {
                        viewModel.deleteSelected()
                    } label: {
                        Label("Delete Selected", systemImage: "trash")
                    }
                    .disabled(viewModel.selectedCount == 0)
                }
            }
        }
    }
}

private struct CategoryRow<Destination: View>: View {
    let category: CleanerCategory
    let count: Int
    let destination: Destination

    var body: some View {
        NavigationLink {
            destination
        } label: {
            HStack(spacing: 14) {
                Image(systemName: category.systemImage)
                    .frame(width: 28)
                    .foregroundStyle(.blue)

                VStack(alignment: .leading, spacing: 3) {
                    Text(category.title)
                        .font(.headline)
                    Text(category.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text("\(count)")
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(count == 0 ? .secondary : .primary)
            }
        }
    }
}

private struct SimilarGroupsView: View {
    @ObservedObject var viewModel: PhotoCleanerViewModel

    var body: some View {
        List {
            ForEach(viewModel.results.similarGroups) { group in
                Section("\(group.assets.count) similar photos") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(group.assets) { asset in
                                AssetTile(asset: asset, isSelected: viewModel.selectedAssetIDs.contains(asset.id)) {
                                    viewModel.toggleSelection(for: asset)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
        .navigationTitle("Similar Photos")
    }
}

private struct AssetGridView: View {
    let title: String
    let assets: [CleanerAsset]
    @ObservedObject var viewModel: PhotoCleanerViewModel

    private let columns = [
        GridItem(.adaptive(minimum: 110), spacing: 12)
    ]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(assets) { asset in
                    AssetTile(asset: asset, isSelected: viewModel.selectedAssetIDs.contains(asset.id)) {
                        viewModel.toggleSelection(for: asset)
                    }
                }
            }
            .padding()
        }
        .navigationTitle(title)
    }
}

private struct AssetTile: View {
    let asset: CleanerAsset
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            ZStack(alignment: .topTrailing) {
                Group {
                    if let thumbnail = asset.thumbnail {
                        Image(uiImage: thumbnail)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Rectangle()
                            .fill(.quaternary)
                            .overlay {
                                Image(systemName: "photo")
                                    .foregroundStyle(.secondary)
                            }
                    }
                }
                .frame(width: 112, height: 112)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 8))

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? .blue : .white)
                    .shadow(radius: 2)
                    .padding(6)

                VStack {
                    Spacer()
                    HStack {
                        Text(asset.storageText)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(.black.opacity(0.55), in: Capsule())
                        Spacer()
                    }
                    .padding(6)
                }
                .frame(width: 112, height: 112)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isSelected ? "Selected asset" : "Asset")
    }
}

#Preview {
    ContentView()
}
