import Foundation
import PlinxCore
import Testing
@testable import Plinx

// The Search tab's unified search (docs/product/seerr-discover.md, step 6): which Seerr titles show under Ask a
// grown-up, Seerr's search through the profile's safe catalog, the sources a profile searches, and Youtarr's videos.

// MARK: - Ask a grown-up

@MainActor
struct UnifiedSearchSectionsTests {
    private let server = ServerIdentity(provider: .plex, id: "family")

    private func title(_ id: Int, kind: SeerrTitleRef.Kind = .movie) -> SeerrTitle {
        KidSeerrFixtures.title(id: id, name: "Title \(id)", kind: kind)
    }

    private func library(_ tmdbID: Int, type: MediaKind = .movie, edition: String? = nil) -> MediaDisplayItem {
        .playable(MediaItem.make(
            id: "item-\(tmdbID)",
            server: server,
            editionTitle: edition,
            type: type,
            externalIDs: ExternalIDs(tmdb: String(tmdbID)),
        ))
    }

    @Test func `a title the library has shows only under watch now`() {
        let shown = UnifiedSearchSections.askTitles(
            [title(101), title(102)],
            watchNow: [library(102)],
            state: { _ in .ask },
        )
        #expect(shown.map(\.ref) == [.movie(101)])
    }

    @Test func `an edition in the library is still the title`() {
        let shown = UnifiedSearchSections.askTitles(
            [title(101)],
            watchNow: [library(101, edition: "Director's Cut")],
            state: { _ in .ask },
        )
        #expect(shown.isEmpty)
    }

    @Test func `a show and a movie sharing a TMDB ID are different titles`() {
        let shown = UnifiedSearchSections.askTitles(
            [title(101), title(101, kind: .tv)],
            watchNow: [library(101, type: .series)],
            state: { _ in .ask },
        )
        #expect(shown.map(\.ref) == [.movie(101)])
    }

    @Test func `only titles a child may ask about or already asked for show`() {
        let states: [Int: SeerrKidTitleState] = [
            1: .ask, 2: .askedByMe(requestID: 9), 3: .askedBySomeoneElse, 4: .onItsWay, 5: .quotaReached,
            6: .viewOnly, 7: .hidden, 8: .watch,
        ]
        let shown = UnifiedSearchSections.askTitles(
            states.keys.sorted().map { title($0) },
            watchNow: [],
            state: { states[$0.ref.tmdbID] ?? .hidden },
        )
        #expect(shown.map(\.ref.tmdbID) == [1, 2, 3, 4, 5, 6])
    }

    @Test func `the library matcher ignores editions and compares kinds`() {
        let movie = MediaItem.make(
            id: "a",
            server: server,
            editionTitle: "Extended",
            type: .movie,
            externalIDs: ExternalIDs(tmdb: "42"),
        )
        #expect(SeerrLibraryMatcher.isSameTitle(movie, as: .movie(42)))
        #expect(!SeerrLibraryMatcher.isSameTitle(movie, as: .tv(42)))
        #expect(!SeerrLibraryMatcher.isSameTitle(movie, as: .movie(43)))
        let untagged = MediaItem.make(id: "b", server: server, type: .movie)
        #expect(!SeerrLibraryMatcher.isSameTitle(untagged, as: .movie(42)))
    }
}

// MARK: - Seerr search through the safe catalog

@MainActor
struct SeerrSearchTests {
    private func discover(_ catalog: KidSeerrCatalog) -> DiscoverSeerr {
        let services = SeerrServices(
            catalog: catalog,
            baseURL: KidSeerrFixtures.baseURL,
            contentGate: ContentSafetyGate(policy: .ratingOnly(maxMovie: .pg, maxTV: .tvPg, allowUnrated: true)),
            certificationStore: SeerrCertificationStore(fileURL: nil),
        )
        return DiscoverSeerr(services: services, permissionReview: SeerrPermissionReview(permissions: SeerrPermission
                .request.rawValue))
    }

    @Test func `search hands out only titles that pass the boundary`() async throws {
        let seerr = discover(KidSeerrCatalog())
        let found = try await seerr.search("allowed")
        #expect(found.map(\.ref.tmdbID) == KidSeerrFixtures.allowedMovieIDs)
        // Every one still passes when the page draws it, and shows Ask.
        #expect(found.allSatisfy(seerr.passesBoundary))
        #expect(found.allSatisfy { seerr.state(for: $0) == .ask })
        // The over-ceiling, unrated and adult titles never pass, even when checked by hand.
        for blocked in [KidSeerrFixtures.overCeilingID, KidSeerrFixtures.unratedID, KidSeerrFixtures.adultID] {
            #expect(!seerr.passesBoundary(KidSeerrFixtures.title(id: blocked, name: "Blocked")))
        }
    }

    @Test func `search without a Seerr session sends nothing`() async {
        let seerr = DiscoverSeerr()
        await #expect(throws: SeerrSessionError.ended) {
            try await seerr.search("allowed")
        }
    }

    @Test func `the search results model keeps the last query's titles and clears`() async throws {
        let seerr = discover(KidSeerrCatalog())
        let results = SeerrSearchResults()
        results.search("allowed", in: seerr, immediate: true)
        #expect(results.isSearching)
        try await waitUntil { !results.isSearching }
        #expect(results.titles.map(\.ref.tmdbID) == KidSeerrFixtures.allowedMovieIDs)

        results.search("allowed", in: nil, immediate: true)
        #expect(results.titles.isEmpty)
        #expect(!results.isSearching)
    }
}

// MARK: - Sources

