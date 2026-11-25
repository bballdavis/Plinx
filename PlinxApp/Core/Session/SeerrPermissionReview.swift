import Foundation

/// What a profile's Seerr user may do, judged for a kid. Re-read at every sign-in.
///
/// - Admin is blocked outright: it means the profile resolved to the owner or an admin.
/// - Managing settings, users or requests, auto-approve (any variant) and auto-request (any variant) are blocked until
///   a parent taps Allow anyway for this profile and this Seerr user: requests would skip the parent, or the user could
///   act on other family members' requests.
/// - Request View, advanced requests and 4K only warn: Plinx lists only the kid's own requests and never sends those
///   options.
struct SeerrPermissionReview: Equatable, Sendable {
    let permissions: Int

    static let needsParentApproval: [SeerrPermission] = [
        .manageSettings, .manageUsers, .manageRequests,
        .autoApprove, .autoApproveMovie, .autoApproveTV,
        .autoApprove4K, .autoApprove4KMovie, .autoApprove4KTV,
        .autoRequest, .autoRequestMovie, .autoRequestTV,
    ]

    static let warnings: [SeerrPermission] = [
        .requestView, .requestAdvanced, .request4K, .request4KMovie, .request4KTV,
    ]

    var isAdministrator: Bool {
        has(.admin)
    }

    /// The permissions that keep the user blocked until a parent allows them.
    var risky: [SeerrPermission] {
        Self.needsParentApproval.filter(has)
    }

    var warned: [SeerrPermission] {
        Self.warnings.filter(has)
    }

    /// Without any request permission, titles can be shown but not asked for.
    var canRequest: Bool {
        isAdministrator || has(.request) || has(.requestMovie) || has(.requestTV)
    }

    /// The user's own bits only: unlike `SeerrPermissionService`, Admin does not stand for every other permission here.
    private func has(_ permission: SeerrPermission) -> Bool {
        permissions & permission.rawValue != 0
    }
}

/// A parent's "Allow anyway" for a profile whose Seerr user has risky permissions, by profile. It holds for that Seerr
/// user with exactly those permissions, and is cleared when either changes.
@MainActor
final class SeerrPermissionOverrideStore {
    static let storageKey = "plinx.seerr.permissionOverrides"

    struct Override: Codable, Equatable {
        let seerrUserID: Int
        let permissions: Int
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func allows(profileID: String, user: SeerrUser) -> Bool {
        load()[profileID] == Override(seerrUserID: user.id, permissions: user.permissions ?? 0)
    }

    /// The parent's "Allow anyway". Never for an administrator.
    func allow(profileID: String, user: SeerrUser) {
        guard !SeerrPermissionReview(permissions: user.permissions ?? 0).isAdministrator else { return }
        var overrides = load()
        overrides[profileID] = Override(seerrUserID: user.id, permissions: user.permissions ?? 0)
        save(overrides)
    }

    /// Clears the profile's override when it was given for another Seerr user or other permissions.
    func reconcile(profileID: String, user: SeerrUser) {
        var overrides = load()
        guard let override = overrides[profileID],
              override != Override(seerrUserID: user.id, permissions: user.permissions ?? 0)
        else { return }
        overrides[profileID] = nil
        save(overrides)
    }

    func remove(profileIDs: [String]) {
        var overrides = load()
        let before = overrides.count
        for profileID in profileIDs {
            overrides[profileID] = nil
        }
        guard overrides.count != before else { return }
        save(overrides)
    }

    func removeAll() {
        defaults.removeObject(forKey: Self.storageKey)
    }

    private func load() -> [String: Override] {
        guard let data = defaults.data(forKey: Self.storageKey),
              let overrides = try? JSONDecoder().decode([String: Override].self, from: data)
        else { return [:] }
        return overrides
    }

    private func save(_ overrides: [String: Override]) {
        guard let data = try? JSONEncoder().encode(overrides) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }
}
