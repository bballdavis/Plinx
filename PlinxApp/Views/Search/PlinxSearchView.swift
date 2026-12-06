import PlinxUI
import SwiftUI

/// Plinx search: the profile's libraries on the shared multi-server `SearchViewModel`, and, when the profile has them,
/// the family's Seerr and Youtarr (`UnifiedSearch.swift`).
///
/// Every server's search service is wrapped by `SafeMediaServices`, so
/// results arrive filtered; the page re-checks them against the gate so
/// results from before a policy change never show. Copies of a title on
/// several servers appear once, and selecting it uses the best reachable
/// copy without asking a child to pick a server.
///
/// With the library alone, results are one list. With Seerr or Youtarr too, they show in sections, always in the same
/// order: Watch now (the library), Ask a grown-up (Seerr), Videos (Youtarr).
struct PlinxSearchView: View {
    /// Typing searches live only from this many characters; Search on the
    /// keyboard always searches.
    static let minimumLiveSearchCharacters = 4

    @State private var viewModel: SearchViewModel
    @State private var seerrResults = SeerrSearchResults()
    @StateObject private var videoSearch = YoutarrVideoSearch()
    private let sources: SearchSources
    private let topContent: AnyView?
    /// False while another tab, or a page pushed over Search, is on screen. iPhone and iPad keep every tab mounted, so
    /// without this a focused search field would keep the keyboard up over Discover or My asks.
    private let isActive: Bool
    private let onRequestShellNavigationFocus: () -> Void
    private let contentFocusRequest: Int
    private let onSelectMedia: (MediaDisplayItem) -> Void
    private let onLongPressMedia: (MediaDisplayItem) -> Void

    @Environment(ServerRegistry.self) private var registry
    @Environment(\.safetyPolicy) private var safetyPolicy
    @FocusState private var searchFocused: Bool
    /// True once the current query was searched, live or submitted.
    @State private var hasSearched = false
    #if os(tvOS)
    @EnvironmentObject private var tvFocusCoordinator: PlinxTVFocusCoordinator
    @FocusState private var focusedResultID: String?
    @State private var contentFocusGeneration = 0
    /// The height of the shell clearance, the field and the hairline under it, and the page's visible height, so the
    /// empty state centers in the space below the field.
    @State private var tvFieldBlockHeight: CGFloat = 0
    @State private var tvVisibleHeight: CGFloat = 0
    #endif