@MainActor
struct SearchSourcesTests {
    @Test func `the library alone shows one list`() {
        #expect(!SearchSources.libraryOnly.hasOtherSources)
        #expect(SearchSources.libraryOnly.availableSeerr == nil)
    }

    @Test func `youtarr adds sections`() throws {
        let configuration = try YoutarrConfiguration(
            baseURL: #require(URL(string: "https://youtarr.example")),
            apiKey: "fixture-key",
        )
        #expect(SearchSources(youtarrConfiguration: configuration).hasOtherSources)
    }

    /// Runs whatever this simulator's Debug preview switch says: the flag is passed in, not read.
    @Test func `seerr is not searched while the kid flow is off`() {
        let services = SeerrServices(
            catalog: KidSeerrCatalog(),
            baseURL: KidSeerrFixtures.baseURL,
            certificationStore: SeerrCertificationStore(fileURL: nil),
        )
        let signedIn = DiscoverSeerr(services: services, permissionReview: nil)
        let sources = SearchSources(seerr: signedIn)
        #expect(sources.availableSeerr(allowsSeerr: false) == nil)
        #expect(!sources.hasOtherSources(allowsSeerr: false))
        #expect(sources.availableSeerr(allowsSeerr: true) === signedIn, "A signed-in profile is searched once it is on")
        #expect(sources.hasOtherSources(allowsSeerr: true))
        #expect((sources.availableSeerr != nil) == DiscoverRoute.allowsSeerr, "The app reads the kid flow's flag")
    }

    @Test func `a profile without a Seerr link is not searched even with the kid flow on`() {
        let sources = SearchSources(seerr: DiscoverSeerr())
        #expect(sources.availableSeerr(allowsSeerr: true) == nil)
        #expect(!sources.hasOtherSources(allowsSeerr: true))
    }
}

// MARK: - Youtarr videos

@MainActor
struct YoutarrVideoSearchTests {
    @Test func `videos search reads videos only, through the family's ratings`() async throws {
        let configuration = try YoutarrConfiguration(
            baseURL: #require(URL(string: "https://youtarr.example/family")),
            apiKey: "fixture-key",
        )
        let session = SearchVideosSession()
        let search = YoutarrVideoSearch()
        search.configure(
            configuration,
            safetyPolicy: .ratingOnly(maxMovie: .g, maxTV: .tvY7, allowUnrated: false),
            client: YoutarrClient(configuration: configuration, session: session),
        )

        search.search("garden", immediate: true)
        try await waitUntil { !search.isSearching }

        #expect(search.videos.map(\.youtubeId) == ["allowed-video"])
        #expect(search.shownQuery == "garden")
        #expect(!session.paths.contains { $0.hasSuffix("/channels") }, "Search never lists channels")
        #expect(session.searches == ["garden"])

        search.clear()
        #expect(search.videos.isEmpty)
        search.configure(nil, safetyPolicy: .ratingOnly(max: .g, allowUnrated: false))
        #expect(search.model == nil)
    }
}

/// A Youtarr server with one video under the family's ceiling and one above it.
private final class SearchVideosSession: YoutarrHTTPSession, @unchecked Sendable {
    private let lock = NSLock()
    private var recordedPaths: [String] = []
    private var recordedSearches: [String] = []

    var paths: [String] {
        lock.withLock { recordedPaths }
    }

    var searches: [String] {
        lock.withLock { recordedSearches }
    }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        let url = try #require(request.url)
        let search = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?.first { $0.name == "search" }?.value
        lock.withLock {
            recordedPaths.append(url.path)
            if url.path.hasSuffix("/videos"), let search {
                recordedSearches.append(search)
            }
        }
        let body = if url.path.hasSuffix("/capabilities") {
            """
            {"apiVersion": "1", "serverVersion": "1.77.0", "role": "request",
             "scopes": ["catalog:read", "requests:read", "video:request"],
             "policy": {"autoApproveVideoRequests": false, "autoApproveChannelRequests": false,
                        "autoApproveDeleteRequests": false, "maxRatingLevel": 4, "allowUnrated": false,
                        "allowedMediaTypes": ["video"]},
             "features": {"catalog": true, "requests": true, "channelRequests": false, "deleteRequests": false,
                          "recommendations": false, "authenticatedAssets": true}}
            """
        } else {
            """
            {"data": [\(Self.video("allowed-video", rating: "TV-Y")), \(Self.video("older-video", rating: "TV-14"))],
             "pagination": {"page": 1, "pageSize": 40, "total": 2, "totalPages": 1, "nextCursor": null},
             "dataSource": "cache", "isFullyIndexed": true}
            """
        }
        let response = try #require(HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil))
        return (Data(body.utf8), response)
    }

    private static func video(_ id: String, rating: String) -> String {
        """
        {"youtubeId": "\(id)", "title": "Garden \(id)", "thumbnailUrl": null, "publishedAt": null, "duration": 60,
         "description": null, "isDownloaded": false, "isRequested": false, "requestStatus": null,
         "rating": "\(rating)", "channelDatabaseId": 42, "channelId": "UC-safe", "channelTitle": "Science",
         "mediaType": "video"}
        """
    }
}

// MARK: - Waiting

/// Waits, a little at a time, for a condition the model sets from its own task.
@MainActor
private func waitUntil(timeout: Duration = .seconds(5), _ condition: () -> Bool) async throws {
    let clock = ContinuousClock()
    let deadline = clock.now + timeout
    while !condition() {
        guard clock.now < deadline else {
            Issue.record("Timed out waiting")
            return
        }
        try await Task.sleep(for: .milliseconds(10))
    }
}
