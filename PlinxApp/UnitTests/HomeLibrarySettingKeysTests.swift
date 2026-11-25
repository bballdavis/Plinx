@testable import Plinx
import XCTest

/// Home screen settings (`plinx.homeHiddenLibraryIds`, `plinx.homeLibraryOrder`) stored plain library ids before
/// multi-server. `HomeLibrarySettingKeys.migrated` adds an id's stable key only when exactly one loaded library has
/// that id, so a setting is never copied to a library on the wrong server, and keeps the plain id for libraries of
/// other profiles' servers, which are not loaded.
final class HomeLibrarySettingKeysTests: XCTestCase {
    private let serverA = ServerIdentity(provider: .plex, id: "server-a")
    private let serverB = ServerIdentity(provider: .plex, id: "server-b")
    private let jellyfin = ServerIdentity(provider: .jellyfin, id: "server-j")

    func test_uniquePlainIdGainsTheStableKeyOfItsLibrary() {
        let movies = library("1", on: serverA)
        let shows = library("2", on: serverA)

        let migrated = HomeLibrarySettingKeys.migrated(["2", "1"], libraries: [movies, shows])

        XCTAssertEqual(
            migrated,
            ["plex:server-a:2", "2", "plex:server-a:1", "1"],
            "Order is kept, and each plain id stays after its stable key."
        )
        XCTAssertEqual(HomeLibrarySettingKeys.key(for: movies), "plex:server-a:1")
    }

    /// Profile A sees server A and profile B sees server B, and both servers have libraries `1` and `2`. The settings
    /// are shared by the device, but each migration sees only the active profile's libraries: migrating as A must
    /// leave B's libraries hidden and in order.
    func test_migratingAsOneProfileKeepsTheSettingsForAnotherProfilesLibraries() {
        let profileA = [library("1", on: serverA), library("2", on: serverA)]
        let profileB = [library("1", on: serverB), library("2", on: serverB)]
        let hidden = ["1"]
        let order = ["2", "1"]

        let hiddenAfterA = HomeLibrarySettingKeys.migrated(hidden, libraries: profileA)
        let orderAfterA = HomeLibrarySettingKeys.migrated(order, libraries: profileA)

        XCTAssertEqual(hiddenAfterA, ["plex:server-a:1", "1"])
        XCTAssertEqual(projectedTitles(of: profileA, hidden: hiddenAfterA, order: orderAfterA), ["A2"])
        XCTAssertEqual(
            projectedTitles(of: profileB, hidden: hiddenAfterA, order: orderAfterA),
            ["B2"],
            "Profile B's library 1 is still hidden through the plain id"
        )
        XCTAssertEqual(
            projectedTitles(of: profileB, hidden: [], order: orderAfterA),
            ["B2", "B1"],
            "Profile B's libraries keep the stored order"
        )

        let hiddenAfterB = HomeLibrarySettingKeys.migrated(hiddenAfterA, libraries: profileB)
        let orderAfterB = HomeLibrarySettingKeys.migrated(orderAfterA, libraries: profileB)

        XCTAssertEqual(Set(hiddenAfterB), ["plex:server-a:1", "plex:server-b:1", "1"])
        XCTAssertEqual(orderAfterB, ["plex:server-a:2", "plex:server-b:2", "2", "plex:server-a:1", "plex:server-b:1", "1"])
        XCTAssertEqual(projectedTitles(of: profileA, hidden: hiddenAfterB, order: orderAfterB), ["A2"])
        XCTAssertEqual(projectedTitles(of: profileB, hidden: hiddenAfterB, order: orderAfterB), ["B2"])
    }

    func test_ambiguousPlainIdIsKeptAsStored() {
        let libraries = [library("1", on: serverA), library("1", on: serverB)]

        XCTAssertEqual(HomeLibrarySettingKeys.migrated(["1"], libraries: libraries), ["1"])
    }

    func test_unmatchedPlainIdIsKeptAsStored() {
        let libraries = [library("1", on: serverA)]

        XCTAssertEqual(HomeLibrarySettingKeys.migrated(["7"], libraries: libraries), ["7"])
        XCTAssertEqual(HomeLibrarySettingKeys.migrated(["7"], libraries: []), ["7"])
    }

    func test_duplicatesAreDroppedAfterMigration() {
        let libraries = [library("1", on: serverA), library("abc", on: jellyfin)]

        let migrated = HomeLibrarySettingKeys.migrated(
            ["1", "plex:server-a:1", "abc", "abc", "9", "9"],
            libraries: libraries,
        )

        XCTAssertEqual(migrated, ["plex:server-a:1", "1", "jellyfin:server-j:abc", "abc", "9"])
    }

    func test_stableKeysAreLeftAlone() {
        let libraries = [library("1", on: serverA)]
        // Already migrated, and one for a server that is not loaded: neither is touched.
        let stored = ["plex:server-a:1", "plex:server-gone:4"]

        let migrated = HomeLibrarySettingKeys.migrated(stored, libraries: libraries)

        XCTAssertEqual(migrated, stored)
        XCTAssertEqual(HomeLibrarySettingKeys.migrated(migrated, libraries: libraries), stored, "Idempotent.")
    }

    func test_migrationIsIdempotentWithPlainIdsKept() {
        let libraries = [library("1", on: serverA), library("2", on: serverA)]
        let once = HomeLibrarySettingKeys.migrated(["2", "1", "9"], libraries: libraries)

        XCTAssertEqual(HomeLibrarySettingKeys.migrated(once, libraries: libraries), once)
    }

    func test_keysForALibraryAcceptBothStoredForms() {
        let movies = library("1", on: serverA)

        let keys = HomeLibrarySettingKeys.keys(for: movies)

        XCTAssertEqual(keys.first, "plex:server-a:1", "The stable key is written; the plain id is only read.")
        XCTAssertTrue(keys.contains("1"))
    }

    private func library(_ id: String, on server: ServerIdentity) -> Library {
        let serverLetter = server == serverB ? "B" : server == jellyfin ? "J" : "A"
        // Video libraries without an agent each get their own Home row, so the rows show visibility and order.
        return Library(
            id: id,
            title: "\(serverLetter)\(id)",
            type: .movie,
            agent: "tv.plex.agents.none",
            server: server
        )
    }

    /// The libraries of the Recently Added rows Home shows for `libraries`, in order.
    private func projectedTitles(of libraries: [Library], hidden: [String], order: [String]) -> [String] {
        let catalogs = libraries.map { library in
            LibraryCatalogResult(
                library: library,
                items: [makeProjectionItem("\(library.title)-item", type: .movie, contentRating: "G")]
            )
        }
        let rows = HomeRecentlyAddedProjection.rows(
            from: catalogs,
            hiddenLibraryIDs: Set(hidden),
            libraryOrder: order,
            combineMoviesTV: true
        )
        return rows.flatMap(\.libraries).compactMap { identity in
            libraries.first { $0.identity == identity }?.title
        }
    }
}
