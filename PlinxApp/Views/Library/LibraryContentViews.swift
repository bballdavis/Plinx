import PlinxCore
import PlinxUI
import SwiftUI
import UIKit

#if !os(tvOS)
struct PlinxLibraryRecommendedContentView: View {
    @Environment(\.scenePhase) private var scenePhase

    @State var model: PlinxLibraryRecommendedModel
    let onSelectMedia: (MediaDisplayItem) -> Void
    let onLongPressMedia: (MediaDisplayItem) -> Void
    let topContent: AnyView
    let overrideLayout: (Hub) -> MediaCarousel.Layout?
    let onViewAllHub: (Hub) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                topContent

                ForEach(model.hubs) { hub in
                    if hub.hasItems {
                        PlinxLibraryHubSection(
                            title: hub.title,
                            accessibilityID: hub.id,
                            onViewAll: hub.canOpenDetail ? { onViewAllHub(hub) } : nil
                        ) {
                            carousel(for: hub)
                        }
                    }
                }

                if model.isLoading, !model.hasContent {
                    PlinxLoadingStateView(
                        role: .content,
                        label: LocalizedStringResource(
                            "library.recommended.loading",
                            table: "Plinx"
                        )
                    )
                        .frame(maxWidth: .infinity)
                }

                if let errorMessage = model.errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                } else if !model.hasContent, !model.isLoading {
                    Text("common.empty.nothingToShow")
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 16)
            // Same top inset as Browse and Collections, so the header does
            // not shift when switching tabs.
            .padding(.top, 16)
            .padding(.bottom, 20)
        }
        .task {
            await model.load()
        }
        .onAppear {
            Task { await model.refreshIfNeeded() }
        }
        .onChange(of: scenePhase) { _, newValue in
            guard newValue == .active else { return }
            Task { await model.refreshIfNeeded() }
        }
    }

    private func carousel(for hub: Hub) -> some View {
        let resolvedLayout = layout(for: hub)
        return ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: carouselSpacing(for: resolvedLayout)) {
                ForEach(hub.items) { media in
                    recommendedCard(media, layout: resolvedLayout)
                }
            }
            .padding(.horizontal, 2)
        }
        .mouseDragScrolling()
    }

    private func carouselSpacing(for layout: MediaCarousel.Layout) -> CGFloat {
        switch layout {
        case .portrait: 12
        case .landscape: 16
        }
    }

    @ViewBuilder
    private func recommendedCard(_ media: MediaDisplayItem, layout: MediaCarousel.Layout) -> some View {
        switch layout {
        case .portrait:
            PlinxLibraryPortraitMediaCard(media: media, showsLabels: true) {
                onSelectMedia(media)
            }
            .plinxQuickActionLongPress { onLongPressMedia(media) }
        case .landscape:
            PlinxLibraryLandscapeMediaCard(media: media, showsLabels: true) {
                onSelectMedia(media)
            }
            .plinxQuickActionLongPress { onLongPressMedia(media) }
        }
    }

    private func layout(for hub: Hub) -> MediaCarousel.Layout {
        if let override = overrideLayout(hub) {
            return override
        }
        let identifier = hub.id.lowercased()
        return PlinxLibraryRecommendedModel.landscapeHubIdentifiers.contains(where: identifier.contains)
            ? .landscape
            : .portrait
    }
}

let libraryGridHorizontalPadding: CGFloat = 16

/// The width left for grid columns inside the scroll view's horizontal padding.
/// Before the first layout pass reports a width, fall back to the screen width
/// so the first frame already uses the final column count. Shared by Browse,
/// Collections and the "see all" page (`PlinxHubDetailView`).
@MainActor
func libraryGridAvailableWidth(containerWidth: CGFloat) -> CGFloat {
    let width = containerWidth > 0 ? containerWidth : UIScreen.main.bounds.width
    return max(width - libraryGridHorizontalPadding * 2, 0)
}

func libraryGridColumns(_ metrics: LibraryCardLayoutPolicy.GridMetrics) -> [GridItem] {
    Array(
        repeating: GridItem(.fixed(metrics.cardWidth), spacing: metrics.spacing, alignment: .top),
        count: metrics.columnCount
    )
}

struct PlinxLibraryBrowseContentView: View {
    @Environment(MediaServices.self) private var mediaServices: MediaServices?

    @State var viewModel: LibraryBrowseViewModel
    let onSelectMedia: (MediaDisplayItem) -> Void
    let onLongPressMedia: (MediaDisplayItem) -> Void
    let topContent: AnyView
    let usesLandscapeCards: Bool

    @State private var gridContainerWidth: CGFloat = 0

    private var gridMetrics: LibraryCardLayoutPolicy.GridMetrics {
        LibraryCardLayoutPolicy.gridMetrics(
            availableWidth: libraryGridAvailableWidth(containerWidth: gridContainerWidth),
            usesLandscapeCards: usesLandscapeCards
        )
    }

    private var cardWidth: CGFloat {
        gridMetrics.cardWidth
    }

    private var cardHeight: CGFloat? {
        usesLandscapeCards ? cardWidth * 9 / 16 : nil
    }

    private var currentListing: PlinxLibraryBrowseListing {
        PlinxLibraryBrowseListing(
            itemsByIndex: viewModel.itemsByIndex,
            totalItemCount: viewModel.totalItemCount,
            library: viewModel.library
        )
    }

