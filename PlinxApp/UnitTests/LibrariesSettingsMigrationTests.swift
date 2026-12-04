@testable import Plinx
import XCTest

/// Recommended-row settings (`plinx.libraryViewSettings.v1`) were keyed by the plain library id, so two servers with
/// a library `1` shared one setting. They are now keyed by `LibraryIdentity.stableKey`; `LibraryViewSettingKeys`
/// copies a plain id to its library's stable key only when exactly one loaded library has that id, keeps the plain
/// id for libraries of other profiles' servers, and reads honor both forms, so no family's choice is lost.
@MainActor
final class LibrariesSettingsMigrationTests: XCTestCase {
    private let serverA = ServerIdentity(provider: .plex, id: "server-a")
    private let serverB = ServerIdentity(provider: .plex, id: "server-b")
    private let jellyfin = ServerIdentity(provider: .jellyfin, id: "server-j")

    private let hideNewest = PlinxLibraryViewSettings(hiddenRecommendSectionIds: ["newest"], recommendSectionOrder: [])
    private let unwatchedFirst = PlinxLibraryViewSettings(
        hiddenRecommendSectionIds: [],
        recommendSectionOrder: ["unwatched", "newest"]
    )

    func test_uniquePlainIdIsCopiedToTheStableKeyWithItsChoices() {
        let movies = library("1", on: serverA)
        let shows = library("abc", on: jellyfin)

        let migrated = LibraryViewSettingKeys.migrated(
            ["1": hideNewest, "abc": unwatchedFirst],
            libraries: [movies, shows]
        )

        XCTAssertEqual(migrated, [
            "1": hideNewest,
            "abc": unwatchedFirst,
            "plex:server-a:1": hideNewest,
            "jellyfin:server-j:abc": unwatchedFirst,
        ])
    }

    /// Profile A sees server A and profile B sees server B, and both servers have a library `1`. The setting is shared
    /// by the device, but each migration sees only the active profile's libraries: migrating as B must leave A's
    /// library its choice.
    func test_migratingAsOneProfileKeepsTheChoiceForAnotherProfilesLibrary() {
        let profileALibrary = library("1", on: serverA)
        let profileBLibrary = library("1", on: serverB)

        let afterB = LibraryViewSettingKeys.migrated(["1": hideNewest], libraries: [profileBLibrary])
        XCTAssertEqual(LibraryViewSettingKeys.entry(for: profileBLibrary, in: afterB), hideNewest)
        XCTAssertEqual(
            LibraryViewSettingKeys.entry(for: profileALibrary, in: afterB),
            hideNewest,
            "Profile A's library still reads the plain id"
        )

        let afterA = LibraryViewSettingKeys.migrated(afterB, libraries: [profileALibrary])
        XCTAssertEqual(afterA["plex:server-a:1"], hideNewest)
        XCTAssertEqual(afterA["plex:server-b:1"], hideNewest)
    }

    func test_ambiguousPlainIdStaysAsStored() {
        let libraries = [library("1", on: serverA), library("1", on: serverB)]

        let migrated = LibraryViewSettingKeys.migrated(["1": hideNewest], libraries: libraries)

        XCTAssertEqual(migrated, ["1": hideNewest])
        XCTAssertEqual(
            LibraryViewSettingKeys.entry(for: libraries[0], in: migrated),
            hideNewest,
            "Both libraries keep reading the shared choice."
        )
        XCTAssertEqual(LibraryViewSettingKeys.entry(for: libraries[1], in: migrated), hideNewest)
    }

    func test_unmatchedPlainIdStaysAsStored() {
        XCTAssertEqual(
            LibraryViewSettingKeys.migrated(["7": hideNewest], libraries: [library("1", on: serverA)]),
            ["7": hideNewest]
        )
        XCTAssertEqual(LibraryViewSettingKeys.migrated(["7": hideNewest], libraries: []), ["7": hideNewest])
    }

    func test_existingStableEntryWinsAndMigrationIsIdempotent() {
        let movies = library("1", on: serverA)
        let stored = ["1": hideNewest, "plex:server-a:1": unwatchedFirst, "plex:server-gone:4": hideNewest]

        let migrated = LibraryViewSettingKeys.migrated(stored, libraries: [movies])

        XCTAssertEqual(migrated, stored, "The stable entry is not overwritten and the plain id is kept")
        XCTAssertEqual(LibraryViewSettingKeys.entry(for: movies, in: migrated), unwatchedFirst)
        XCTAssertEqual(LibraryViewSettingKeys.migrated(migrated, libraries: [movies]), migrated)
    }

    func test_readsPreferTheStableKeyAndFallBackToThePlainId() {
        let movies = library("1", on: serverA)

        XCTAssertEqual(LibraryViewSettingKeys.entry(for: movies, in: ["1": hideNewest]), hideNewest)
        XCTAssertEqual(
            LibraryViewSettingKeys.entry(for: movies, in: ["1": hideNewest, "plex:server-a:1": unwatchedFirst]),
            unwatchedFirst
        )
        XCTAssertNil(LibraryViewSettingKeys.entry(for: movies, in: ["2": hideNewest]))
    }

    /// Editing one of two libraries that share a plain id writes only that library's stable key, starting from the
    /// shared choice; the other library keeps reading the shared one.
    func test_editingAnAmbiguousLibraryWritesItsStableKeyOnly() throws {
        let key = LibraryViewSettingKeys.storageKey
        let original = UserDefaults.standard.data(forKey: key)
        addTeardownBlock {
            if let original {
                UserDefaults.standard.set(original, forKey: key)
            } else {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }
        let first = library("1", on: serverA)
        let second = library("1", on: serverB)
        let settings = makeSettings()
        UserDefaults.standard.set(try JSONEncoder().encode(["1": hideNewest]), forKey: key)

        settings.plinxSetRecommendSectionOrder(["unwatched"], library: first)

        XCTAssertEqual(
            settings.plinxLibraryViewSettings(for: first),
            PlinxLibraryViewSettings(hiddenRecommendSectionIds: ["newest"], recommendSectionOrder: ["unwatched"])
        )
        XCTAssertEqual(settings.plinxLibraryViewSettings(for: second), hideNewest)

        settings.plinxMigrateLibraryViewSettingKeys(libraries: [first, second])
        XCTAssertEqual(settings.plinxLibraryViewSettings(for: second), hideNewest, "Still ambiguous: kept.")
    }

    private func library(_ id: String, on server: ServerIdentity) -> Library {
        Library(id: id, title: "Library \(id)", type: .movie, server: server)
    }

    private func makeSettings() -> SettingsManager {
        let suite = "LibrariesSettingsMigrationTests-\(UUID().uuidString)"
        addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: suite) }
        return SettingsManager(userDefaults: UserDefaults(suiteName: suite)!)
    }
}