    init(
        viewModel: SearchViewModel,
        sources: SearchSources = .libraryOnly,
        topContent: AnyView? = nil,
        isActive: Bool = true,
        onRequestShellNavigationFocus: @escaping () -> Void = {},
        contentFocusRequest: Int = 0,
        onSelectMedia: @escaping (MediaDisplayItem) -> Void,
        onLongPressMedia: @escaping (MediaDisplayItem) -> Void = { _ in }
    ) {
        _viewModel = State(initialValue: viewModel)
        self.sources = sources
        self.topContent = topContent
        self.isActive = isActive
        self.onRequestShellNavigationFocus = onRequestShellNavigationFocus
        self.contentFocusRequest = contentFocusRequest
        self.onSelectMedia = onSelectMedia
        self.onLongPressMedia = onLongPressMedia
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                VStack(spacing: 0) {
                    if let topContent {
                        topContent
                    }

                    searchBar
                        .padding(.horizontal, Self.fieldHorizontalInset)
                        .padding(.top, Self.fieldTopPadding)
                        .padding(.bottom, 8)

                    PlinxHairline()
                }
                #if os(tvOS)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { tvFieldBlockHeight = $0 }
                #endif

                resultsContent
                    .padding(.top, Self.resultsTopPadding)
            }
            .padding(.bottom, bottomContentPadding)
        }
        #if os(tvOS)
        .onGeometryChange(for: CGFloat.self) { proxy in
            // The visible height the content lays out in, inside the safe area.
            proxy.size.height - proxy.safeAreaInsets.top - proxy.safeAreaInsets.bottom
        } action: { tvVisibleHeight = $0 }
        .plinxTVScrollsBelowShell()
        #endif
        .onChange(of: ContentSafetyGate.shared.revision) { _, _ in
            // Results ranked under the previous policy are searched again.
            guard hasSearched else { return }
            viewModel.submitSearch()
            searchOtherSources(immediate: true)
        }
        .onChange(of: sources.availableSeerr != nil) { _, _ in
            // Seerr signed in, or went away, after the query was searched.
            if hasSearched {
                seerrResults.search(trimmedQuery, in: sources.availableSeerr, immediate: true)
            } else {
                seerrResults.clear()
            }
        }
        .onChange(of: sources.youtarrConfiguration, initial: true) { _, configuration in
            videoSearch.configure(configuration, safetyPolicy: safetyPolicy)
            if hasSearched {
                videoSearch.search(trimmedQuery, immediate: true)
            }
        }
        #if !os(tvOS)
        .onChange(of: isActive) { _, isActive in
            // Leaving Search (another tab, a pushed page, the player) puts the keyboard away.
            if !isActive {
                searchFocused = false
            }
        }
        #endif
        .onAppear {
            guard ReleaseScreenshotCaptureMode.isActive(),
                  let query = ReleaseScreenshotCaptureMode.searchQuery(),
                  viewModel.query != query else {
                return
            }
            viewModel.query = query
            submitSearch()
        }
        #if os(tvOS)
        .onChange(of: contentFocusRequest) { _, _ in
            restoreContentFocus()
        }
        .onChange(of: visibleResults.map(\.id)) { oldIDs, ids in
            guard focusedResultID != nil else { return }
            focusedResultID = PlinxTVFocusCoordinator.resolvedContentID(
                currentID: focusedResultID,
                previousIDs: oldIDs,
                availableIDs: ids
            )
        }
        .onChange(of: focusedResultID) { _, id in
            guard let id else { return }
            tvFocusCoordinator.rememberContentTarget(id, in: .search)
        }
        #endif
    }

    private var bottomContentPadding: CGFloat {
        #if os(tvOS)
        36
        #else
        120
        #endif
    }

    /// The field's inset from the page's sides. Apple TV: none, so the field spans the safe area, whose edges are the
    /// content edge (`LayoutMetrics.tvContentEdgeInset`), like Discover's fields (`DiscoverContentInsets`).
    private static var fieldHorizontalInset: CGFloat {
        #if os(tvOS)
        0
        #else
        PlinxRootContentMetrics.horizontalMargin
        #endif
    }

    /// On Apple TV the field is the first control under the shell's band: the room above it keeps its focus scale
    /// and glow clear of the tab capsule, as Discover's chips are.
    private static var fieldTopPadding: CGFloat {
        #if os(tvOS)
        24
        #else
        12
        #endif
    }

    private static let resultsTopPadding: CGFloat = 12

    // MARK: - Query

    private var trimmedQuery: String {
        viewModel.query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var shouldShowTypingPrompt: Bool {
        viewModel.hasQuery && !hasSearched && trimmedQuery.count < Self.minimumLiveSearchCharacters
    }

    private var remainingCharactersForLiveSearch: Int {
        max(Self.minimumLiveSearchCharacters - trimmedQuery.count, 0)
    }

    private func queryDidChange() {
        if !viewModel.hasQuery {
            hasSearched = false
            // Clears the results and cancels a pending search.
            viewModel.queryDidChange()
            clearOtherSources()
        } else if trimmedQuery.count >= Self.minimumLiveSearchCharacters {
            hasSearched = true
            viewModel.queryDidChange()
            searchOtherSources(immediate: false)
        } else {
            // Too short to search live; the typing prompt hides older results.
            hasSearched = false
        }
    }

    private func submitSearch() {
        hasSearched = viewModel.hasQuery
        viewModel.submitSearch()
        searchOtherSources(immediate: true)
    }

    private func clear() {
        viewModel.query = ""
        hasSearched = false
        viewModel.queryDidChange()
        clearOtherSources()
    }

    /// Seerr and Youtarr search the same query as the library, each on its own; a source the profile doesn't have
    /// clears.
    private func searchOtherSources(immediate: Bool) {
        seerrResults.search(trimmedQuery, in: sources.availableSeerr, immediate: immediate)
        videoSearch.search(trimmedQuery, immediate: immediate)
    }

    private func clearOtherSources() {
        seerrResults.clear()
        videoSearch.clear()
    }

    // MARK: - Search bar

    private var searchBar: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.rowTitle)
                .foregroundStyle(.selectionAccent)

            #if os(tvOS)
            PlinxTVTextEntry(
                text: $viewModel.query,
                placeholder: String(localized: "search.placeholder", table: "Plinx"),
                submitKind: .search,
                onTextChange: queryDidChange,
                onSubmit: submitSearch
            )
            .focused($searchFocused)
            #else
            TextField(text: $viewModel.query) {
                Text("search.placeholder", tableName: "Plinx")
                    .foregroundStyle(.textTertiary)
            }
            .accessibilityIdentifier("search.field")
            .textFieldStyle(.plain)
            .font(.bodyText)
            .foregroundStyle(.textPrimary)
            .tint(.selectionAccent)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .focused($searchFocused)
            .submitLabel(.search)
            .onSubmit(submitSearch)
            .onChange(of: viewModel.query) { _, _ in queryDidChange() }
            #endif

            if !viewModel.query.isEmpty {
                Button(action: clear) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.textTertiary)
                        .font(.rowTitle)
                        #if os(tvOS)
                        .padding(10)
                        #endif
                }
                #if os(tvOS)
                // The Plinx focus ring, not the system's accent plate.
                .plinxTVFocusButton(style: .tvButton(cornerRadius: Radius.compact))
                .accessibilityIdentifier("search.clear")
                // Clear of the entry's frame, so Right from the field finds it.
                .padding(.leading, 12)
                #endif
                .accessibilityLabel(Text(String(
                    localized: "search.clear",
                    defaultValue: "Clear search",
                    table: "Plinx"
                )))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: Radius.compact, style: .continuous)
                .fill(.surfaceSolid)
        )
        #if os(tvOS)
        .plinxFocusSurface(isSelected: false, isFocused: searchFocused)
        .onMoveCommand { direction in
            guard direction == .up else { return }
            contentFocusGeneration &+= 1
            onRequestShellNavigationFocus()
        }
        #endif
    }

    // MARK: - Results

    /// Merged results whose shown copy the current policy allows.
    private var visibleResults: [MergedSearchResult] {
        let gate = ContentSafetyGate.shared
        _ = gate.revision
        return viewModel.filteredItems.filter { gate.isAllowed($0.media) }
    }

    @ViewBuilder
    private var resultsContent: some View {
        if !viewModel.hasQuery {
            emptyPrompt
        } else if shouldShowTypingPrompt {
            liveSearchPrompt
        } else if sources.hasOtherSources {
            sectionedResults
        } else {
            libraryResults
        }
    }

    /// The library alone: one list.
    @ViewBuilder
    private var libraryResults: some View {
        let results = visibleResults
        if viewModel.isLoading && results.isEmpty {
            loadingState
        } else if results.isEmpty {
            noResults
        } else {
            resultsList(results)
        }
    }

    /// While the sources search and nothing has come back yet.
    @ViewBuilder
    private var loadingState: some View {
        let loading = PlinxLoadingStateView(
            role: .content,
            accessibilityLabel: LocalizedStringResource(
                "search.loading",
                table: "Plinx"
            ),
            accessibilityIdentifier: "search.loading"
        )
        #if os(tvOS)
        loading.frame(maxWidth: .infinity, minHeight: tvEmptyStateHeight)
        #else
        loading
            .frame(maxWidth: .infinity)
            .padding(.top, 24)
        #endif
    }

    /// Seerr's titles for **Ask a grown-up**: those still passing the boundary, minus the library's own.
    private var askTitles: [SeerrTitle] {
        guard let seerr = sources.availableSeerr else { return [] }
        let watchNow = visibleResults.flatMap { $0.sources.map(\.media) }
        return UnifiedSearchSections.askTitles(
            seerrResults.titles.filter(seerr.passesBoundary),
            watchNow: watchNow,
            state: seerr.state(for:)
        )
    }

    /// Watch now, Ask a grown-up and Videos, each shown once it has results.
    @ViewBuilder
    private var sectionedResults: some View {
        let watchNow = visibleResults
        let askTitles = askTitles
        let hasResults = !watchNow.isEmpty || !askTitles.isEmpty || !videoSearch.videos.isEmpty
        let isSearching = viewModel.isLoading || seerrResults.isSearching || videoSearch.isSearching
        if hasResults {
            #if os(tvOS)
            UnifiedSearchResults(
                watchNow: watchNow,
                askTitles: askTitles,
                seerr: sources.availableSeerr,
                videos: videoSearch,
                preferredMedia: preferredMedia(for:),
                onSelectMedia: onSelectMedia,
                onLongPressMedia: onLongPressMedia,
                focusedResultID: $focusedResultID
            )
            #else
            UnifiedSearchResults(
                watchNow: watchNow,
                askTitles: askTitles,
                seerr: sources.availableSeerr,
                videos: videoSearch,
                preferredMedia: preferredMedia(for:),
                onSelectMedia: onSelectMedia,
                onLongPressMedia: onLongPressMedia
            )
            #endif
        } else if isSearching {
            loadingState
        } else {
            noResults
        }
    }

    @ViewBuilder
    private var noResults: some View {
        #if os(tvOS)
        noResultsState
            .frame(maxWidth: .infinity, minHeight: tvEmptyStateHeight)
        #else
        noResultsState
        #endif
    }

    @ViewBuilder
    private var noResultsState: some View {
        if viewModel.errorMessage != nil {
            // Every server failed to answer, and no other source found anything.
            PlinxStateView(.error, titleIdentifier: "search.error", onRetry: submitSearch)
        } else {
            PlinxStateView(
                .empty,
                title: LocalizedStringResource("search.no_results \(trimmedQuery)", table: "Plinx"),
                verbatimMessage: nil,
                titleIdentifier: "search.noResults"
            )
        }
    }

    /// Before a query. Apple TV draws the shared state (`PlinxStateView`, as My asks does when it is empty) in the
    /// middle of the empty space below the field, where every state Search shows in place of results stands (loading,
    /// no results, an error and the typing prompt); iPhone and iPad keep the short prompt under the field.
    @ViewBuilder
    private var emptyPrompt: some View {
        #if os(tvOS)
        PlinxStateView(
            .empty,
            title: LocalizedStringResource("search.placeholder.prompt", table: "Plinx"),
            verbatimMessage: nil,
            titleIdentifier: "search.prompt"
        )
        .frame(maxWidth: .infinity, minHeight: tvEmptyStateHeight)
        #else
        VStack(spacing: 12) {
            Image(systemName: "sparkle.magnifyingglass")
                .font(.system(size: IconSize.prompt, weight: .bold))
                .foregroundStyle(.selectionAccent)
                .accessibilityHidden(true)
            Text("search.placeholder.prompt", tableName: "Plinx")
                .font(.rowTitle)
                .foregroundStyle(.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 20)
        #endif
    }

    #if os(tvOS)
    /// The space between the field block and the bottom of the visible page, less the results' top and the page's
    /// bottom padding, so the page fits without scrolling.
    private var tvEmptyStateHeight: CGFloat {
        max(tvVisibleHeight - tvFieldBlockHeight - Self.resultsTopPadding - bottomContentPadding, 0)
    }
    #endif

    private var liveSearchPrompt: some View {
        VStack(spacing: 12) {
            Image(systemName: "text.magnifyingglass")
                .font(.system(size: IconSize.prompt, weight: .bold))
                .foregroundStyle(.selectionAccent)
                .accessibilityHidden(true)
            Text("search.live.minimum \(Int64(remainingCharactersForLiveSearch))", tableName: "Plinx")
                .font(.rowTitle)
                .foregroundStyle(.textSecondary)
                .multilineTextAlignment(.center)
        }
        #if os(tvOS)
        .frame(maxWidth: .infinity, minHeight: tvEmptyStateHeight)
        #else
        .frame(maxWidth: .infinity)
        .padding(.top, 20)
        #endif
    }

    private func resultsList(_ results: [MergedSearchResult]) -> some View {
        LazyVStack(spacing: 0) {
            ForEach(results) { result in
                let item = preferredMedia(for: result)
                #if os(tvOS)
                SearchResultButton(
                    item: item,
                    services: registry.services(for: item.server),
                    isFocused: focusedResultID == result.id,
                    onSelect: { onSelectMedia(item) },
                    onLongPress: { onLongPressMedia(item) }
                )
                .focused($focusedResultID, equals: result.id)
                .onMoveCommand { direction in
                    guard direction == .up,
                          result.id == results.first?.id else { return }
                    focusedResultID = nil
                    searchFocused = true
                }
                #else
                resultRow(item)
                    .plinxMediaCardInteraction(
                        onTap: { onSelectMedia(item) },
                        onLongPress: { onLongPressMedia(item) }
                    )
                #endif

                PlinxHairline()
                    .padding(.leading, PlinxRootContentMetrics.horizontalMargin + SearchResultThumbnail.posterWidth + 14)
            }
        }
    }

    /// The copy a child gets: the best quality one on a server that is ready,
    /// else the one the result shows. A child is never asked to pick a server.
    private func preferredMedia(for result: MergedSearchResult) -> MediaDisplayItem {
        let gate = ContentSafetyGate.shared
        let readyServers = registry.readyServers
        let source = result.sourcesByQuality.first { source in
            readyServers.contains(source.server) && gate.isAllowed(source.media)
        } ?? result.primarySource
        return source.media
    }

    #if !os(tvOS)
    private func resultRow(_ item: MediaDisplayItem) -> some View {
        HStack(spacing: 14) {
            SearchResultThumbnail(item: item, services: registry.services(for: item.server))

            SearchResultLabels(item: item)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.cardMetadata.bold())
                .foregroundStyle(.textTertiary)
        }
        .padding(.horizontal, PlinxRootContentMetrics.horizontalMargin)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
    #endif

    #if os(tvOS)
    private func restoreContentFocus() {
        // While a pushed page or the player covers Search the request is the cover's, and Search keeps its results.
        guard isActive else { return }
        let ids = visibleResults.map(\.id)
        let remembered: String? = tvFocusCoordinator.rememberedContentTarget(
            in: .search,
            availableIDs: ids
        )
        let resultTarget = PlinxTVFocusCoordinator.resolvedContentID(
            currentID: focusedResultID,
            availableIDs: ids,
            preferredID: remembered
        )
        let focusesSearchField = resultTarget == nil || viewModel.query.isEmpty

        contentFocusGeneration &+= 1
        let generation = contentFocusGeneration
        searchFocused = false
        focusedResultID = nil

        Task { @MainActor in
            await Task.yield()
            guard generation == contentFocusGeneration else { return }
            if focusesSearchField {
                searchFocused = true
            } else {
                focusedResultID = resultTarget
            }
        }
    }
    #endif
}

