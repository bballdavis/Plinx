import PlinxCore
import PlinxUI
import SwiftUI

/// Plinx-specific library detail screen.
///
/// Plinx owns the branding, layout and navigation chrome of the library
/// drill-down. The shared library view models supply the content through the
/// screen's `MediaServices` (provided by `ServerScopedView`), which
/// `SafeMediaServices` has already filtered against the parent's policy.
struct PlinxLibraryDetailView: View {
    @Environment(MediaServices.self) private var mediaServices
    @Environment(SettingsManager.self) private var settingsManager
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var mainCoordinator: MainCoordinator
    #if os(tvOS)
    @Environment(MediaFocusModel.self) private var mediaFocusModel
    @EnvironmentObject private var tvFocusCoordinator: PlinxTVFocusCoordinator
    #endif

    let library: Library
    let onSelectMedia: (MediaDisplayItem) -> Void
    var onLongPressMedia: (MediaDisplayItem) -> Void = { _ in }
    var onRequestShellNavigationFocus: () -> Void = {}
    var contentFocusRequest: Int = 0

    /// The tab the child picked on this visit; `nil` shows the library's default tab.
    @State private var chosenTab: LibraryDetailTab?
    @State private var browseSession = LibraryBrowseSession()
    #if os(tvOS)
    @State private var tvHeroMedia: MediaItem?
    @FocusState private var focusedLibraryFilterTab: LibraryDetailTab?
    @State private var contentFocusGeneration = 0
    /// The first appearance focuses the selected chip. Coming back from a page this one opened (a title, a row's See
    /// all), tvOS restores the focus where the child left it, such as the See all card.
    @State private var hasPlacedChipFocus = false
    /// The Browse tab's model while Browse is the selected tab. The page owns it because its Type, Filters and Sort
    /// chips stand in the page's chips row beside the tab chips. Each visit to Browse and each new content policy
    /// starts a new one, as the Browse rows' own identity did, so nothing loaded under an old policy stays.
    @State private var tvBrowse: TVBrowseModel?
    @State private var tvBrowsePanel: PlinxLibraryBrowsePanel?
    @State private var isTVBrowseFiltersPresented = false
    #endif

    // MARK: - Body

