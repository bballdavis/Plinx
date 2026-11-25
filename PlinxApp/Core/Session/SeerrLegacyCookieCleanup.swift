import Foundation

/// Earlier builds signed in to Seerr on `URLSession.shared`, which left Seerr's `connect.sid` session cookie in
/// `HTTPCookieStorage.shared`. Plinx no longer sends or reads it: every Seerr request goes through a connection of its
/// own (`SeerrConnection`). Once per install, at launch, the leftover cookie for the configured Seerr host is deleted,
/// so a Seerr sign-in an earlier build made can't outlive the update on the device.
enum SeerrLegacyCookieCleanup {
    static let completedKey = "plinx.seerr.legacyCookiesCleared"
    static let cookieName = "connect.sid"

    /// Deletes the configured Seerr host's `connect.sid` cookies from `storage` the first time it runs on this install,
    /// and returns how many it deleted. Later runs do nothing.
    @discardableResult
    static func runOnce(
        baseURL: URL?,
        defaults: UserDefaults = .standard,
        storage: HTTPCookieStorage = .shared,
    ) -> Int {
        guard !defaults.bool(forKey: completedKey) else { return 0 }
        defaults.set(true, forKey: completedKey)
        guard let host = baseURL?.host?.lowercased(), !host.isEmpty else { return 0 }
        let leftovers = (storage.cookies ?? []).filter { cookie in
            cookie.name == cookieName && matches(domain: cookie.domain, host: host)
        }
        leftovers.forEach(storage.deleteCookie)
        return leftovers.count
    }

    /// A cookie for `domain` is sent to `host`: the same host, or a parent domain (`.example.com`).
    static func matches(domain: String, host: String) -> Bool {
        var domain = domain.lowercased()
        if domain.hasPrefix(".") {
            domain.removeFirst()
        }
        guard !domain.isEmpty else { return false }
        return host == domain || host.hasSuffix("." + domain)
    }
}
