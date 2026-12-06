import PlinxCore
import PlinxUI
import SwiftUI

#if os(tvOS)
// Apple TV library pages. Their rows sit in `SharedTvBrowsePageLayout`'s rows region, which starts on the leading
// content edge (the safe area, `LayoutMetrics.tvContentEdgeInset`) and runs on to the screen's trailing edge, so rails
// can run past it. Section titles and first cards therefore add no leading inset; `PlinxLibraryDetailView` ends the
// grids on the trailing content edge, and a rail's scrolled-to-end content stops on it.

/// The cards of a library's Recommended rails on Apple TV, and the See all card that ends a rail.
enum LibraryTVRailLayout {
    static func cardShape(for layout: MediaCarousel.Layout) -> PlinxCardShape {
        layout == .landscape ? .landscape : .poster
    }

    static func cardWidth(for layout: MediaCarousel.Layout) -> CGFloat {
        LayoutMetrics.cardSize(for: layout, sizeClass: nil).width
    }

    /// The See all card's tile: exactly the rail's card artwork, so it stands where the next card would.
    static func seeAllArtworkSize(for layout: MediaCarousel.Layout) -> CGSize {
        PlinxSeeAllCard.artworkSize(shape: cardShape(for: layout), width: cardWidth(for: layout))
    }

    /// Whether a hub's rail ends with the See all card: the hub can open its page of everything in it, the rule
    /// iPhone and iPad follow for the row's View all.
    static func showsSeeAllCard(for hub: Hub) -> Bool {
        hub.canOpenDetail
    }
}

struct PlinxLibraryRecommendedRowsView: View {
    @Environment(MediaFocusModel.self) private var focusModel

    @State var viewModel: PlinxLibraryRecommendedModel
    @Binding var heroMedia: MediaItem?
    let usesLandscapeCards: Bool
    let onSelectMedia: (MediaDisplayItem) -> Void
    let onLongPressMedia: (MediaDisplayItem) -> Void
    /// Opens a hub's page of everything in it, from the See all card that ends its rail.
    let onViewAllHub: (Hub) -> Void

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 14) {
            ForEach(viewModel.hubs) { hub in
                if hub.hasItems {
                    hubSection(hub)
                }
            }

            // The rails run past the trailing content edge; the page's states center between the two edges.
            Group {
                if viewModel.isLoading, !viewModel.hasContent {
                    PlinxLoadingStateView(
                        role: .content,
                        label: LocalizedStringResource(
                            "library.recommended.loading",
                            table: "Plinx"
                        )
                    )
                        .frame(maxWidth: .infinity)
                }

                if viewModel.errorMessage != nil, !viewModel.hasContent {
                    PlinxStateView(.error, onRetry: { Task { await viewModel.reload() } })
                } else if !viewModel.hasContent, !viewModel.isLoading, viewModel.errorMessage == nil {
                    PlinxStateView(.empty)
                }
            }
            .padding(.trailing, LayoutMetrics.tvContentEdgeInset)
        }
        .task {
            await viewModel.load()
        }
        .onChange(of: focusModel.focusedMedia?.id) { _, _ in
            updateHeroMedia()
        }
        .onChange(of: viewModel.hubs.count) { _, _ in
            updateHeroMedia()
        }
        .onAppear {
            updateHeroMedia()
            updateInitialFocus()
        }
    }

    /// A row: the hub's own title as a section title, as on Home and Discover (no accent underline), then its rail,
    /// both starting on the content edge.
    private func hubSection(_ hub: Hub) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(hub.title)
                .font(.sectionTitle)
                .foregroundStyle(.textPrimary)
                .lineLimit(1)
                // A long title truncates at the trailing content edge, though its rail runs on past it.
                .padding(.trailing, LayoutMetrics.tvContentEdgeInset)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(LibraryHubIdentifiers.title(hubID: hub.id))

            PlinxLibraryRail(
                layout: shouldUseLandscape(for: hub) ? .landscape : .portrait,
                items: hub.items,
                seeAll: LibraryTVRailLayout.showsSeeAllCard(for: hub)
                    ? PlinxLibraryRailSeeAll(
                        rowTitle: hub.title,
                        accessibilityIdentifier: LibraryHubIdentifiers.viewAll(hubID: hub.id),
                        action: { onViewAllHub(hub) }
                    )
                    : nil,
                onSelectMedia: onSelectMedia,
                onLongPressMedia: onLongPressMedia
            )
        }
    }

    private func shouldUseLandscape(for hub: Hub) -> Bool {
        if usesLandscapeCards {
            return true
        }
        let identifier = hub.id.lowercased()
        return PlinxLibraryRecommendedModel.landscapeHubIdentifiers.contains { identifier.contains($0) }
    }

    private var defaultHeroMedia: MediaItem? {
        for hub in viewModel.hubs where hub.hasItems {
            if let item = hub.items.compactMap(\.playableItem).first {
                return item
            }
        }
        return nil
    }

    private func isShown(_ media: MediaItem) -> Bool {
        viewModel.hubs.contains { hub in hub.items.contains { $0.playableItem?.id == media.id } }
    }

    private func updateHeroMedia() {
        // Focus left on another screen (Home, another library) never takes this page's hero.
        if let focused = focusModel.focusedMedia, isShown(focused) {
            if heroMedia?.id != focused.id {
                heroMedia = focused
            }
            return
        }

        if heroMedia == nil {
            heroMedia = defaultHeroMedia
        }
    }

    private func updateInitialFocus() {
        guard focusModel.focusedMedia.map(isShown) != true else { return }
        if let initial = heroMedia ?? defaultHeroMedia {
            focusModel.focusedMedia = initial
        }
    }
}

