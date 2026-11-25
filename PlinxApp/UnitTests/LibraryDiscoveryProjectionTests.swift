import XCTest
@testable import Plinx

@MainActor
final class LibraryDiscoveryProjectionTests: XCTestCase {
    private let plex = ServerIdentity(provider: .plex, id: "plex-server")
    private let jellyfin = ServerIdentity(provider: .jellyfin, id: "jellyfin-server")
    private lazy var youtube = Library(
        id: "6", title: "YouTube", type: .movie, sectionId: 6, agent: "tv.plex.agents.none", server: plex
    )
    private lazy var movies = Library(
        id: "1", title: "Movies", type: .movie, sectionId: 1, agent: "tv.plex.agents.movie", server: plex
    )
    private let youtubePath = "/library/sections/6/all"

    // MARK: - Row selection

    func test_otherVideosLibraryGetsEveryRowItsMetadataSupports() {
        let pool = [
            item("a1", channel: "Alpha", genre: "Education"),
            item("b1", channel: "Beta", genre: "Science"),
            item("a2", channel: "Alpha", genre: "Education", viewCount: 1, lastViewedAt: 100),
            item("b2", channel: "Beta", genre: "Science"),
            item("a3", channel: "Alpha", genre: "Education"),
            item("b3", channel: "Beta", genre: "Science", viewCount: 2, lastViewedAt: 300),
            item("a4", channel: "Alpha", genre: "Education"),
            item("b4", channel: "Beta", genre: "Science"),
            item("a5", channel: "Alpha", genre: "Science"),
        ]
        let snapshot = LibraryDiscoverySnapshot(
            browsePath: youtubePath,
            recent: pool,
            newest: ["b4", "a5", "a1"].map { item($0) },
            unwatched: ["a1", "b1", "b2"].map { item($0) }
        )

        let hubs = LibraryDiscoveryProjection.hubs(for: youtube, snapshot: snapshot, existing: [])

        XCTAssertEqual(hubs.map(\.id), [
            "plinx.discovery.recentlyAdded",
            "plinx.discovery.newest",
            "plinx.discovery.unwatched",
            "plinx.discovery.channel.alpha",
            "plinx.discovery.channel.beta",
            "plinx.discovery.watchAgain",
            "plinx.discovery.genre.science",
            "plinx.discovery.genre.education",
        ])
        XCTAssertEqual(hub("plinx.discovery.channel.alpha", in: hubs)?.items.map(\.id), ["a1", "a2", "a3", "a4", "a5"])
        XCTAssertEqual(
            hub("plinx.discovery.watchAgain", in: hubs)?.items.map(\.id),
            ["b3", "a2"],
            "Watch Again lists the most recently played video first"
        )
        XCTAssertTrue(hubs.allSatisfy { $0.server == youtube.server }, "Every row can open its page on the library's server")
        XCTAssertEqual(hub("plinx.discovery.channel.alpha", in: hubs)?.title, "More from Alpha")
        XCTAssertEqual(hub("plinx.discovery.newest", in: hubs)?.title, "Newest Videos")
        XCTAssertEqual(hub("plinx.discovery.unwatched", in: hubs)?.title, "Not Watched Yet")
        XCTAssertEqual(hub("plinx.discovery.watchAgain", in: hubs)?.title, "Watch Again")
    }

    func test_standardLibraryOnlyGetsTheRecentlyAddedFallback() {
        let snapshot = LibraryDiscoverySnapshot(
            browsePath: "/library/sections/1/all",
            typeQuery: "1",
            recent: (1...6).map { item("m\($0)", channel: "Studio \($0 % 2)", genre: "Family") },
            newest: [item("m6")],
            unwatched: [item("m1")]
        )

        let hubs = LibraryDiscoveryProjection.hubs(for: movies, snapshot: snapshot, existing: [])

        XCTAssertEqual(hubs.map(\.id), ["plinx.discovery.recentlyAdded"])
    }

