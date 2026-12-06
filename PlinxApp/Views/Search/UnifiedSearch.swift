import Combine
import PlinxCore
import PlinxUI
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// Unified search (docs/product/seerr-discover.md, "Unified search", step 6)
// ─────────────────────────────────────────────────────────────────────────────
//
// The Search tab searches every source the active profile has, at once, and
// shows each in its own section, always in this order so the library comes
// first:
//
//   Watch now       the profile's libraries, through `MediaServices`
//                   (`SearchViewModel`), filtered by the safety boundary
//   Ask a grown-up  the family's Seerr, through the profile's own safe Seerr
//                   catalog (`DiscoverSeerr`), only while the kid flow is on
//                   and the profile has a working Seerr link; a title the
//                   library already has (same TMDB ID as a Watch now result)
//                   shows only under Watch now
//   Videos          the family's Youtarr videos, through Youtarr's catalog
//                   policy and the family's ratings (`YoutarrExploreViewModel`),
//                   only while a parent shows Youtarr videos in Discover
//
// Each section loads on its own; an empty or failed section is hidden. With
// the library alone the page is the plain result list it has always been.
//
// ─────────────────────────────────────────────────────────────────────────────

/// What the Search tab can search for the active profile, besides its libraries.
@MainActor
struct SearchSources {
    /// The profile's Seerr: only while the kid flow is on (`PlinxFeatureFlags.seerrKidRequests`) and the profile has a
    /// working Seerr link (`DiscoverSeerr.isAvailable`).
    var seerr: DiscoverSeerr?
    /// The family's Youtarr server: only while it is set up and a parent shows its videos in Discover.
    var youtarrConfiguration: YoutarrConfiguration?

    static let libraryOnly = SearchSources()

    /// Seerr only while its kid flow allows it, whatever the caller passed.
    var availableSeerr: DiscoverSeerr? {
        availableSeerr(allowsSeerr: DiscoverRoute.allowsSeerr)
    }

    /// `availableSeerr` for a given state of the kid flow, so tests check the refusal whatever this device's preview
    /// switch says.
    func availableSeerr(allowsSeerr: Bool) -> DiscoverSeerr? {
        guard allowsSeerr, let seerr, seerr.isAvailable else { return nil }
        return seerr
    }

    /// With another source, the results show in sections.
    var hasOtherSources: Bool {
        hasOtherSources(allowsSeerr: DiscoverRoute.allowsSeerr)
    }

    func hasOtherSources(allowsSeerr: Bool) -> Bool {
        availableSeerr(allowsSeerr: allowsSeerr) != nil || youtarrConfiguration != nil
    }
}

/// Which Seerr results the **Ask a grown-up** section shows. Pure, so the rules are unit-tested.
@MainActor
enum UnifiedSearchSections {
    /// Seerr's results minus every title the library already has: one sharing its kind and TMDB ID with a Watch now
    /// result (`SeerrLibraryMatcher.isSameTitle`). Only titles a child may see (`SeerrKidTitleState.isShown`) and can't
    /// watch already: a title Seerr reports as available shows under Watch now or not at all.
    static func askTitles(
        _ titles: [SeerrTitle],
        watchNow: [MediaDisplayItem],
        state: (SeerrTitle) -> SeerrKidTitleState,
    ) -> [SeerrTitle] {
        let library = watchNow.compactMap(\.playableItem)
        return titles.filter { title in
            guard !library.contains(where: { SeerrLibraryMatcher.isSameTitle($0, as: title.ref) }) else { return false }
            let state = state(title)
            return state.isShown && state != .watch
        }
    }
}

/// The Seerr titles for the current query. Each new query cancels the one before it.
@MainActor
@Observable
final class SeerrSearchResults {
    private(set) var titles: [SeerrTitle] = []
    private(set) var isSearching = false
    @ObservationIgnored private var task: Task<Void, Never>?

    /// Searches `seerr` for `query`, after a short pause unless `immediate`. Without Seerr or a query it clears.
    func search(_ query: String, in seerr: DiscoverSeerr?, immediate: Bool) {
        task?.cancel()
        guard let seerr, !query.isEmpty else {
            clear()
            return
        }
        isSearching = true
        task = Task { [weak self] in
            if !immediate {
                try? await Task.sleep(for: .milliseconds(350))
            }
            guard !Task.isCancelled else { return }
            // A failed search hides the section; the other sections still show.
            let found = (try? await seerr.search(query)) ?? []
            guard !Task.isCancelled, let self else { return }
            titles = found
            isSearching = false
        }
    }

    func clear() {
        task?.cancel()
        task = nil
        titles = []
        isSearching = false
    }
}

/// The Youtarr videos for the current query: Discover's own catalog model (`YoutarrExploreViewModel`, without its
/// channels), so videos pass the same Youtarr policy and family ratings and are asked for the same way.
@MainActor
final class YoutarrVideoSearch: ObservableObject {
    /// The query whose videos are shown; `nil` before the first search finishes and after clearing.
    @Published private(set) var shownQuery: String?
    @Published private(set) var isSearching = false
    private(set) var model: YoutarrExploreViewModel?
    private var forwarding: AnyCancellable?
    private var task: Task<Void, Never>?
    private var requestTasks: [String: Task<Void, Never>] = [:]

