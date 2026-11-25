import XCTest
@testable import Plinx

@MainActor
final class PlinxLibraryRecommendedModelTests: XCTestCase {
    private let plex = ServerIdentity(provider: .plex, id: "plex-server")
    private let gate = ContentSafetyGate(policy: .ratingOnly(maxMovie: .g, maxTV: .tvY, allowUnrated: false))

    // MARK: - Which rows load

    func test_otherVideosLibraryLoadsTheExtendedRows() async {
        let loader = FakeDiscoveryLoader(snapshot: extendedSnapshot())
        let model = makeModel(library: youtube(), loader: loader)

        await model.load()

        XCTAssertEqual(loader.scopes, [.extended])
        XCTAssertEqual(model.hubs.map(\.id), [
            "plinx.discovery.recentlyAdded",
            "plinx.discovery.newest",
            "plinx.discovery.unwatched",
        ])
        XCTAssertTrue(model.hasContent)
        XCTAssertFalse(model.isLoading)
        XCTAssertNil(model.errorMessage, "Plinx rows are content even when the server returned no hubs")
        XCTAssertNil(model.serverErrorMessage)
    }

    func test_standardLibraryOnlyAsksForTheFallbackWhenTheServerHasNoRows() async {
        let loader = FakeDiscoveryLoader(snapshot: extendedSnapshot(browsePath: "/library/sections/1/all"))
        let model = makeModel(library: movies(), loader: loader)

        await model.load()

        XCTAssertEqual(loader.scopes, [.recentOnly])
        XCTAssertEqual(model.hubs.map(\.id), ["plinx.discovery.recentlyAdded"])
    }

    /// The server's rows are never replaced by the fallback row.
    func test_standardLibraryWithServerRowsGetsNoFallback() async {
        let service = RecommendedService()
        service.hubs = [serverHub("hub.movie.genre", items: ["b"])]
        let loader = FakeDiscoveryLoader(snapshot: extendedSnapshot(browsePath: "/library/sections/1/all"))
        let model = makeModel(library: movies(), service: service, loader: loader)

        await model.load()

        XCTAssertEqual(loader.scopes, [], "No catalog request when the server has a browsable row")
        XCTAssertEqual(model.hubs.map(\.id), ["hub.movie.genre"])
    }

    func test_continueWatchingOnlyGainsTheFallbackWithoutRepeatingItsTitles() async {
        let service = RecommendedService()
        service.hubs = [serverHub("hub.movie.inprogress", title: "Continue Watching", items: ["v1"])]
        let loader = FakeDiscoveryLoader(snapshot: extendedSnapshot(browsePath: "/library/sections/1/all"))
        let model = makeModel(library: movies(), service: service, loader: loader)

        await model.load()

        XCTAssertEqual(loader.scopes, [.recentOnly])
        XCTAssertEqual(model.hubs.map(\.id), ["hub.movie.inprogress", "plinx.discovery.recentlyAdded"])
        XCTAssertEqual(model.hubs.last?.items.map(\.id), ["v2", "v3"])
    }

    // MARK: - One pipeline

    /// Trigger gating: the page opens with its initial load and an on-appear
    /// refresh racing each other, and a second load can follow. Only the
    /// first load fetches (`AutomaticRefreshGate`): a refresh that began
    /// before the initial load finished used to overwrite the finished page
    /// with only the fallback row. The generation check behind the gate is
    /// covered by `test_aSupersededFetchNeverOverwritesTheNewerResult`.
    func test_overlappingLoadAndRefreshProduceOneCompleteResult() async {
        let loader = FakeDiscoveryLoader(snapshot: extendedSnapshot())
        loader.delay = .milliseconds(30)
        let model = makeModel(library: youtube(), loader: loader)

        async let initial: Void = model.load()
        async let appearRefresh: Void = model.refreshIfNeeded()
        async let secondLoad: Void = model.load()
        _ = await (initial, appearRefresh, secondLoad)

        XCTAssertEqual(loader.scopes.count, 1, "Overlapping triggers share one load")
        XCTAssertEqual(model.hubs.count, 3)
        XCTAssertFalse(model.isLoading)
    }