/// A result's artwork, drawn by the shared card: a small poster with the watch progress and no labels, which the row
/// shows beside it. The poster is too small for a badge. Every result uses the poster shape so the row text lines up.
private struct SearchResultThumbnail: View {
    let item: MediaDisplayItem
    let services: MediaServices?

    static var posterWidth: CGFloat {
        #if os(tvOS)
        72
        #else
        48
        #endif
    }

    var body: some View {
        let model = MediaItemCardModel(media: item)
        PlinxMediaCard(
            shape: .poster,
            width: Self.posterWidth,
            title: model.title,
            showsLabels: false,
            progress: model.progress
        ) {
            ItemArtworkView(services: services, kind: .thumb, media: item)
        }
    }
}

/// A result's title, metadata and rating chip.
private struct SearchResultLabels: View {
    let item: MediaDisplayItem

    var body: some View {
        let model = MediaItemCardModel(media: item, showsRating: true)
        VStack(alignment: .leading, spacing: 4) {
            Text(model.title)
                .font(.rowTitle)
                .foregroundStyle(.textPrimary)
                .lineLimit(1)

            if let metadata = model.metadata.first {
                Text(metadata)
                    .font(.facts)
                    .foregroundStyle(.textSecondary)
                    .lineLimit(1)
            }

            if let rating = model.rating {
                PlinxRatingChip(rating: rating)
            }
        }
    }
}

#if os(tvOS)
private struct SearchResultButton: View {
    let item: MediaDisplayItem
    let services: MediaServices?
    let isFocused: Bool
    let onSelect: () -> Void
    let onLongPress: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 18) {
                SearchResultThumbnail(item: item, services: services)

                SearchResultLabels(item: item)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.cardMetadata.bold())
                    .foregroundStyle(isFocused ? Color.textSecondary : Color.textTertiary)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: Radius.row, style: .continuous)
                    .fill(isFocused ? Color.surfaceRaised : Color.clear)
            )
            .plinxFocusSurface(isSelected: false, isFocused: isFocused)
        }
        .buttonStyle(PlinkButtonStyle())
        .focusEffectDisabled()
        .plinxQuickActionLongPress(onLongPress)
    }
}
#endif