    /// Points the search at the family's Youtarr server, or at none. A different server starts over.
    func configure(_ configuration: YoutarrConfiguration?, safetyPolicy: SafetyPolicy, client: YoutarrClient? = nil) {
        guard configuration != model?.configuration else { return }
        clear()
        guard let configuration else {
            model = nil
            forwarding = nil
            objectWillChange.send()
            return
        }
        let model = YoutarrExploreViewModel(
            configuration: configuration,
            localSafetyPolicy: safetyPolicy,
            client: client,
            includesChannels: false
        )
        // The model's own changes (videos, request states) redraw the section.
        forwarding = model.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
        }
        self.model = model
        objectWillChange.send()
    }

    /// Searches the videos for `query`, after a short pause unless `immediate`. Without Youtarr or a query it clears.
    func search(_ query: String, immediate: Bool) {
        task?.cancel()
        guard let model, !query.isEmpty else {
            clear()
            return
        }
        isSearching = true
        task = Task { [weak self] in
            if !immediate {
                try? await Task.sleep(for: .milliseconds(350))
            }
            guard !Task.isCancelled else { return }
            model.searchText = query
            await model.reload()
            guard !Task.isCancelled, let self else { return }
            shownQuery = query
            isSearching = false
        }
    }

    func clear() {
        task?.cancel()
        task = nil
        model?.deactivate()
        shownQuery = nil
        isSearching = false
    }

    /// The videos to show: only for a finished search whose catalog answered.
    var videos: [YoutarrVideo] {
        guard shownQuery != nil, let model, model.phase == .ready, model.catalogErrorMessage == nil else { return [] }
        return model.videos
    }

    func requestState(for video: YoutarrVideo) -> YoutarrVideoActionState {
        model?.requestState(for: video) ?? .unavailable
    }

    /// Asks for the video, as Discover does; a second tap while the first is sent does nothing.
    func request(_ video: YoutarrVideo) {
        guard let model, requestTasks[video.youtubeId] == nil else { return }
        requestTasks[video.youtubeId] = Task { @MainActor [weak self] in
            await model.requestVideo(video)
            self?.requestTasks[video.youtubeId] = nil
        }
    }
}

/// The sections of a search with more than one source.
struct UnifiedSearchResults: View {
    let watchNow: [MergedSearchResult]
    let askTitles: [SeerrTitle]
    let seerr: DiscoverSeerr?
    @ObservedObject var videos: YoutarrVideoSearch
    let preferredMedia: (MergedSearchResult) -> MediaDisplayItem
    let onSelectMedia: (MediaDisplayItem) -> Void
    let onLongPressMedia: (MediaDisplayItem) -> Void
    #if os(tvOS)
        var focusedResultID: FocusState<String?>.Binding
    #endif

    @EnvironmentObject private var coordinator: MainCoordinator
    #if !os(tvOS)
        @Environment(\.horizontalSizeClass) private var sizeClass
    #else
        private let sizeClass: UserInterfaceSizeClass? = nil
    #endif
    @State private var selectedVideo: YoutarrVideo?

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 28) {
            if !watchNow.isEmpty {
                section("search.section.watchNow", identifier: "search.section.watchNow") {
                    ForEach(watchNow) { result in
                        watchNowCard(result)
                    }
                }
            }
            if let seerr, !askTitles.isEmpty {
                section("search.section.ask", identifier: "search.section.ask") {
                    ForEach(askTitles) { title in
                        let width = SeerrCardMetrics.width(sizeClass: sizeClass)
                        SeerrTitleCard(model: seerr.cardModel(for: title, width: width), width: width) {
                            SeerrTitleOpener(seerr: seerr, coordinator: coordinator).open(title)
                        }
                    }
                }
            }
            if let configuration = videos.model?.configuration, !videos.videos.isEmpty {
                section("search.section.videos", identifier: "search.section.videos") {
                    ForEach(videos.videos) { video in
                        YoutarrVideoCard(
                            video: video,
                            configuration: configuration,
                            width: YoutarrCardMetrics.videoWidth(featured: false, sizeClass: sizeClass),
                            requestState: videos.requestState(for: video),
                            selectionAction: { selectedVideo = video },
                            longPressAction: { selectedVideo = video }
                        )
                    }
                }
            }
        }
        .sheet(item: $selectedVideo) { video in
            if let configuration = videos.model?.configuration {
                YoutarrVideoDetailSheet(
                    video: video,
                    configuration: configuration,
                    requestState: videos.requestState(for: video),
                    requestAction: { videos.request(video) }
                )
                #if os(iOS)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                #endif
            }
        }
    }

    private func watchNowCard(_ result: MergedSearchResult) -> some View {
        let item = preferredMedia(result)
        let card = MediaItemCard(
            media: item,
            shape: .poster,
            width: SeerrCardMetrics.width(sizeClass: sizeClass),
            showsRating: true,
            cardIdentifier: "search.watchNow.\(item.id)",
            reportsFocus: false,
            onTap: { onSelectMedia(item) },
            onLongPress: { onLongPressMedia(item) }
        )
        #if os(tvOS)
            return card.focused(focusedResultID, equals: result.id)
        #else
            return card
        #endif
    }

    /// A titled rail of one source.
    private func section<Cards: View>(
        _ titleKey: String,
        identifier: String,
        @ViewBuilder cards: () -> Cards
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            DiscoverSectionHeader(titleKey: titleKey)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: SeerrCardMetrics.railSpacing) {
                    cards()
                }
                // The first card under the section title, on the field's edge.
                .discoverContentInsets()
                .padding(.vertical, PlinxCardMetrics.focusHalo)
            }
            .scrollClipDisabled()
            #if os(tvOS)
                .focusSection()
            #endif
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }
}
