import Foundation
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// Recommended rows of each library (Settings > Kids and content > Libraries)
//
// Stored in `plinx.libraryViewSettings.v1` as JSON `[key: PlinxLibraryViewSettings]`.
// New entries are keyed by `LibraryIdentity.stableKey`
// (`<provider>:<serverID>:<libraryID>`), so two servers with a library id `1`
// never share a setting. Builds before the settings restructure keyed entries
// by the plain library id. Reads honor both forms (stable key first), and
// `LibraryViewSettingKeys.migrateStoredKeys` copies a plain-id entry to the
// stable key of the one library that has it once every enabled server's
// libraries are loaded. The plain-id entry is kept: the setting is shared by
// every profile on the device, but only the active profile's servers are
// loaded, so another profile's library with the same id may still read it.
// An id that several loaded libraries share, or none, gets no copy. No
// family's choice is lost.
// ─────────────────────────────────────────────────────────────────────────────

struct PlinxLibraryViewSettings: Codable, Equatable {
    var hiddenRecommendSectionIds: [String] = []
    var recommendSectionOrder: [String] = []
}

/// Keys of `plinx.libraryViewSettings.v1`.
enum LibraryViewSettingKeys {
    static let storageKey = "plinx.libraryViewSettings.v1"

    /// The key written for `library`.
    static func key(for library: Library) -> String {
        library.identity.stableKey
    }

    /// The stored entry for `library`: its stable key, then its plain library id.
    static func entry(
        for library: Library,
        in stored: [String: PlinxLibraryViewSettings]
    ) -> PlinxLibraryViewSettings? {
        stored[key(for: library)] ?? stored[library.id]
    }

    /// Copies each entry stored under a plain library id to the stable key of
    /// the one library in `libraries` with that id, unless that key already has
    /// an entry. The plain-id entry stays: `libraries` holds only the active
    /// profile's servers, and a library with the same id on another profile's
    /// server still falls back to it. An id that several libraries share, or
    /// none, gets no copy.
    static func migrated(
        _ stored: [String: PlinxLibraryViewSettings],
        libraries: [Library]
    ) -> [String: PlinxLibraryViewSettings] {
        var result = stored
        for (storedKey, settings) in stored where LibraryIdentity(stableKey: storedKey) == nil {
            let matches = libraries.filter { $0.id == storedKey }
            guard matches.count == 1 else { continue }
            let stableKey = key(for: matches[0])
            if result[stableKey] == nil {
                result[stableKey] = settings
            }
        }
        return result
    }

    /// Copies the plain ids once every enabled server's libraries are known:
    /// an id is only unambiguous when no server is missing from the comparison.
    /// Writes only when something changes.
    @MainActor
    static func migrateStoredKeys(
        settingsManager: SettingsManager,
        libraryStore: LibraryStore,
        registry: ServerRegistry
    ) {
        let enabledServers = Set(registry.enabledSessions.map(\.identity))
        guard !enabledServers.isEmpty,
              enabledServers.isSubset(of: libraryStore.librariesByServer.keys)
        else { return }
        settingsManager.plinxMigrateLibraryViewSettingKeys(libraries: libraryStore.libraries)
    }
}

@MainActor
extension SettingsManager {
    func plinxLibraryViewSettings(for library: Library) -> PlinxLibraryViewSettings {
        LibraryViewSettingKeys.entry(for: library, in: libraryViewSettingsStorage) ?? PlinxLibraryViewSettings()
    }

    func plinxSetRecommendSectionHidden(_ hidden: Bool, library: Library, sectionId: String) {
        var entry = plinxLibraryViewSettings(for: library)
        var hiddenSet = Set(entry.hiddenRecommendSectionIds)
        if hidden {
            hiddenSet.insert(sectionId)
        } else {
            hiddenSet.remove(sectionId)
        }
        entry.hiddenRecommendSectionIds = hiddenSet.sorted()
        store(entry, for: library)
    }

    func plinxSetRecommendSectionOrder(_ sectionIds: [String], library: Library) {
        var entry = plinxLibraryViewSettings(for: library)
        entry.recommendSectionOrder = sectionIds
        store(entry, for: library)
    }

    func plinxResolvedRecommendSectionIds(for library: Library, availableSectionIds: [String]) -> [String] {
        let available = Set(availableSectionIds)
        return plinxLibraryViewSettings(for: library).recommendSectionOrder.filter { available.contains($0) }
    }

    /// See `LibraryViewSettingKeys.migrated`.
    func plinxMigrateLibraryViewSettingKeys(libraries: [Library]) {
        let stored = libraryViewSettingsStorage
        let migrated = LibraryViewSettingKeys.migrated(stored, libraries: libraries)
        if migrated != stored {
            libraryViewSettingsStorage = migrated
        }
    }

    /// Writes under the stable key. A plain-id entry shared with other
    /// libraries stays for them.
    private func store(_ entry: PlinxLibraryViewSettings, for library: Library) {
        var all = libraryViewSettingsStorage
        all[LibraryViewSettingKeys.key(for: library)] = entry
        libraryViewSettingsStorage = all
    }

    private var libraryViewSettingsStorage: [String: PlinxLibraryViewSettings] {
        get {
            guard
                let data = UserDefaults.standard.data(forKey: LibraryViewSettingKeys.storageKey),
                let decoded = try? JSONDecoder().decode([String: PlinxLibraryViewSettings].self, from: data)
            else {
                return [:]
            }
            return decoded
        }
        set {
            guard let data = try? JSONEncoder().encode(newValue) else { return }
            UserDefaults.standard.set(data, forKey: LibraryViewSettingKeys.storageKey)
        }
    }
}
