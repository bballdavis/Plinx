import Foundation

/// What a profile's Seerr user may do, judged for a kid. Re-read at every sign-in.
///
/// - Admin is blocked outright: it means the profile resolved to the owner or an admin. Seerr's first user (id 1) owns
///   the server and counts as Admin whatever its bits say.
/// - A user Seerr sends without its permissions is never reviewed: `SeerrProfileSession` refuses it
///   (`SeerrSessionError.unreadablePermissions`), so a missing value never reads as "no permissions".
/// - Managing settings, users or requests, auto-approve (any variant) and auto-request (any variant) are blocked until
///   a parent taps Allow anyway for this profile and this Seerr user: requests would skip the parent, or the user could
///   act on other family members' requests.
/// - Request View, advanced requests and 4K only warn: Plinx lists only the kid's own requests and never sends those
///   options.
struct SeerrPermissionReview: Equatable, Sendable {
    /// Seerr's first user, the server owner.
    static let ownerUserID = 1

    let permissions: Int
    /// The user is Seerr's owner (`ownerUserID`).
    var isOwner = false

    /// The review of `user`, or `nil` when Seerr sent no permissions for it: unknown permissions are not reviewed.
    init?(user: SeerrUser) {
        guard let permissions = user.permissions else { return nil }
        self.init(permissions: permissions, isOwner: user.id == Self.ownerUserID)
    }

    init(permissions: Int, isOwner: Bool = false) {
        self.permissions = permissions
        self.isOwner = isOwner
    }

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
        isOwner || has(.admin)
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

    /// Whether the user may ask for a title of this kind: Request, or Request Movie or Request TV for that kind.
    func canRequest(_ kind: SeerrTitleRef.Kind) -> Bool {
        isAdministrator || has(.request) || has(kind == .movie ? .requestMovie : .requestTV)
    }

    /// The user's own bits only: unlike `SeerrPermissionService`, Admin does not stand for every other permission here.
    private func has(_ permission: SeerrPermission) -> Bool {
        permissions & permission.rawValue != 0
    }
}

/// A parent's "Allow anyway" for a profile whose Seerr user has risky permissions, by profile. It holds for that Seerr
/// user with exactly those permissions, and is cleared when either changes. A user whose permissions Seerr did not send
/// is never allowed.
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
        guard let permissions = user.permissions else { return false }
        return load()[profileID] == Override(seerrUserID: user.id, permissions: permissions)
    }

    /// The parent's "Allow anyway". Never for an administrator or the owner, nor for unknown permissions.
    func allow(profileID: String, user: SeerrUser) {
        guard let review = SeerrPermissionReview(user: user), !review.isAdministrator else { return }
        var overrides = load()
        overrides[profileID] = Override(seerrUserID: user.id, permissions: review.permissions)
        save(overrides)
    }

    /// Clears the profile's override when it was given for another Seerr user or other permissions, or when Seerr sent
    /// none.
    func reconcile(profileID: String, user: SeerrUser) {
        var overrides = load()
        guard let override = overrides[profileID],
              user.permissions.map({ override != Override(seerrUserID: user.id, permissions: $0) }) ?? true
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