    func test_onlyPlexOtherVideosLibrariesWithASectionUseTheExtendedRows() {
        XCTAssertTrue(LibraryDiscoveryProjection.usesExtendedRows(for: youtube))
        XCTAssertFalse(LibraryDiscoveryProjection.usesExtendedRows(for: movies))
        let jellyfinVideos = Library(id: "jf", title: "Home Videos", type: .clip, server: jellyfin)
        XCTAssertFalse(LibraryDiscoveryProjection.usesExtendedRows(for: jellyfinVideos), "Plex only")
        let shared = Library(id: PlexSharedLibrary.id, title: "Shared", type: .unknown, isShared: true, server: plex)
        XCTAssertFalse(LibraryDiscoveryProjection.usesExtendedRows(for: shared), "No section to query")
    }

    /// Jellyfin libraries have no section listing; their fallback row stays a
    /// local row that lists only what it holds.
    func test_jellyfinLibraryKeepsALocalRecentlyAddedRow() throws {
        let library = Library(id: "jf-movies", title: "Movies", type: .movie, server: jellyfin)
        let snapshot = LibraryDiscoverySnapshot(recent: (1...3).map { item("j\($0)", server: jellyfin) })

        let hubs = LibraryDiscoveryProjection.hubs(for: library, snapshot: snapshot, existing: [])

        let row = try XCTUnwrap(hubs.first)
        XCTAssertEqual(hubs.map(\.id), ["plinx.discovery.recentlyAdded"])
        XCTAssertEqual(row.key, "")
        XCTAssertEqual(row.more, false)
        XCTAssertEqual(row.server, jellyfin)
        XCTAssertTrue(row.canOpenDetail)
    }

    func test_rowsThatRepeatAnEarlierRowAreDropped() {
        // Nothing watched yet: "Not Watched Yet" would open with exactly the
        // same videos as "Recently Added".
        let pool = (1...5).map { item("v\($0)") }
        let snapshot = LibraryDiscoverySnapshot(
            browsePath: youtubePath,
            recent: pool,
            newest: pool.reversed(),
            unwatched: pool
        )

        let hubs = LibraryDiscoveryProjection.hubs(for: youtube, snapshot: snapshot, existing: [])

        XCTAssertEqual(hubs.map(\.id), ["plinx.discovery.recentlyAdded", "plinx.discovery.newest"])
    }

    func test_singleChannelLibraryGetsNoChannelRow() {
        let pool = (1...6).map { item("v\($0)", channel: "Only Channel", genre: "Education") }
        let snapshot = LibraryDiscoverySnapshot(browsePath: youtubePath, recent: pool)

        let hubs = LibraryDiscoveryProjection.hubs(for: youtube, snapshot: snapshot, existing: [])

        XCTAssertFalse(hubs.contains { $0.id.hasPrefix(LibraryDiscoveryProjection.channelHubIDPrefix) })
        XCTAssertFalse(hubs.contains { $0.id.hasPrefix(LibraryDiscoveryProjection.genreHubIDPrefix) })
    }

    func test_smallGroupsDoNotGetTheirOwnRow() {
        var pool = (1...4).map { item("a\($0)", channel: "Alpha") }
        pool += (1...3).map { item("b\($0)", channel: "Beta") }
        let snapshot = LibraryDiscoverySnapshot(browsePath: youtubePath, recent: pool)

        let hubs = LibraryDiscoveryProjection.hubs(for: youtube, snapshot: snapshot, existing: [])

        XCTAssertNotNil(hub("plinx.discovery.channel.alpha", in: hubs))
        XCTAssertNil(hub("plinx.discovery.channel.beta", in: hubs))
    }

    func test_channelRowsAreCappedAndLargestFirst() {
        var pool: [MediaDisplayItem] = []
        for (index, name) in ["One", "Two", "Three", "Four", "Five"].enumerated() {
            pool += (0..<(4 + index)).map { item("\(name)-\($0)", channel: name) }
        }
        let snapshot = LibraryDiscoverySnapshot(browsePath: youtubePath, recent: pool)

        let channelRows = LibraryDiscoveryProjection.hubs(for: youtube, snapshot: snapshot, existing: [])
            .filter { $0.id.hasPrefix(LibraryDiscoveryProjection.channelHubIDPrefix) }

        XCTAssertEqual(channelRows.map(\.id), [
            "plinx.discovery.channel.five",
            "plinx.discovery.channel.four",
            "plinx.discovery.channel.three",
            "plinx.discovery.channel.two",
        ])
    }

