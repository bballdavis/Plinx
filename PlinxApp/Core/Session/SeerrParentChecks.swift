import Foundation

// ─────────────────────────────────────────────────────────────────────────────
// What parent settings check on the family's Seerr server
// ─────────────────────────────────────────────────────────────────────────────
//
// Settings › Requests › Seerr reads Seerr's public settings and version (no
// sign-in), then checks each profile's link by signing in as that profile in a
// session of its own (`SeerrSessions.checkSession`), which it ends at once.
// These types turn what Seerr answered into what a parent is told.
//
// ─────────────────────────────────────────────────────────────────────────────

/// The family's Seerr address, as a parent types it.
enum SeerrServerAddress {
    enum Error: Swift.Error, Equatable {
        case invalid
    }

    /// The server's root: `http` or `https`, a host, no user, query or fragment, and no trailing `/` or `/api/v1`.
    /// Plain `http` is accepted only for a host on the family's network (App Transport Security allows nothing else).
    static func normalized(_ text: String) throws -> URL {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.contains("?"), !trimmed.contains("#"),
              var components = URLComponents(string: trimmed),
              let scheme = components.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = components.host, !host.isEmpty,
              components.user == nil, components.password == nil
        else { throw Error.invalid }
        if scheme == "http", !LocalNetworkAddress.isLocalHost(host) {
            throw Error.invalid
        }
        var path = components.path
        while path.hasSuffix("/") {
            path.removeLast()
        }
        if path.lowercased().hasSuffix("/api/v1") {
            path.removeLast("/api/v1".count)
        }
        components.scheme = scheme
        components.path = path
        guard let url = components.url else { throw Error.invalid }
        return url
    }
}

/// Reads a Seerr server's version and public settings, without signing in or keeping a cookie.
protocol SeerrServerProbing: Sendable {
    func instance(at baseURL: URL) async throws -> SeerrInstance
}

/// `GET /settings/public` and `GET /status`, which need no sign-in, on a session with no cookie storage.
struct SeerrPublicProbe: SeerrServerProbing {
    /// Ephemeral, with no cookie storage and no redirect to another origin: a probe never reads or writes a Seerr
    /// sign-in, and never touches `HTTPCookieStorage.shared`.
    static let cookielessSession: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: configuration, delegate: SeerrSameOriginRedirects(), delegateQueue: nil)
    }()

    var session: URLSession = Self.cookielessSession

    func instance(at baseURL: URL) async throws -> SeerrInstance {
        let connection = SeerrConnection(session: session)
        let settings = try await SeerrSettingsRepository(baseURL: baseURL, connection: connection).getPublicSettings()
        let status = try await SeerrAuthRepository(baseURL: baseURL, connection: connection).fetchStatus()
        return SeerrCatalogRepository.instance(settings: settings, status: status)
    }
}

/// Something about the Seerr server a parent should know, read from its public settings.
enum SeerrServerNotice: Hashable {
    /// Seerr before 3.4.0: no profile signs in.
    case unsupportedVersion(String)
    /// A version that does not start with `major.minor`, such as a development build: treated as unsupported.
    case unreadableVersion
    /// Seerr uses Emby or no media server: only Seerr local users can sign in.
    case mediaServerUnsupported
    /// Seerr's image proxy answers only with image caching on; without it kids see plain title tiles.
    case imageCachingOff
    /// A Seerr local user only signs in while password sign-in is on.
    case localSignInOff
    /// A Plex user who never used Seerr can't sign in while new Plex sign-in is off.
    case newPlexSignInOff

    /// Every notice for `instance`, the version first.
    static func notices(for instance: SeerrInstance) -> [SeerrServerNotice] {
        var notices: [SeerrServerNotice] = []
        if !instance.isSupportedVersion {
            if let version = instance.version, SeerrVersion(parsing: version) != nil {
                notices.append(.unsupportedVersion(version))
            } else {
                notices.append(.unreadableVersion)
            }
        }
        switch instance.mediaServerType {
        case .plex:
            break
        case .jellyfin:
            break
        case .emby, .notConfigured, .unknown:
            notices.append(.mediaServerUnsupported)
        }
        if !instance.cacheImages {
            notices.append(.imageCachingOff)
        }
        if !instance.localLogin {
            notices.append(.localSignInOff)
        }
        if instance.mediaServerType == .plex, !instance.newPlexLogin {
            notices.append(.newPlexSignInOff)
        }
        return notices
    }