/// The See all card that ends a Recommended rail: the row it opens, its identifier and its action.
private struct PlinxLibraryRailSeeAll {
    /// The row's title, which VoiceOver reads as the card's name: every rail ends with a card labelled See all.
    let rowTitle: String
    let accessibilityIdentifier: String
    let action: () -> Void
}

/// A Recommended rail: the hub's cards at the rail card size of its layout, from the leading content edge on past the
/// trailing one, then, when the hub opens a page of everything in it, the See all card where the next card would
/// stand, as large as the cards' artwork and top-aligned with it. The rail is one focus section, so Up and Down move
/// between rails from any card, the See all card included.
private struct PlinxLibraryRail: View {
    let layout: MediaCarousel.Layout
    let items: [MediaDisplayItem]
    let seeAll: PlinxLibraryRailSeeAll?
    let onSelectMedia: (MediaDisplayItem) -> Void
    let onLongPressMedia: (MediaDisplayItem) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: LayoutMetrics.railSpacing(for: layout)) {
                ForEach(items, id: \.id) { media in
                    MediaItemCard(
                        media: media,
                        shape: LibraryTVRailLayout.cardShape(for: layout),
                        width: LibraryTVRailLayout.cardWidth(for: layout),
                        onTap: { onSelectMedia(media) },
                        onLongPress: { onLongPressMedia(media) }
                    )
                }

                if let seeAll {
                    PlinxSeeAllCard(
                        artworkSize: LibraryTVRailLayout.seeAllArtworkSize(for: layout),
                        title: Text("discover.seeAll", tableName: "Plinx"),
                        accessibilityIdentifier: seeAll.accessibilityIdentifier,
                        action: seeAll.action
                    )
                    // VoiceOver names the row the card opens, as the row title's View all does on iPhone and iPad,
                    // with the card's own label as the hint.
                    .accessibilityLabel(Text(seeAll.rowTitle))
                    .accessibilityHint(Text("discover.seeAll", tableName: "Plinx"))
                }
            }
            .padding(.vertical, LayoutMetrics.railVerticalInset)
            // Scrolled to its end, the last card stops on the trailing content edge.
            .padding(.trailing, LayoutMetrics.tvContentEdgeInset)
        }
        .mouseDragScrolling()
        .scrollClipDisabled()
        .focusSection()
    }
}

/// The choices a library's Type or Sort chip opens, in a row under the library's chips row.
enum PlinxLibraryBrowsePanel {
    case type
    case sort
}

/// A library's Browse controls on Apple TV: Back out of a folder, Type, Filters and Sort. They follow the tab chips
/// in the library's one chips row (`PlinxLibraryDetailView`), as Discover's My asks follows its chips, and keep the
/// Plinx chip focus instead of the bright tvOS plate. Type and Sort open `PlinxLibraryBrowseOptionsRow`; Filters
/// opens the shared filter form, which covers both Plex and Jellyfin libraries.
struct PlinxLibraryBrowseControlChips: View {
    let viewModel: LibraryBrowseViewModel
    @Binding var activePanel: PlinxLibraryBrowsePanel?
    @Binding var isFiltersPresented: Bool
    /// Up from a chip returns to the shell's Library destination, as it does from the tab chips.
    let onMoveUp: () -> Void

