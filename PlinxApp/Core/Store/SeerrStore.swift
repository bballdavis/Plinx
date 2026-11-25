import Foundation
import Observation

/// The family's Seerr server address, and what the dormant upstream Seerr screens read.
///
/// It no longer signs in or calls Seerr at launch: Plinx signs in to Seerr only as the active profile's own Seerr user,
/// through `SeerrProfileSession` (`SessionManager.seerrSession(baseURL:)`), whose cookies never reach
/// `HTTPCookieStorage.shared`.
@MainActor
@Observable
final class SeerrStore {
    @ObservationIgnored private let defaults: UserDefaults
    /// Kept from Strimr, so a family's saved server stays.
    static let baseURLKey = "strimr.seerr.baseURL"

    private(set) var baseURLString: String?
    private(set) var user: SeerrUser?
    private(set) var quota: SeerrUserQuota?
    private(set) var settings: SeerrSettings?
    private(set) var isHydrating = false

    init(userDefaults: UserDefaults = .standard) {
        defaults = userDefaults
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

    func setBaseURL(_ urlString: String) {
        baseURLString = urlString
        defaults.set(baseURLString, forKey: Self.baseURLKey)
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