    /// The notice keeps every profile from signing in.
    var blocksEveryProfile: Bool {
        switch self {
        case .unsupportedVersion, .unreadableVersion:
            true
        case .mediaServerUnsupported, .imageCachingOff, .localSignInOff, .newPlexSignInOff:
            false
        }
    }
}

/// The Seerr user a profile signed in as, and what it may do.
struct SeerrLinkedUser: Equatable {
    let user: SeerrUser
    let method: SeerrSignInMethod
    let review: SeerrPermissionReview

    /// Seerr's display name, or the user's number when Seerr sends none.
    var name: String {
        if let displayName = user.displayName?.trimmingCharacters(in: .whitespacesAndNewlines), !displayName.isEmpty {
            return displayName
        }
        return "#\(user.id)"
    }

    /// Risky permissions a parent allowed for this user ("Allow anyway").
    var isAllowedAnyway: Bool {
        !review.isAdministrator && !review.risky.isEmpty
    }
}

/// How a profile stands with the family's Seerr server, for parent settings.
enum SeerrProfileLinkStatus: Equatable {
    case checking
    /// No Seerr address is saved.
    case serverNotSet
    /// Seerr's public settings could not be read.
    case serverUnreachable
    /// Seerr before 3.4.0, or a version Plinx can't read.
    case serverUnsupported
    /// No identity of its own for Seerr's media server, and no local user.
    case noIdentity
    /// Only a Seerr local user, and Seerr's password sign-in is off.
    case localSignInOff
    /// Seerr refused every way the profile can sign in.
    case refused
    /// The profile's Jellyfin user administers its server; Plinx does not sign it in.
    case jellyfinAdministrator
    /// Seerr sent the user without its permissions.
    case unreadablePermissions
    /// Seerr or the network failed during the check.
    case unavailable
    /// Signed in, and the permission review passed (or a parent allowed it).
    case linked(SeerrLinkedUser)
    /// Seerr signed the profile in as a user whose permissions keep it out: an administrator (never allowed) or risky
    /// permissions no parent has allowed.
    case blocked(SeerrLinkedUser)

    /// Kids on this profile can use Seerr (when the feature is on).
    var isWorkingLink: Bool {
        if case .linked = self {
            return true
        }
        return false
    }

    /// The status without signing in, when nothing could sign in: an unsupported server, or no sign-in the server
    /// accepts. `nil` when the profile has a sign-in worth trying.
    static func withoutSigningIn(identity: SeerrProfileIdentity, instance: SeerrInstance) -> SeerrProfileLinkStatus? {
        guard instance.isSupportedVersion else { return .serverUnsupported }
        guard identity.signIns(for: instance).isEmpty else { return nil }
        if identity.localCredential != nil, !instance.localLogin {
            return .localSignInOff
        }
        return .noIdentity
    }

    /// The status a check session reached once its sign-in finished.
    @MainActor
    init(after session: SeerrProfileSession) {
        switch session.state {
        case let .signedIn(user, method):
            if let review = session.permissionReview {
                self = .linked(SeerrLinkedUser(user: user, method: method, review: review))
            } else {
                self = .unreadablePermissions
            }
        case let .failed(error):
            switch error {
            case let .blockedPermissions(review):
                if let user = session.resolvedUser, let method = session.resolvedMethod {
                    self = .blocked(SeerrLinkedUser(user: user, method: method, review: review))
                } else {
                    self = .unavailable
                }
            case .noIdentity:
                self = .noIdentity
            case .unsupportedServer:
                self = .serverUnsupported
            case .refused:
                self = .refused
            case .jellyfinAdministrator:
                self = .jellyfinAdministrator
            case .unreadablePermissions:
                self = .unreadablePermissions
            case .ended, .unavailable:
                self = .unavailable
            }
        case .idle, .signingIn, .ended:
            self = .unavailable
        }
    }
}

/// Whether a profile sees Seerr: the feature flag is on (`PlinxFeatureFlags.seerrKidRequests`) and the profile has a
/// working link, which needs its own identity or a parent's local user, Seerr 3.4.0 or later, and a permission review
/// that passed. A session reaches `.signedIn` only then.
enum SeerrKidAccess {
    static func isAvailable(
        featureEnabled: Bool = PlinxFeatureFlags.seerrKidRequests,
        session: SeerrProfileSession.State
    ) -> Bool {
        guard featureEnabled, case .signedIn = session else { return false }
        return true
    }
}