    private var controls: LibraryBrowseControlsViewModel {
        viewModel.controls
    }

    var body: some View {
        HStack(spacing: LayoutMetrics.chipSpacing) {
            if viewModel.canNavigateBack {
                chip(
                    title: String(localized: "library.browse.folders.back"),
                    systemImage: "chevron.left",
                    isSelected: false,
                    action: viewModel.navigateBack
                )
            }

            if controls.hasDisplayTypes {
                chip(
                    title: controls.typeTitle,
                    systemImage: "square.grid.2x2",
                    isSelected: false,
                    isOpen: activePanel == .type
                ) {
                    togglePanel(.type)
                }
            }

            if controls.hasControls, controls.showsFilterControl {
                chip(
                    title: filtersTitle,
                    systemImage: "line.3.horizontal.decrease.circle",
                    isSelected: controls.hasActiveFilters
                ) {
                    activePanel = nil
                    isFiltersPresented = true
                }
            }

            if controls.hasControls, controls.showsSortControl {
                chip(
                    title: controls.selectedSortTitle ?? String(localized: "library.browse.sort.title"),
                    systemImage: PlinxLibraryBrowseOptionsRow.sortImage(ascending: controls.isSortAscending),
                    isSelected: false,
                    isOpen: activePanel == .sort
                ) {
                    togglePanel(.sort)
                }
            }
        }
    }

    private func togglePanel(_ panel: PlinxLibraryBrowsePanel) {
        activePanel = activePanel == panel ? nil : panel
    }

    private var filtersTitle: String {
        let title = String(localized: "library.browse.filters.title")
        let count = controls.activeFilters.count
        return count > 0 ? "\(title) · \(count)" : title
    }

    /// `isSelected` is a choice in effect (active filters) and shows the chip's checkmark; a Type or Sort toggle is
    /// never selected, and shows its open panel by its chevron (`isOpen`).
    private func chip(
        title: String,
        systemImage: String,
        isSelected: Bool,
        isOpen: Bool? = nil,
        action: @escaping () -> Void
    ) -> some View {
        PlinxLibraryChip(title: title, systemImage: systemImage, isSelected: isSelected, isOpen: isOpen, action: action)
            .onMoveCommand { direction in
                guard direction == .up else { return }
                onMoveUp()
            }
    }
}

/// The choices of the open Type or Sort panel, leading-aligned under the library's chips row. Choosing the selected
/// sort again flips its direction.
struct PlinxLibraryBrowseOptionsRow: View {
    let controls: LibraryBrowseControlsViewModel
    let panel: PlinxLibraryBrowsePanel

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: LayoutMetrics.chipSpacing) {
                switch panel {
                case .type:
                    ForEach(controls.displayTypes) { type in
                        PlinxLibraryChip(
                            title: type.title,
                            systemImage: nil,
                            isSelected: type.key == controls.selectedDisplayType?.key
                        ) {
                            controls.selectDisplayType(type)
                        }
                    }
                case .sort:
                    ForEach(controls.sortChoices) { choice in
                        let isSelected = choice.id == controls.selectedSortID
                        PlinxLibraryChip(
                            title: choice.title,
                            systemImage: isSelected ? Self.sortImage(ascending: controls.isSortAscending) : nil,
                            isSelected: isSelected
                        ) {
                            if isSelected {
                                controls.setSortAscending(!(controls.isSortAscending ?? true))
                            } else {
                                controls.selectSort(id: choice.id)
                            }
                        }
                    }
                }
            }
            // Room past the last chip, so the focused one scrolls clear of the trailing content edge.
            .padding(.trailing, LayoutMetrics.tvContentEdgeInset)
        }
        .mouseDragScrolling()
        .scrollClipDisabled()
        // The whole width is one section, so Up and Down reach this row from any chip or card.
        .frame(maxWidth: .infinity, alignment: .leading)
        .focusSection()
    }

    static func sortImage(ascending: Bool?) -> String {
        switch ascending {
        case true?: "arrow.up"
        case false?: "arrow.down"
        case nil: "arrow.up.arrow.down.circle"
        }
    }
}