    /// Two passes that overlap, the older one answering last: the older
    /// result is dropped and never replaces the newer rows.
    func test_aSupersededFetchNeverOverwritesTheNewerResult() async {
        let loader = FakeDiscoveryLoader(snapshot: nil)
        loader.scripted = [
            (snapshot: recentSnapshot(["old1", "old2"]), delay: .milliseconds(300)),
            (snapshot: recentSnapshot(["new1", "new2"]), delay: nil),
        ]
        let model = makeModel(library: youtube(), loader: loader)

        let older = Task { await model.fetch(preservingExistingContent: false) }
        let deadline = ContinuousClock.now + .seconds(5)
        while loader.scopes.isEmpty, ContinuousClock.now < deadline {
            await Task.yield()
        }
        guard !loader.scopes.isEmpty else {
            return XCTFail("The older pass never reached the loader")
        }

        await model.fetch(preservingExistingContent: false)
        XCTAssertEqual(model.hubs.first?.items.map(\.id), ["new1", "new2"])

        await older.value

        XCTAssertEqual(loader.scopes.count, 2, "Both passes reached the loader")
        XCTAssertEqual(
            model.hubs.first?.items.map(\.id), ["new1", "new2"],
            "The older pass answered last and was dropped"
        )
        XCTAssertFalse(model.isLoading)
    }

    func test_aCancelledLoadLetsTheNextLoadStartOver() async {
        let loader = FakeDiscoveryLoader(snapshot: extendedSnapshot())
        loader.delay = .milliseconds(200)
        let model = makeModel(library: youtube(), loader: loader)

        let firstLoad = Task { await model.load() }
        firstLoad.cancel()
        await firstLoad.value
        XCTAssertFalse(model.hasContent, "A cancelled load shows nothing as a result")

        loader.delay = nil
        await model.load()

        XCTAssertEqual(model.hubs.count, 3, "The page loads when it appears again")
        XCTAssertFalse(model.isLoading)
    }

    func test_failedRefreshKeepsTheRowsOnScreen() async {
        let service = RecommendedService()
        let loader = FakeDiscoveryLoader(snapshot: extendedSnapshot())
        let model = makeModel(library: youtube(), service: service, loader: loader)
        await model.load()
        let loaded = model.hubs

        service.error = URLError(.notConnectedToInternet)
        loader.snapshot = nil
        await model.refreshIfNeeded(now: Date().addingTimeInterval(600))

        XCTAssertEqual(loader.scopes.count, 2, "The refresh ran")
        XCTAssertEqual(model.hubs, loaded)
        XCTAssertNil(model.errorMessage)
        XCTAssertFalse(model.isLoading)
    }

    func test_refreshWhereEveryPlinxListFailsKeepsThePlinxRows() async {
        // The library can be queried, but each list request failed.
        let loader = FakeDiscoveryLoader(snapshot: extendedSnapshot())
        let model = makeModel(library: youtube(), loader: loader)
        await model.load()
        let loaded = model.hubs.map(\.id)

        loader.snapshot = LibraryDiscoverySnapshot(browsePath: "/library/sections/6/all")
        await model.refreshIfNeeded(now: Date().addingTimeInterval(600))

        XCTAssertEqual(loader.scopes.count, 2)
        XCTAssertEqual(model.hubs.map(\.id), loaded)
        XCTAssertFalse(model.isLoading)
    }

    func test_serverHubFailureIsReportedSeparatelyFromThePageError() async {
        let service = RecommendedService()
        service.error = URLError(.cannotConnectToHost)
        let loader = FakeDiscoveryLoader(snapshot: extendedSnapshot())
        let model = makeModel(library: youtube(), service: service, loader: loader)

        await model.load()

        XCTAssertTrue(model.hasContent)
        XCTAssertNil(model.errorMessage, "The page has content to show")
        XCTAssertNotNil(model.serverErrorMessage, "Settings must not treat this list as complete")
    }

    func test_refreshIsDebounced() async {
        let loader = FakeDiscoveryLoader(snapshot: extendedSnapshot())
        let model = makeModel(library: youtube(), loader: loader)
        await model.load()

        await model.refreshIfNeeded()

        XCTAssertEqual(loader.scopes.count, 1)
    }

