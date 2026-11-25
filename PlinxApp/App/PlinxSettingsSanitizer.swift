import Foundation

/// Launch-time corrections that keep absorbed settings inside the Plinx
/// product scope, whatever an earlier build or a restored backup persisted.
@MainActor
enum PlinxSettingsSanitizer {
    static func applyPlinxDefaults(
        _ settingsManager: SettingsManager,
        userDefaults: UserDefaults = .standard
    ) {
        guard !hasPersistedDisplayCollections(in: userDefaults) else { return }
        settingsManager.setDisplayCollections(false)
    }

    /// Everything Plinx does not ship to kids: Live TV and the absorbed
    /// settings Plinx hides from its settings screens.
    ///
    /// Seerr has no switch here. Whether a child sees Seerr is decided per
    /// profile when it becomes active (`DiscoverSeerr`, `SeerrKidAccess`): only
    /// while `PlinxFeatureFlags.seerrKidRequests` is on (a compile-time `false`
    /// in Release until Seerr ships there) and the profile has a working Seerr
    /// link of its own, Seerr 3.4.0 or later and a permission review that
    /// passed.
    static func disableUnsupportedFeatures(_ settingsManager: SettingsManager) {
        disableLiveTV(settingsManager)
        resetHiddenSettings(settingsManager)
    }

    /// Live TV programs and channels carry no rating, so per-item filtering
    /// cannot fail closed (hard-fork decision D5). The safety boundary also
    /// turns the capability off; this keeps the startup tab from asking for it.
    static func disableLiveTV(_ settingsManager: SettingsManager) {
        guard settingsManager.interface.displayLiveTVTab else { return }
        settingsManager.setDisplayLiveTVTab(false)
    }

    /// Settings Plinx does not offer, pinned to the values its kid-facing
    /// screens assume, so a value persisted by an earlier build or a restored
    /// backup cannot switch them back on with no way for a parent to see it.
    static func resetHiddenSettings(_ settingsManager: SettingsManager) {
        if settingsManager.interface.homeHero != .off {
            settingsManager.setHomeHero(.off)
        }
        // Subtitle search writes to the server; it is a parent-only action.
        if settingsManager.playback.automaticSubtitleSearch {
            settingsManager.setAutomaticSubtitleSearch(false)
        }
    }

    private static func hasPersistedDisplayCollections(in defaults: UserDefaults) -> Bool {
        guard let data = defaults.data(forKey: "strimr.settings"),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let interface = object["interface"] as? [String: Any]
        else {
            return false
        }
        return interface["displayCollections"] != nil
    }
}
