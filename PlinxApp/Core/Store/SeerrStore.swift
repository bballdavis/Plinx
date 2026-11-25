import Foundation
import Observation

/// The family's Seerr server address, and what the dormant upstream Seerr screens read.
///
/// It no longer signs in or calls Seerr at launch: Plinx signs in to Seerr only as the active profile's own Seerr user,
/// through `SeerrProfileSession` (`SessionManager.seerrSession(baseURL:)`), whose cookies never reach
/// `HTTPCookieStorage.shared`. Parent settings (Settings › Requests › Seerr) are the only place that sets the address.
@MainActor
@Observable
final class SeerrStore {
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let certifications: SeerrCertificationStore?
    @ObservationIgnored private let sessions: SeerrSessions?
    /// Kept from Strimr, so a family's saved server stays.
    static let baseURLKey = "strimr.seerr.baseURL"

    private(set) var baseURLString: String?
    private(set) var user: SeerrUser?
    private(set) var quota: SeerrUserQuota?
    private(set) var settings: SeerrSettings?
    private(set) var isHydrating = false

    /// - Parameters:
    ///   - certifications: The certification cache to clear when the server changes; the app's shared one unless a
    ///     test gives its own.
    ///   - sessions: The profiles' Seerr sessions and the local users and overrides parents set
    ///     (`SessionManager.seerr`), forgotten when the server changes.
    init(
        userDefaults: UserDefaults = .standard,
        certifications: SeerrCertificationStore? = nil,
        sessions: SeerrSessions? = nil
    ) {
        defaults = userDefaults
        self.certifications = certifications
        self.sessions = sessions
        baseURLString = userDefaults.string(forKey: Self.baseURLKey)
    }

    var isLoggedIn: Bool {
        user != nil
    }

    /// The saved server, when it is a URL Plinx can reach.
    var baseURL: URL? {
        guard let baseURLString, let url = URL(string: baseURLString), url.scheme != nil, url.host != nil else {
            return nil
        }
        return url
    }

    /// Saves the family's server. Replacing a server with another (not the same one written differently) forgets the
    /// old one: see `forgetCurrentServer()`.
    func setBaseURL(_ urlString: String) {
        if let oldURL = baseURL {
            let oldServer = SeerrCertificationStore.serverKey(for: oldURL)
            let newServer = URL(string: urlString).map(SeerrCertificationStore.serverKey(for:))
            if newServer != oldServer {
                forgetCurrentServer()
            }
        }
        baseURLString = urlString
        defaults.set(baseURLString, forKey: Self.baseURLKey)
    }

    /// Removes the family's server, forgetting it (`forgetCurrentServer()`).
    func removeServer() {
        if baseURL != nil {
            forgetCurrentServer()
        }
        baseURLString = nil
        defaults.removeObject(forKey: Self.baseURLKey)
    }

    /// Everything tied to the saved server: the certifications cached for it, every profile's session (logged out),
    /// the local users and "Allow anyway" overrides parents gave for its users, and the dormant screens' user data.
    private func forgetCurrentServer() {
        if let oldURL = baseURL {
            let store = certifications ?? .shared
            store.removeAll(server: SeerrCertificationStore.serverKey(for: oldURL))
            store.save()
        }
        sessions?.forgetServer()
        user = nil
        quota = nil
        settings = nil
    }

    func setUser(_ user: SeerrUser?) {
        self.user = user
    }

    func setQuota(_ quota: SeerrUserQuota?) {
        self.quota = quota
    }

    func setSettings(_ settings: SeerrSettings?) {
        self.settings = settings
    }

    func clearUser() {
        user = nil
        quota = nil
    }
}