    func test_differentNamesNeverShareARowIdentifier() {
        // Parents' hide and order settings are stored against these IDs.
        var pool: [MediaDisplayItem] = []
        for name in ["A.B", "A B", "★★★", "Maker Corner"] {
            pool += (0..<4).map { item("\(name)-\($0)", channel: name) }
        }
        let snapshot = LibraryDiscoverySnapshot(browsePath: youtubePath, recent: pool)

        let ids = LibraryDiscoveryProjection.hubs(for: youtube, snapshot: snapshot, existing: [])
            .map(\.id)
            .filter { $0.hasPrefix(LibraryDiscoveryProjection.channelHubIDPrefix) }

        XCTAssertEqual(ids.count, 4)
        XCTAssertEqual(Set(ids).count, 4, "Each channel keeps its own row: \(ids)")
        XCTAssertFalse(ids.contains(LibraryDiscoveryProjection.channelHubIDPrefix), "No empty identifier")
        XCTAssertTrue(ids.contains("plinx.discovery.channel.maker%20corner"))
    }

    func test_failedListsLeaveTheirRowsOut() {
        let snapshot = LibraryDiscoverySnapshot(
            browsePath: youtubePath,
            recent: nil,
            newest: [item("n1"), item("n2")],
            unwatched: nil
        )

        let hubs = LibraryDiscoveryProjection.hubs(for: youtube, snapshot: snapshot, existing: [])

        XCTAssertEqual(hubs.map(\.id), ["plinx.discovery.newest"])
    }

    // MARK: - Interaction with the server's own hubs

    func test_serverRecentlyAddedHubIsNotDuplicated() {
        let serverHub = Hub(
            id: "movie.recentlyadded.6",
            key: "/hubs/sections/6/recentlyAdded",
            hubKey: nil,
            title: "Recently Added Videos",
            size: 2,
            more: true,
            items: [item("x1"), item("x2")],
            server: plex
        )
        let snapshot = LibraryDiscoverySnapshot(
            browsePath: youtubePath,
            recent: (1...4).map { item("v\($0)") },
            newest: [item("v4"), item("v3")]
        )

        let hubs = LibraryDiscoveryProjection.hubs(for: youtube, snapshot: snapshot, existing: [serverHub])

        XCTAssertEqual(hubs.map(\.id), ["plinx.discovery.newest"])
    }

    func test_recentlyAddedSkipsVideosAlreadyInContinueWatching() {
        let continueWatching = Hub(id: "movie.inprogress", title: "Continue Watching", items: [item("v1")])
        let snapshot = LibraryDiscoverySnapshot(
            browsePath: youtubePath,
            recent: (1...3).map { item("v\($0)") }
        )

        let hubs = LibraryDiscoveryProjection.hubs(for: youtube, snapshot: snapshot, existing: [continueWatching])

        XCTAssertEqual(hub("plinx.discovery.recentlyAdded", in: hubs)?.items.map(\.id), ["v2", "v3"])
    }

    // MARK: - See all

    func test_serverBackedRowsCarryAnEndpointForSeeAll() throws {
        let snapshot = LibraryDiscoverySnapshot(
            browsePath: youtubePath,
            recent: (1...3).map { item("v\($0)") },
            newest: [item("v3"), item("v1")],
            unwatched: [item("v2")]
        )

        let hubs = LibraryDiscoveryProjection.hubs(for: youtube, snapshot: snapshot, existing: [])

        for id in ["plinx.discovery.recentlyAdded", "plinx.discovery.newest", "plinx.discovery.unwatched"] {
            let row = try XCTUnwrap(hub(id, in: hubs))
            XCTAssertFalse(row.key.isEmpty, "\(id) pages the server")
            XCTAssertTrue(row.canOpenDetail)
            XCTAssertTrue(row.hasMoreItems)
            let endpoint = try XCTUnwrap(PlexEndpoint(key: row.key))
            XCTAssertEqual(endpoint.path, youtubePath, "\(id) must page a real section endpoint")
        }

        let unwatched = try XCTUnwrap(PlexEndpoint(key: try XCTUnwrap(hub("plinx.discovery.unwatched", in: hubs)).key))
        XCTAssertEqual(unwatched.queryItems.first { $0.name == "unwatched" }?.value, "1")
        XCTAssertEqual(unwatched.queryItems.first { $0.name == "sort" }?.value, "addedAt:desc")
        let newest = try XCTUnwrap(PlexEndpoint(key: try XCTUnwrap(hub("plinx.discovery.newest", in: hubs)).key))
        XCTAssertEqual(newest.queryItems.first { $0.name == "sort" }?.value, "originallyAvailableAt:desc")
    }