    var body: some View {
        let listing = currentListing

        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Color.clear
                        .frame(height: 0)
                        .id(Self.topAnchor)

                    topContent

                    if viewModel.canNavigateBack {
                        PlinxChromeButton(systemImage: "chevron.left") {
                            viewModel.navigateBack()
                        }
                        .accessibilityLabel(Text("library.browse.folders.back"))
                    }

                    LazyVGrid(columns: libraryGridColumns(gridMetrics), spacing: 16) {
                        ForEach(listing.items) { item in
                            browseCard(item)
                        }

                        if let nextIndex = listing.nextIndex {
                            PlinxLibraryCardPlaceholder(width: cardWidth, usesLandscapeCard: usesLandscapeCards)
                                .task(id: nextIndex) {
                                    viewModel.itemAppeared(at: nextIndex)
                                }
                        }
                    }
                    .frame(width: gridMetrics.contentWidth)
                    .frame(maxWidth: .infinity, alignment: .center)
                }
                .padding(.horizontal, libraryGridHorizontalPadding)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
            .onChange(of: viewModel.scrollResetID) { _, _ in
                proxy.scrollTo(Self.topAnchor, anchor: .top)
            }
        }
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { gridContainerWidth = $0 }
        .overlay {
            if viewModel.isLoading, listing.items.isEmpty {
                PlinxLoadingStateView(
                    role: .content,
                    label: LocalizedStringResource(
                        "library.browse.loading",
                        table: "Plinx"
                    )
                )
            } else if let errorMessage = viewModel.errorMessage, listing.items.isEmpty {
                ContentUnavailableView(
                    errorMessage,
                    systemImage: "exclamationmark.triangle.fill",
                    description: Text("common.errors.tryAgainLater")
                )
                .symbolRenderingMode(.multicolor)
            } else if listing.items.isEmpty, listing.nextIndex == nil, !viewModel.isLoading {
                ContentUnavailableView(
                    "library.browse.empty.title",
                    systemImage: "square.grid.2x2.fill",
                    description: Text("library.browse.empty.description")
                )
            }
        }
        .task {
            // Plinx has no folder-tree view; a tree saved on this device falls back to the grid.
            if viewModel.isFolderTreeActive {
                viewModel.toggleFolderTree()
            } else {
                await viewModel.load()
            }
        }
        .onChange(of: mediaServices?.deletedMediaIDs) { _, deletedIDs in
            viewModel.removeDeletedItems(ids: deletedIDs ?? [])
        }
        .onChange(of: viewModel.isServerUnreachable) { _, _ in
            viewModel.connectionChanged()
        }
    }

    private static let topAnchor = "plinx.library.browse.top"

    @ViewBuilder
    private func browseCard(_ item: LibraryBrowseItem) -> some View {
        switch item {
        case let .media(media):
            if usesLandscapeCards {
                PlinxLibraryLandscapeMediaCard(media: media, width: cardWidth, showsLabels: true) {
                    onSelectMedia(media)
                }
                .plinxQuickActionLongPress { onLongPressMedia(media) }
            } else {
                PlinxLibraryPortraitMediaCard(media: media, width: cardWidth, showsLabels: true) {
                    onSelectMedia(media)
                }
                .plinxQuickActionLongPress { onLongPressMedia(media) }
            }
        case let .folder(folder):
            FolderCard(
                title: folder.title,
                height: cardHeight,
                width: cardWidth,
                showsLabels: true
            ) {
                viewModel.enterFolder(folder)
            }
        }
    }
}

struct PlinxLibraryCollectionsContentView: View {
    @Environment(\.scenePhase) private var scenePhase

    @State var viewModel: LibraryCollectionsViewModel
    let onSelectMedia: (MediaDisplayItem) -> Void
    let onLongPressMedia: (MediaDisplayItem) -> Void
    let topContent: AnyView

    @State private var gridContainerWidth: CGFloat = 0

    private var gridMetrics: LibraryCardLayoutPolicy.GridMetrics {
        LibraryCardLayoutPolicy.gridMetrics(
            availableWidth: libraryGridAvailableWidth(containerWidth: gridContainerWidth),
            usesLandscapeCards: false
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                topContent

                LazyVGrid(columns: libraryGridColumns(gridMetrics), spacing: 16) {
                    ForEach(viewModel.items) { media in
                        PlinxLibraryPortraitMediaCard(media: media, width: gridMetrics.cardWidth, showsLabels: true) {
                            onSelectMedia(media)
                        }
                        .plinxQuickActionLongPress { onLongPressMedia(media) }
                        .task {
                            if media == viewModel.items.last {
                                await viewModel.loadMore()
                            }
                        }
                    }

                    if viewModel.isLoadingMore {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(width: gridMetrics.contentWidth)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .padding(.horizontal, libraryGridHorizontalPadding)
            .padding(.top, 16)
        }
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { gridContainerWidth = $0 }
        .overlay {
            if viewModel.isLoading, viewModel.items.isEmpty {
                PlinxLoadingStateView(
                    role: .content,
                    label: LocalizedStringResource(
                        "library.browse.loading",
                        table: "Plinx"
                    )
                )
            } else if let errorMessage = viewModel.errorMessage, viewModel.items.isEmpty {
                ContentUnavailableView(
                    errorMessage,
                    systemImage: "exclamationmark.triangle.fill",
                    description: Text("common.errors.tryAgainLater")
                )
                .symbolRenderingMode(.multicolor)
            } else if viewModel.items.isEmpty {
                ContentUnavailableView(
                    "library.browse.empty.title",
                    systemImage: "square.grid.2x2.fill",
                    description: Text("library.browse.empty.description")
                )
            }
        }
        .task {
            await viewModel.load()
        }
        .onAppear {
            Task { await viewModel.refreshIfNeeded() }
        }
        .onChange(of: scenePhase) { _, newValue in
            guard newValue == .active else { return }
            Task { await viewModel.refreshIfNeeded() }
        }
    }
}
#endif