    var body: some View {
        Group {
            #if os(tvOS)
            tvSharedLayout
            #else
            selectedTabContent
                // A new content policy rebuilds the tab, so nothing loaded under the old one stays on screen.
                .id(ContentSafetyGate.shared.revision)
            #endif
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .environment(
            \.preferredLandscapeArtworkKind,
            ArtworkSelectionPolicy.preferredLandscapeArtworkKind(for: library)
        )
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        #if !os(tvOS)
        // The page draws its own header from the top of the safe area, as every Plinx page does.
        .toolbar(.hidden, for: .navigationBar)
        #endif
        #if os(tvOS)
        .onChange(of: selectedTab) { _, newTab in
            focusedLibraryFilterTab = newTab
            mediaFocusModel.focusedMedia = nil
            tvHeroMedia = nil
            syncTVBrowseModel()
        }
        .onChange(of: ContentSafetyGate.shared.revision) { _, _ in
            syncTVBrowseModel()
        }
        .onAppear {
            tvFocusCoordinator.activate(.libraryDetail)
            if !hasPlacedChipFocus {
                hasPlacedChipFocus = true
                focusedLibraryFilterTab = selectedTab
            }
            syncTVBrowseModel()
        }
        .onDisappear {
            // Tab selection updates focus ownership before this view leaves.
            // Only restore the Library root when this detail still owns it.
            guard tvFocusCoordinator.activeContentRegion == .libraryDetail else { return }
            tvFocusCoordinator.activate(.library)
        }
        .onChange(of: contentFocusRequest) { _, _ in
            let target = availableTabs.contains(selectedTab)
                ? selectedTab
                : availableTabs.first
            contentFocusGeneration &+= 1
            let generation = contentFocusGeneration
            focusedLibraryFilterTab = nil
            guard let target else { return }
            Task { @MainActor in
                await Task.yield()
                guard generation == contentFocusGeneration else { return }
                focusedLibraryFilterTab = target
            }
        }
        .onExitCommand {
            dismiss()
        }
        #endif
    }

    // MARK: - Tabs

    /// The `LibraryDetailTab` tabs for this library and provider. Playlists have no
    /// kid-facing surface in Plinx, so that tab is never offered.
    private var availableTabs: [LibraryDetailTab] {
        LibraryDetailTab.available(
            for: library,
            provider: mediaServices.provider,
            displaysCollections: settingsManager.interface.displayCollections,
            displaysPlaylists: false
        )
    }

    /// Falls back to the default tab when the chosen one has since been hidden in settings.
    private var selectedTab: LibraryDetailTab {
        LibraryDetailTab.resolved(saved: chosenTab, available: availableTabs, library: library)
    }

    private var selectedTabBinding: Binding<LibraryDetailTab> {
        Binding { selectedTab } set: { chosenTab = $0 }
    }

    // MARK: - View models

    private func makeRecommendedModel() -> PlinxLibraryRecommendedModel {
        PlinxLibraryRecommendedModel(
            inner: LibraryRecommendedViewModel(library: library, services: mediaServices, settingsManager: settingsManager),
            settingsManager: settingsManager,
            discoveryLoader: LibraryCatalogLoader(services: mediaServices)
        )
    }

    private func makeBrowseViewModel() -> LibraryBrowseViewModel {
        LibraryBrowseViewModel(
            library: library,
            services: mediaServices,
            settingsManager: settingsManager,
            browseSession: browseSession
        )
    }

    private func usesLandscapeCards(on surface: LibraryCardLayoutPolicy.DetailSurface) -> Bool {
        LibraryCardLayoutPolicy.usesLandscapeDetailCards(for: library, surface: surface)
    }

    /// Opens a Recommended row's page of everything in it, on the Library stack: from the row title's View all on
    /// iPhone and iPad, from the See all card that ends the rail on Apple TV.
    private func openHubDetail(_ hub: Hub) {
        mainCoordinator.libraryPath.append(PlinxHubDetailRoute(hub: hub, library: library))
    }

    // MARK: - iOS

    #if !os(tvOS)
    @ViewBuilder
    private var selectedTabContent: some View {
        switch selectedTab {
        case .recommended:
            PlinxLibraryRecommendedContentView(
                model: makeRecommendedModel(),
                onSelectMedia: onSelectMedia,
                onLongPressMedia: onLongPressMedia,
                topContent: scrollingTopContent,
                overrideLayout: { _ in preferredCarouselLayout },
                onViewAllHub: openHubDetail
            )
        case .browse:
            PlinxLibraryBrowseContentView(
                viewModel: makeBrowseViewModel(),
                onSelectMedia: onSelectMedia,
                onLongPressMedia: onLongPressMedia,
                topContent: scrollingTopContent,
                usesLandscapeCards: usesLandscapeCards(on: .browse)
            )
        case .collections:
            PlinxLibraryCollectionsContentView(
                viewModel: LibraryCollectionsViewModel(library: library, services: mediaServices),
                onSelectMedia: onSelectMedia,
                onLongPressMedia: onLongPressMedia,
                topContent: scrollingTopContent
            )
        case .playlists:
            EmptyView()
        }
    }

    /// One row that scrolls with each tab's list: back button, library title,
    /// and the icon-only tab buttons (hidden when there is only one tab). Each
    /// tab puts it first in its scroll view, outside its content's padding, so
    /// it sits in the same place on every tab.
    private var scrollingTopContent: AnyView {
        AnyView(
            PlinxLibraryHeaderRow(
                title: library.title,
                tabs: availableTabs,
                selectedTab: selectedTabBinding,
                onBack: { dismiss() }
            )
        )
    }

    /// Portrait (poster) for standard movie/TV libraries; landscape (letterbox)
    /// for "none"-agent libraries (YouTube, Home Videos) and clip libraries.
    private var preferredCarouselLayout: MediaCarousel.Layout? {
        LibraryCardLayoutPolicy.prefersLandscape(for: library) ? .landscape : nil
    }
    #endif

    // MARK: - tvOS

    #if os(tvOS)
    private var tvSharedLayout: some View {
        SharedTvBrowsePageLayout(
            // The rows keep `tvHeroMedia` on their focused card, and on their own first title before one is focused;
            // the shared focus model may still hold a title from Home or another library.
            heroMedia: tvHeroMedia,
            // Always shown, even with one tab: the shell routes focus into this row.
            showsFilters: true,
            reservesHeroBand: Self.reservesHeroBand(on: selectedTab),
            navigationContent: {
                EmptyView()
            },
            filterContent: {
                tvFilterRow
            },
            rowsContent: { _ in
                tvRowsContent
                    // A new content policy rebuilds the rows, so nothing loaded under the old one stays on screen.
                    .id(ContentSafetyGate.shared.revision)
            }
        )
    }

    /// The rows region of `SharedTvBrowsePageLayout` starts on the leading content edge and runs on to the screen's
    /// trailing edge. Recommended's rails run past the trailing content edge; the Browse and Collections grids end on
    /// it (`LayoutMetrics.tvContentEdgeInset`).
    @ViewBuilder
    private var tvRowsContent: some View {
        switch selectedTab {
        case .recommended:
            PlinxLibraryRecommendedRowsView(
                viewModel: makeRecommendedModel(),
                heroMedia: $tvHeroMedia,
                usesLandscapeCards: usesLandscapeCards(on: .recommended),
                onSelectMedia: onSelectMedia,
                onLongPressMedia: onLongPressMedia,
                onViewAllHub: openHubDetail
            )
            .padding(.bottom, 28)
        case .browse:
            if let browseModel = tvVisibleBrowseModel {
                PlinxLibraryBrowseRowsView(
                    viewModel: browseModel,
                    heroMedia: $tvHeroMedia,
                    usesLandscapeCards: usesLandscapeCards(on: .browse),
                    onSelectMedia: onSelectMedia,
                    onLongPressMedia: onLongPressMedia
                )
                .padding(.trailing, LayoutMetrics.tvContentEdgeInset)
                .padding(.bottom, 28)
            }
        case .collections:
            PlinxLibraryCollectionsRowsView(
                viewModel: LibraryCollectionsViewModel(
                    library: library,
                    services: mediaServices,
                    settingsManager: settingsManager
                ),
                heroMedia: $tvHeroMedia,
                usesLandscapeCards: usesLandscapeCards(on: .collections),
                onSelectMedia: onSelectMedia,
                onLongPressMedia: onLongPressMedia
            )
            .padding(.trailing, LayoutMetrics.tvContentEdgeInset)
            .padding(.bottom, 28)
        case .playlists:
            EmptyView()
        }
    }

    /// The Browse model, only while Browse is selected and only under the content policy it was made for.
    private var tvVisibleBrowseModel: LibraryBrowseViewModel? {
        guard selectedTab == .browse, let tvBrowse, tvBrowse.revision == ContentSafetyGate.shared.revision else {
            return nil
        }
        return tvBrowse.model
    }

    /// Makes the Browse model when Browse becomes the selected tab or the content policy changes, and drops it when
    /// another tab is selected.
    private func syncTVBrowseModel() {
        guard selectedTab == .browse else {
            tvBrowse = nil
            tvBrowsePanel = nil
            isTVBrowseFiltersPresented = false
            return
        }
        let revision = ContentSafetyGate.shared.revision
        guard tvBrowse?.revision != revision else { return }
        tvBrowse = TVBrowseModel(revision: revision, model: makeBrowseViewModel())
        tvBrowsePanel = nil
    }

    /// The library's one chips row, leading-aligned on the content edge like Discover's: the tab chips, then on
    /// Browse its Back, Type, Filters and Sort chips after a gap. An open Type or Sort panel lists its choices in a row
    /// under it. Up from any chip returns to the shell's Library destination; Down reaches the rows.
    private var tvFilterRow: some View {
        let browseModel = tvVisibleBrowseModel

        return VStack(alignment: .leading, spacing: LayoutMetrics.chipSpacing) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: LayoutMetrics.chipSpacing) {
                    ForEach(availableTabs) { tab in
                        tvFilterButton(tab: tab)
                    }

                    if let browseModel, browseModel.controls.hasControls || browseModel.canNavigateBack {
                        PlinxLibraryBrowseControlChips(
                            viewModel: browseModel,
                            activePanel: $tvBrowsePanel,
                            isFiltersPresented: $isTVBrowseFiltersPresented,
                            onMoveUp: requestShellFocusFromChips
                        )
                        .padding(.leading, TVLibraryChipRowMetrics.controlsGap)
                    }
                }
                // Room past the last chip, so the focused one scrolls clear of the trailing content edge.
                .padding(.trailing, LayoutMetrics.tvContentEdgeInset)
            }
            .scrollClipDisabled()
            // The whole width is one section, so Up from any card of the first row reaches the chips, even a card
            // that stands to the right of every chip.
            .frame(maxWidth: .infinity, alignment: .leading)
            .focusSection()