/// The one chip of a library page on Apple TV, in the chip role's type and the Plinx chip focus: the tab chips
/// (`PlinxLibraryDetailView`), the Browse controls (`PlinxLibraryBrowseControlChips`) and the choices of their panels
/// (`PlinxLibraryBrowseOptionsRow`). Callers add their own focus binding, identifier and move handling. `isOpen`
/// draws a disclosure chevron for a chip that opens a panel.
struct PlinxLibraryChip: View {
    let title: String
    let systemImage: String?
    let isSelected: Bool
    var isOpen: Bool?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                }
                Text(title)
                    .lineLimit(1)
                if let isOpen {
                    Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                        .font(.badge)
                        .opacity(0.72)
                }
            }
        }
        .buttonStyle(.plinx(.chip(isSelected: isSelected)))
        .focusEffectDisabled()
    }
}

/// The Browse tab's grid. The page owns the model, since its Type, Filters and Sort chips stand in the page's chips
/// row (`PlinxLibraryBrowseControlChips`). The grid fills the width it is given with a Recommended rail's cards
/// (`PlinxTVPageGridLayout`), and waits for that width before it draws, so its columns never reflow.
struct PlinxLibraryBrowseRowsView: View {
    @Environment(MediaFocusModel.self) private var focusModel
    @Environment(MediaServices.self) private var mediaServices: MediaServices?

    let viewModel: LibraryBrowseViewModel
    @Binding var heroMedia: MediaItem?
    let usesLandscapeCards: Bool
    let onSelectMedia: (MediaDisplayItem) -> Void
    let onLongPressMedia: (MediaDisplayItem) -> Void

    /// The grid's width, measured; zero before the first layout pass, when no grid draws yet.
    @State private var gridWidth: CGFloat = 0

    private var grid: PlinxTVPageGridLayout {
        PlinxTVPageGridLayout(availableWidth: gridWidth, layout: layout)
    }

    private var cardShape: PlinxCardShape {
        usesLandscapeCards ? .landscape : .poster
    }

