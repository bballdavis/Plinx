import PlinxCore
import PlinxUI
import SwiftUI
import UIKit

#if !os(tvOS)
struct PlinxLibraryRecommendedContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.horizontalSizeClass) private var sizeClass

    @State var model: PlinxLibraryRecommendedModel
    let onSelectMedia: (MediaDisplayItem) -> Void
    let onLongPressMedia: (MediaDisplayItem) -> Void
    let topContent: AnyView
    let overrideLayout: (Hub) -> MediaCarousel.Layout?
    let onViewAllHub: (Hub) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                topContent
                recommendedContent
            }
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

    private var recommendedContent: some View {
        VStack(alignment: .leading, spacing: 24) {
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

            if model.errorMessage != nil, !model.hasContent {
                PlinxStateView(.error, onRetry: { Task { await model.reload() } })
            } else if !model.hasContent, !model.isLoading, model.errorMessage == nil {
                PlinxStateView(.empty)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, libraryContentTopInset)
        .padding(.bottom, 20)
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
        // Like Home's rows, the rail runs to the display edges, under the side
        // status area of an open iPhone Duo, while its first card keeps the
        // page margin.
        .railBleed(pageMargin: 16)
        .mouseDragScrolling()
    }

    private func carouselSpacing(for layout: MediaCarousel.Layout) -> CGFloat {
        switch layout {
        case .portrait: 12
        case .landscape: 16
        }
    }

    private func recommendedCard(_ media: MediaDisplayItem, layout: MediaCarousel.Layout) -> some View {
        let shape: PlinxCardShape = layout == .landscape ? .landscape : .poster
        return MediaItemCard(
            media: media,
            shape: shape,
            width: LayoutMetrics.cardSize(for: layout, sizeClass: sizeClass).width,
            onTap: { onSelectMedia(media) },
            onLongPress: { onLongPressMedia(media) }
        )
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

/// Gap between the header's bottom padding and a library tab's content. The
/// header itself comes first in each tab's scroll view, outside this padding,
/// so it never moves when the child switches tabs.
let libraryContentTopInset: CGFloat = 6

/// The width left for grid columns inside the scroll view's horizontal padding.
/// Before the first layout pass reports a width, fall back to the screen width
/// so the first frame already uses the final column count. Shared by Browse,
/// Collections and the "see all" page (`PlinxHubDetailView`).
@MainActor
func libraryGridAvailableWidth(containerWidth: CGFloat) -> CGFloat {
    let width = containerWidth > 0 ? containerWidth : UIScreen.main.bounds.width
    return max(width - libraryGridHorizontalPadding * 2, 0)
}

extension View {
    /// Holds a library grid page to the width its container offers and reports
    /// that width for the grid's columns. A scroll view grows to fit content
    /// wider than its container, so a grid sized from a guess (such as the
    /// screen width before the first layout pass) could widen its own scroll
    /// view and keep measuring that wider width. On an open iPhone Duo, whose
    /// content sits beside the side status area, that pushed the page header
    /// and first column off the leading edge.
    func libraryGridPageWidth(_ width: Binding<CGFloat>) -> some View {
        GeometryReader { proxy in
            self
                .frame(width: proxy.size.width, height: proxy.size.height)
                .onChange(of: proxy.size.width, initial: true) { _, newWidth in
                    width.wrappedValue = newWidth
                }
        }
    }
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
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear
                        .frame(height: 0)
                        .id(Self.topAnchor)

                    topContent

                    browseContent(listing)
                }
            }
            .onChange(of: viewModel.scrollResetID) { _, _ in
                proxy.scrollTo(Self.topAnchor, anchor: .top)
            }
        }
        .libraryGridPageWidth($gridContainerWidth)
        .overlay {
            browseState(listing)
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

    private func browseContent(_ listing: PlinxLibraryBrowseListing) -> some View {
        VStack(alignment: .leading, spacing: 16) {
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
                    PlinxMediaCard.placeholder(shape: usesLandscapeCards ? .landscape : .poster, width: cardWidth)
                        .task(id: nextIndex) {
                            viewModel.itemAppeared(at: nextIndex)
                        }
                }
            }
            .frame(width: gridMetrics.contentWidth)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, libraryGridHorizontalPadding)
        .padding(.top, libraryContentTopInset)
        .padding(.bottom, 24)
    }

    @ViewBuilder
    private func browseState(_ listing: PlinxLibraryBrowseListing) -> some View {
        if viewModel.isLoading, listing.items.isEmpty {
            PlinxLoadingStateView(
                role: .content,
                label: LocalizedStringResource(
                    "library.browse.loading",
                    table: "Plinx"
                )
            )
        } else if viewModel.errorMessage != nil, listing.items.isEmpty {
            PlinxStateView(.error, onRetry: { Task { await viewModel.refresh() } })
        } else if listing.items.isEmpty, listing.nextIndex == nil, !viewModel.isLoading {
            PlinxStateView(.empty)
        }
    }

    private static let topAnchor = "plinx.library.browse.top"

    @ViewBuilder
    private func browseCard(_ item: LibraryBrowseItem) -> some View {
        switch item {
        case let .media(media):
            MediaItemCard(
                media: media,
                shape: usesLandscapeCards ? .landscape : .poster,
                width: cardWidth,
                onTap: { onSelectMedia(media) },
                onLongPress: { onLongPressMedia(media) }
            )
        case let .folder(folder):
            MediaFolderCard(title: folder.title, width: cardWidth, height: cardHeight) {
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
            VStack(alignment: .leading, spacing: 0) {
                topContent

                LazyVGrid(columns: libraryGridColumns(gridMetrics), spacing: 16) {
                    ForEach(viewModel.items) { media in
                        MediaItemCard(
                            media: media,
                            shape: .poster,
                            width: gridMetrics.cardWidth,
                            onTap: { onSelectMedia(media) },
                            onLongPress: { onLongPressMedia(media) }
                        )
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
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, libraryGridHorizontalPadding)
                .padding(.top, libraryContentTopInset)
                .padding(.bottom, 24)
            }
        }
        .libraryGridPageWidth($gridContainerWidth)
        .overlay {
            if viewModel.isLoading, viewModel.items.isEmpty {
                PlinxLoadingStateView(
                    role: .content,
                    label: LocalizedStringResource(
                        "library.browse.loading",
                        table: "Plinx"
                    )
                )
            } else if viewModel.errorMessage != nil, viewModel.items.isEmpty {
                PlinxStateView(.error, onRetry: { Task { await viewModel.reload() } })
            } else if viewModel.items.isEmpty {
                PlinxStateView(.empty)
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