            if let browseModel, let tvBrowsePanel {
                PlinxLibraryBrowseOptionsRow(controls: browseModel.controls, panel: tvBrowsePanel)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sheet(isPresented: $isTVBrowseFiltersPresented) {
            if let controls = browseModel?.controls {
                LibraryBrowseFiltersView(
                    viewModel: controls,
                    serverFilters: .available,
                    canReset: controls.canResetSelection,
                    onReset: controls.resetSelection,
                    onDone: { isTVBrowseFiltersPresented = false }
                )
            }
        }
    }

    private func tvFilterButton(tab: LibraryDetailTab) -> some View {
        PlinxLibraryChip(title: tab.title, systemImage: tab.plinxIconName, isSelected: selectedTab == tab) {
            chosenTab = tab
            focusedLibraryFilterTab = tab
        }
        .focused($focusedLibraryFilterTab, equals: tab)
        .accessibilityIdentifier("library.detail.filter.\(tab.rawValue)")
        .onMoveCommand { direction in
            guard direction == .up else { return }
            requestShellFocusFromChips()
        }
    }

    private func requestShellFocusFromChips() {
        contentFocusGeneration &+= 1
        onRequestShellNavigationFocus()
    }

    /// Whether the page keeps its hero band while it has no title to show. Collections has no hero by design, so its
    /// band gives its room to the chips and the grid; the other tabs keep theirs while their rows load, so the chips
    /// never move.
    static func reservesHeroBand(on tab: LibraryDetailTab) -> Bool {
        tab != .collections
    }
    #endif
}

#if os(tvOS)
/// The Browse model and the content policy revision it was made under.
private struct TVBrowseModel {
    let revision: Int
    let model: LibraryBrowseViewModel
}

/// Apple TV layout of a library's chips row.
private enum TVLibraryChipRowMetrics {
    /// Extra room between the tab chips and the Browse controls, which set them apart as Discover's My asks is.
    static let controlsGap: CGFloat = 24
}
#endif