    func test_emptyLibraryReportsTheServerError() async {
        let service = RecommendedService()
        service.error = URLError(.cannotConnectToHost)
        let loader = FakeDiscoveryLoader(snapshot: nil)
        let model = makeModel(library: youtube(), service: service, loader: loader)

        await model.load()

        XCTAssertFalse(model.hasContent)
        XCTAssertNotNil(model.errorMessage)
        XCTAssertFalse(model.isLoading)
    }

    // MARK: - Policy and parent settings

    func test_noBlockedTitleReachesTheRows() async {
        // The fake loader skips the gate on purpose: the model must check again.
        let snapshot = LibraryDiscoverySnapshot(
            browsePath: "/library/sections/6/all",
            recent: [item("v1"), item("blocked", rating: "R"), item("v2")],
            newest: [item("blocked", rating: "R"), item("v2")]
        )
        let service = RecommendedService()
        service.hubs = [serverHub("hub.other", items: ["v3"], blocked: ["blocked-server"])]
        let model = makeModel(library: youtube(), service: service, loader: FakeDiscoveryLoader(snapshot: snapshot))

        await model.load()

        let ids = model.allHubs.flatMap { $0.items.map(\.id) }
        XCTAssertFalse(ids.isEmpty)
        XCTAssertFalse(ids.contains("blocked"), "A Plinx row never shows a title the policy blocks")
        XCTAssertFalse(ids.contains("blocked-server"), "A server row never shows a title the policy blocks")
    }

    func test_hiddenRowsStayAvailableToSettingsButLeaveTheTab() async {
        // Row settings live in the standard defaults; one fixed ID, reset afterwards.
        let library = Library(
            id: "plinx-recommended-model-test", title: "YouTube", type: .movie,
            sectionId: 6, agent: "tv.plex.agents.none", server: plex
        )
        let settings = makeSettings()
        settings.plinxSetRecommendSectionHidden(true, libraryId: library.id, sectionId: "plinx.discovery.newest")
        settings.plinxSetRecommendSectionOrder(["plinx.discovery.unwatched"], libraryId: library.id)
        defer {
            settings.plinxSetRecommendSectionHidden(false, libraryId: library.id, sectionId: "plinx.discovery.newest")
            settings.plinxSetRecommendSectionOrder([], libraryId: library.id)
        }
        let model = makeModel(
            library: library,
            loader: FakeDiscoveryLoader(snapshot: extendedSnapshot()),
            settings: settings
        )

        await model.load()

        XCTAssertEqual(model.hubs.map(\.id), ["plinx.discovery.unwatched", "plinx.discovery.recentlyAdded"])
        XCTAssertEqual(
            model.allHubs.map(\.id),
            ["plinx.discovery.recentlyAdded", "plinx.discovery.newest", "plinx.discovery.unwatched"]
        )
    }

    func test_parentSettingsHideAndOrderRows() {
        let rows = ["a", "b", "c", "d"].map { Hub(id: $0, title: $0, items: [item($0)]) }
        var configuration = PlinxLibraryViewSettings()
        configuration.hiddenRecommendSectionIds = ["b"]
        configuration.recommendSectionOrder = ["d", "b", "a"]

        let visible = PlinxLibraryRecommendedModel.visibleOrdered(rows, configuration: configuration)

        XCTAssertEqual(visible.map(\.id), ["d", "a", "c"], "Ordered rows first, then the rest; hidden rows gone")
    }

    // MARK: - Settings > Library Views

    func test_settingsListIncludesPlinxRows() async {
        let library = youtube()
        let services = MediaServices.fake(RecommendedService(), server: plex, capabilities: .plex, contentGate: gate)

        let outcome = await LibraryRecommendSectionsLoader.load(
            library: library,
            services: services,
            settingsManager: makeSettings(),
            gate: gate,
            discoveryLoader: FakeDiscoveryLoader(snapshot: extendedSnapshot())
        )

        guard case let .sections(sections)? = outcome else {
            return XCTFail("Expected a row list, got \(String(describing: outcome))")
        }
        XCTAssertEqual(
            sections.map(\.id),
            ["plinx.discovery.recentlyAdded", "plinx.discovery.newest", "plinx.discovery.unwatched"]
        )
    }