    func test_hubKeyIncludesTheLibraryTypeFilter() throws {
        let key = LibraryDiscoveryQuery.recentlyAdded.hubKey(path: "/library/sections/1/all", typeQuery: "1")
        let endpoint = try XCTUnwrap(PlexEndpoint(key: key))

        XCTAssertEqual(endpoint.path, "/library/sections/1/all")
        XCTAssertEqual(endpoint.queryItems.first { $0.name == "type" }?.value, "1")
        XCTAssertEqual(endpoint.queryItems.first { $0.name == "sort" }?.value, "addedAt:desc")
        XCTAssertEqual(endpoint.queryItems.first { $0.name == "includeCollections" }?.value, "0")
        XCTAssertEqual(
            endpoint.queryItems,
            LibraryDiscoveryQuery.recentlyAdded.queryItems(typeQuery: "1"),
            "The row's request and its page use one query"
        )
    }

    func test_localRowsHaveNoKeyAndOpenTheirOwnItems() throws {
        let pool = (1...4).map { item("a\($0)", channel: "Alpha") } + (1...4).map { item("b\($0)", channel: "Beta") }
        let snapshot = LibraryDiscoverySnapshot(browsePath: youtubePath, recent: pool)

        let hubs = LibraryDiscoveryProjection.hubs(for: youtube, snapshot: snapshot, existing: [])

        let channel = try XCTUnwrap(hub("plinx.discovery.channel.alpha", in: hubs))
        XCTAssertEqual(channel.key, "")
        XCTAssertFalse(channel.hasMoreItems)
        XCTAssertTrue(channel.canOpenDetail)
    }

    /// `Hub.canOpenDetail` decides whether a row offers "see all".
    func test_seeAllOpensLocalRowsWithItemsOnly() {
        let local = Hub(
            id: "plinx.discovery.watchAgain", key: "", hubKey: nil, title: "Watch Again",
            size: 1, more: false, items: [item("v1")], server: plex
        )
        let emptyLocal = Hub(
            id: "plinx.discovery.watchAgain", key: "", hubKey: nil, title: "Watch Again",
            size: 0, more: false, items: [], server: plex
        )
        let noServer = Hub(id: "merged", title: "Merged", items: [item("v1")])
        let keyedWithServer = Hub(
            id: "movie.recentlyadded", key: "/hubs/sections/6/recentlyAdded", hubKey: nil,
            title: "Recently Added", size: 1, more: true, items: [item("v1")], server: plex
        )
        let keyedWithoutServer = Hub(
            id: "movie.recentlyadded", key: "/hubs/sections/6/recentlyAdded", hubKey: nil,
            title: "Recently Added", size: 1, more: true, items: [item("v1")]
        )

        XCTAssertTrue(local.canOpenDetail)
        XCTAssertFalse(emptyLocal.canOpenDetail, "An empty key would page the server root")
        XCTAssertFalse(noServer.canOpenDetail)
        XCTAssertTrue(keyedWithServer.canOpenDetail)
        XCTAssertFalse(keyedWithoutServer.canOpenDetail)
    }

    // MARK: - Fixtures

    private func hub(_ id: String, in hubs: [Hub]) -> Hub? {
        hubs.first { $0.id == id }
    }

    private func item(
        _ id: String,
        channel: String? = nil,
        genre: String? = nil,
        viewCount: Int? = nil,
        lastViewedAt: TimeInterval? = nil,
        server: ServerIdentity? = nil
    ) -> MediaDisplayItem {
        .playable(
            MediaItem.make(
                id: id,
                server: server ?? plex,
                title: id,
                genres: genre.map { [$0] } ?? [],
                contentRating: "TV-Y",
                studio: channel,
                lastViewedAt: lastViewedAt.map(Date.init(timeIntervalSince1970:)),
                viewCount: viewCount
            )
        )
    }
}