    private var layout: MediaCarousel.Layout {
        usesLandscapeCards ? .landscape : .portrait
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

        let grid = grid

        VStack(alignment: .leading, spacing: 14) {
            if gridWidth > 0 {
                LazyVGrid(columns: grid.columns, alignment: .leading, spacing: grid.rowSpacing) {
                    ForEach(listing.items) { item in
                        browseCard(item, width: grid.cardWidth)
                    }

                    if let nextIndex = listing.nextIndex {
                        PlinxMediaCard.placeholder(shape: cardShape, width: grid.cardWidth)
                            .task(id: nextIndex) {
                                viewModel.itemAppeared(at: nextIndex)
                            }
                    }
                }
            }

            if viewModel.isLoading, listing.items.isEmpty {
                PlinxLoadingStateView(
                    role: .content,
                    label: LocalizedStringResource(
                        "library.browse.loading",
                        table: "Plinx"
                    )
                )
                    .frame(maxWidth: .infinity)
            } else if viewModel.errorMessage != nil, listing.items.isEmpty {
                PlinxStateView(.error, onRetry: { Task { await viewModel.refresh() } })
            } else if listing.items.isEmpty, listing.nextIndex == nil, !viewModel.isLoading {
                PlinxStateView(.empty)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { gridWidth = $0 }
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
        .onChange(of: focusModel.focusedMedia?.id) { _, _ in
            updateHeroMedia()
        }
        .onChange(of: viewModel.itemsByIndex.count) { _, _ in
            updateHeroMedia()
        }
        .onAppear {
            updateHeroMedia()
            updateInitialFocus()
        }
    }

    @ViewBuilder
    private func browseCard(_ item: LibraryBrowseItem, width: CGFloat) -> some View {
        switch item {
        case let .media(media):
            MediaItemCard(
                media: media,
                shape: cardShape,
                width: width,
                onTap: { onSelectMedia(media) },
                onLongPress: { onLongPressMedia(media) }
            )
        case let .folder(folder):
            // A folder among landscape cards takes their height.
            MediaFolderCard(
                title: folder.title,
                width: width,
                height: usesLandscapeCards ? PlinxCardShape.landscape.artworkHeight(forWidth: width) : nil
            ) {
                viewModel.enterFolder(folder)
            }
        }
    }

    private var defaultHeroMedia: MediaItem? {
        for item in currentListing.items {
            if case let .media(media) = item, let playable = media.playableItem {
                return playable
            }
        }
        return nil
    }

    private func isShown(_ media: MediaItem) -> Bool {
        currentListing.items.contains { item in
            if case let .media(shown) = item { return shown.playableItem?.id == media.id }
            return false
        }
    }

    private func updateHeroMedia() {
        // Focus left on another screen (Home, another library) never takes this page's hero.
        if let focused = focusModel.focusedMedia, isShown(focused) {
            if heroMedia?.id != focused.id {
                heroMedia = focused
            }
            return
        }

        if heroMedia == nil {
            heroMedia = defaultHeroMedia
        }
    }

    private func updateInitialFocus() {
        guard focusModel.focusedMedia.map(isShown) != true else { return }
        if let initial = heroMedia ?? defaultHeroMedia {
            focusModel.focusedMedia = initial
        }
    }
}

/// The Collections tab's grid: the Browse grid's columns, card size and labels (`PlinxTVPageGridLayout`), so a
/// collection reads like any title. A collection without artwork shows the card's placeholder.
struct PlinxLibraryCollectionsRowsView: View {
    @Environment(MediaFocusModel.self) private var focusModel

    @State var viewModel: LibraryCollectionsViewModel
    @Binding var heroMedia: MediaItem?
    let usesLandscapeCards: Bool
    let onSelectMedia: (MediaDisplayItem) -> Void
    let onLongPressMedia: (MediaDisplayItem) -> Void

    /// The grid's width, measured; zero before the first layout pass, when no grid draws yet.
    @State private var gridWidth: CGFloat = 0

    private var cardShape: PlinxCardShape {
        usesLandscapeCards ? .landscape : .poster
    }

    private var layout: MediaCarousel.Layout {
        usesLandscapeCards ? .landscape : .portrait
    }

    var body: some View {
        let grid = PlinxTVPageGridLayout(availableWidth: gridWidth, layout: layout)

        VStack(alignment: .leading, spacing: 24) {
            if gridWidth > 0 {
                LazyVGrid(columns: grid.columns, alignment: .leading, spacing: grid.rowSpacing) {
                    ForEach(0 ..< viewModel.totalItemCount, id: \.self) { index in
                        Group {
                            if let media = viewModel.itemsByIndex[index] {
                                MediaItemCard(
                                    media: media,
                                    shape: cardShape,
                                    width: grid.cardWidth,
                                    onTap: { onSelectMedia(media) },
                                    onLongPress: { onLongPressMedia(media) }
                                )
                            } else {
                                PlinxMediaCard.placeholder(shape: cardShape, width: grid.cardWidth)
                            }
                        }
                        .id(index)
                        .onAppear {
                            Task {
                                await viewModel.loadPagesAround(index: index)
                            }
                        }
                    }
                }
            }

            if viewModel.isLoading, viewModel.itemsByIndex.isEmpty {
                PlinxLoadingStateView(
                    role: .content,
                    label: LocalizedStringResource(
                        "library.browse.loading",
                        table: "Plinx"
                    )
                )
                    .frame(maxWidth: .infinity)
            } else if viewModel.errorMessage != nil, viewModel.itemsByIndex.isEmpty {
                PlinxStateView(.error, onRetry: { Task { await viewModel.reload() } })
            } else if viewModel.totalItemCount == 0, !viewModel.isLoading {
                PlinxStateView(.empty)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { gridWidth = $0 }
        .task {
            await viewModel.load()
        }
        .onChange(of: focusModel.focusedMedia?.id) { _, _ in
            updateHeroMedia()
        }
        .onChange(of: viewModel.itemsByIndex.count) { _, _ in
            updateHeroMedia()
        }
        .onAppear {
            updateHeroMedia()
            updateInitialFocus()
        }
    }

    private var defaultHeroMedia: MediaItem? {
        for index in 0 ..< viewModel.totalItemCount {
            if let media = viewModel.itemsByIndex[index], let playable = media.playableItem {
                return playable
            }
        }
        return nil
    }

    private func isShown(_ media: MediaItem) -> Bool {
        viewModel.itemsByIndex.values.contains { $0.playableItem?.id == media.id }
    }

    private func updateHeroMedia() {
        // Focus left on another screen (Home, another library) never takes this page's hero.
        if let focused = focusModel.focusedMedia, isShown(focused) {
            if heroMedia?.id != focused.id {
                heroMedia = focused
            }
            return
        }

        if heroMedia == nil {
            heroMedia = defaultHeroMedia
        }
    }

    private func updateInitialFocus() {
        guard focusModel.focusedMedia.map(isShown) != true else { return }
        if let initial = heroMedia ?? defaultHeroMedia {
            focusModel.focusedMedia = initial
        }
    }
}
#endif