    func test_settingsShowTheErrorInsteadOfAPartialList() async {
        let service = RecommendedService()
        service.error = URLError(.cannotConnectToHost)
        let services = MediaServices.fake(service, server: plex, capabilities: .plex, contentGate: gate)

        let outcome = await LibraryRecommendSectionsLoader.load(
            library: youtube(),
            services: services,
            settingsManager: makeSettings(),
            gate: gate,
            discoveryLoader: FakeDiscoveryLoader(snapshot: extendedSnapshot())
        )

        guard case .failed? = outcome else {
            return XCTFail("Saving an order from Plinx rows alone would drop the server rows' order")
        }
    }

    // MARK: - Fixtures

    /// Library IDs are unique per test: parent row settings are stored by library ID.
    private func youtube() -> Library {
        Library(
            id: "test-\(UUID().uuidString)", title: "YouTube", type: .movie,
            sectionId: 6, agent: "tv.plex.agents.none", server: plex
        )
    }

    private func movies() -> Library {
        Library(
            id: "test-\(UUID().uuidString)", title: "Movies", type: .movie,
            sectionId: 1, agent: "tv.plex.agents.movie", server: plex
        )
    }

    private func makeSettings() -> SettingsManager {
        let suite = "PlinxLibraryRecommendedModelTests-\(UUID().uuidString)"
        addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: suite) }
        return SettingsManager(userDefaults: UserDefaults(suiteName: suite)!)
    }

    private func makeModel(
        library: Library,
        service: RecommendedService? = nil,
        loader: FakeDiscoveryLoader,
        settings: SettingsManager? = nil
    ) -> PlinxLibraryRecommendedModel {
        let services = MediaServices.fake(service ?? RecommendedService(), server: plex, capabilities: .plex, contentGate: gate)
        let settings = settings ?? makeSettings()
        return PlinxLibraryRecommendedModel(
            inner: LibraryRecommendedViewModel(library: library, services: services, settingsManager: settings),
            settingsManager: settings,
            discoveryLoader: loader,
            gate: gate
        )
    }

    private func recentSnapshot(_ ids: [String]) -> LibraryDiscoverySnapshot {
        LibraryDiscoverySnapshot(browsePath: "/library/sections/6/all", recent: ids.map { item($0) })
    }

    private func extendedSnapshot(browsePath: String = "/library/sections/6/all") -> LibraryDiscoverySnapshot {
        LibraryDiscoverySnapshot(
            browsePath: browsePath,
            recent: ["v1", "v2", "v3"].map { item($0) },
            newest: ["v3", "v1"].map { item($0) },
            unwatched: ["v2"].map { item($0) }
        )
    }

    private func serverHub(
        _ id: String,
        title: String? = nil,
        items: [String],
        blocked: [String] = []
    ) -> Hub {
        let all = items.map { item($0) } + blocked.map { item($0, rating: "R") }
        return Hub(
            id: id, key: "/hubs/sections/1/\(id)", hubKey: nil, title: title ?? id,
            size: all.count, more: false, items: all, server: plex
        )
    }

    private func item(_ id: String, rating: String = "G") -> MediaDisplayItem {
        .playable(MediaItem.make(id: id, server: plex, title: id, contentRating: rating))
    }
}

/// The server's own recommendation rows.
private final class RecommendedService: FakeMediaService {
    var hubs: [Hub] = []
    var error: Error?

    override func recommended(in _: Library, mergesNextUp _: Bool) async throws -> [Hub] {
        if let error { throw error }
        return hubs
    }
}

@MainActor
private final class FakeDiscoveryLoader: LibraryDiscoveryLoading {
    var snapshot: LibraryDiscoverySnapshot?
    var delay: Duration?
    /// Answers for the next calls, in order, before `snapshot` and `delay` apply.
    var scripted: [(snapshot: LibraryDiscoverySnapshot?, delay: Duration?)] = []
    private(set) var scopes: [LibraryDiscoveryScope] = []

    init(snapshot: LibraryDiscoverySnapshot?) {
        self.snapshot = snapshot
    }

    func discoverySnapshot(for _: Library, scope: LibraryDiscoveryScope) async -> LibraryDiscoverySnapshot? {
        scopes.append(scope)
        let answer = scripted.isEmpty ? (snapshot: snapshot, delay: delay) : scripted.removeFirst()
        if let delay = answer.delay {
            try? await Task.sleep(for: delay)
        }
        return answer.snapshot
    }
}
