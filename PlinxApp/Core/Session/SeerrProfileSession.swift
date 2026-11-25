import Foundation
import Observation

// ─────────────────────────────────────────────────────────────────────────────
// SeerrProfileSession — one profile's Seerr sign-in
// ─────────────────────────────────────────────────────────────────────────────
//
// Each profile activation gets its own session, on its own `SeerrConnection`:
// a `URLSession` built from `URLSessionConfiguration.ephemeral`, whose cookie
// storage lives in memory and belongs to this session alone. Nothing
// Seerr-related touches `HTTPCookieStorage.shared`, so a cookie never crosses
// profiles.
//
// Signing in reads Seerr's public settings and version (3.4.0 or later is
// supported), then signs in as the profile itself (`SeerrProfileIdentity`),
// reads the user and its permissions (`SeerrPermissionReview`), and only then
// builds `SeerrServices`, whose catalog is the safe wrapper. A sign-in Seerr
// refuses falls back to the parent's local user for the profile; a network
// failure does not.
//
// Ending the session (profile switch, profile or account removal, Log Out)
// makes its services unusable at once (their requests fail with
// `SeerrSessionError.ended`), then logs out on Seerr (`POST /auth/logout`,
// best effort), invalidates the `URLSession` and empties its cookie storage.
//
// Only requests to the configured Seerr server carry the cookie: a redirect to
// another origin is refused.
//
// ─────────────────────────────────────────────────────────────────────────────

/// Why a profile has no Seerr session.
enum SeerrSessionError: Error, Equatable {
    /// The profile has no Seerr identity of its own for this server, and no local user a parent linked.
    case noIdentity
    /// Seerr before 3.4.0, or a version Plinx can't read.
    case unsupportedServer(version: String?)
    /// Seerr refused every way the profile can sign in.
    case refused
    /// The profile's Jellyfin user administers its server; Plinx does not sign it in to Seerr.
    case jellyfinAdministrator
    /// The Seerr user is an administrator or the owner (never allowed), or has permissions a parent hasn't allowed for
    /// it.
    case blockedPermissions(SeerrPermissionReview)
    /// Seerr sent the user without its permissions. Unknown permissions are refused rather than read as none.
    case unreadablePermissions
    /// The session ended: the profile was switched, removed, or signed out.
    case ended
    /// Seerr or the network failed.
    case unavailable
}

/// Approves a Seerr Quick Connect code on the profile's own Jellyfin server, as the profile's own Jellyfin user.
@MainActor
protocol SeerrQuickConnectAuthorizing {
    func authorize(code: String, as identity: SeerrJellyfinIdentity) async throws
}

/// Approves the code with the token Plinx holds for the profile's Jellyfin user. A Jellyfin administrator is refused:
/// signing it in would give a kid's profile a server administrator's Seerr user.
@MainActor
struct JellyfinQuickConnectAuthorizer: SeerrQuickConnectAuthorizing {
    func authorize(code: String, as identity: SeerrJellyfinIdentity) async throws {
        let context = JellyfinAPIContext()
        context.configure(connection: identity.connection, token: identity.token)
        let user = try await context.refreshCurrentUser()
        guard user.policy?.isAdministrator == false else { throw SeerrSessionError.jellyfinAdministrator }
        try await context.authorizeQuickConnect(code: code)
    }
}

@MainActor
@Observable
final class SeerrProfileSession {
    enum State: Equatable {
        case idle
        case signingIn
        case signedIn(SeerrUser, SeerrSignInMethod)
        case failed(SeerrSessionError)
        case ended
    }

    let profileID: String
    let baseURL: URL
    @ObservationIgnored let identity: SeerrProfileIdentity

    private(set) var state: State = .idle
    /// Seerr's version and settings, once read.
    private(set) var instance: SeerrInstance?
    /// The signed-in user's permissions, judged for a kid. Kept when they block the session, for parent settings.
    private(set) var permissionReview: SeerrPermissionReview?
    /// The Seerr user the profile signed in as, and how, once Seerr answered. Kept when its permissions block the
    /// session, so parent settings can name the user and allow it anyway.
    private(set) var resolvedUser: SeerrUser?
    private(set) var resolvedMethod: SeerrSignInMethod?
    /// Only while signed in; `nil` again once the session ends.
    @ObservationIgnored private(set) var services: SeerrServices?

    @ObservationIgnored private let connection: SeerrConnection
    @ObservationIgnored private let quickConnect: any SeerrQuickConnectAuthorizing
    @ObservationIgnored private let permissionOverrides: SeerrPermissionOverrideStore
    @ObservationIgnored private let contentGate: ContentSafetyGate?
    @ObservationIgnored private let certificationStore: SeerrCertificationStore?
    @ObservationIgnored private var signInTask: Task<SeerrServices, Error>?
    @ObservationIgnored private var ending: Task<Void, Never>?
    @ObservationIgnored private var hasSentSignIn = false

    /// - Parameters:
    ///   - configuration: An ephemeral configuration of the session's own (`makeConfiguration()`); tests add their
    ///     stub protocol to it.
    ///   - contentGate: The app's shared gate unless a test gives its own.
    init(
        profileID: String,
        baseURL: URL,
        identity: SeerrProfileIdentity,
        quickConnect: any SeerrQuickConnectAuthorizing,
        permissionOverrides: SeerrPermissionOverrideStore,
        configuration: URLSessionConfiguration = SeerrProfileSession.makeConfiguration(),
        contentGate: ContentSafetyGate? = nil,
        certificationStore: SeerrCertificationStore? = nil,
    ) {
        self.profileID = profileID
        self.baseURL = baseURL
        self.identity = identity
        self.quickConnect = quickConnect
        self.permissionOverrides = permissionOverrides
        self.contentGate = contentGate
        self.certificationStore = certificationStore
        connection = SeerrConnection(configuration: configuration)
    }

    /// A configuration whose cookies, credentials and caches live in memory and belong to one session.
    nonisolated static func makeConfiguration() -> URLSessionConfiguration {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieAcceptPolicy = .always
        configuration.httpShouldSetCookies = true
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        return configuration
    }

    /// The cookie storage of this session alone. Tests read it; nothing else should.
    var sessionCookieStorage: HTTPCookieStorage? {
        connection.cookieStorage
    }

    var isEnded: Bool {
        state == .ended
    }

    /// Whether the user this session signed in still passes the permission review. A user with risky permissions is
    /// admitted only through a parent's "Allow anyway"; once the parent withdraws it, the session must not be reused.
    var isStillAdmitted: Bool {
        guard services != nil, let review = permissionReview, !review.risky.isEmpty else { return true }
        guard !review.isAdministrator, let resolvedUser else { return false }
        return permissionOverrides.allows(profileID: profileID, user: resolvedUser)
    }

    // MARK: - Sign-in

    /// Signs in once and returns the profile's Seerr services. Callers waiting at the same time share one sign-in; a
    /// failed one can be tried again until the session ends.
    func signIn() async throws -> SeerrServices {
        if let services {
            return services
        }
        guard state != .ended else { throw SeerrSessionError.ended }
        if let signInTask {
            return try await signInTask.value
        }
        let task = Task { try await self.performSignIn() }
        signInTask = task
        do {
            let services = try await task.value
            signInTask = nil
            return services
        } catch {
            signInTask = nil
            guard state != .ended else { throw SeerrSessionError.ended }
            state = .failed(Self.sessionError(error))
            throw error
        }
    }

    private func performSignIn() async throws -> SeerrServices {
        state = .signingIn
        let auth = SeerrAuthRepository(baseURL: baseURL, connection: connection)
        let settings = try await SeerrSettingsRepository(baseURL: baseURL, connection: connection).getPublicSettings()
        let status = try await auth.fetchStatus()
        try checkNotEnded()
        let instance = SeerrCatalogRepository.instance(settings: settings, status: status)
        self.instance = instance
        guard instance.isSupportedVersion else { throw SeerrSessionError.unsupportedServer(version: instance.version) }

        let signIns = identity.signIns(for: instance)
        guard !signIns.isEmpty else { throw SeerrSessionError.noIdentity }
        var lastRefusal: Error = SeerrSessionError.refused
        for signIn in signIns {
            do {
                try await send(signIn, auth: auth)
            } catch let error where Self.isRefusal(error) {
                // Seerr (or Jellyfin) refused this identity: the next one, if any, is the parent's local user.
                lastRefusal = error
                continue
            }
            try checkNotEnded()
            let user = try await auth.fetchCurrentUser()
            try checkNotEnded()
            return try await admit(user, method: signIn.method, instance: instance, auth: auth)
        }
        throw lastRefusal is SeerrSessionError ? lastRefusal : SeerrSessionError.refused
    }

    private func send(_ signIn: SeerrSignIn, auth: SeerrAuthRepository) async throws {
        hasSentSignIn = true
        switch signIn {
        case let .plexHome(token):
            try await auth.signInWithPlex(authToken: token)
        case let .jellyfinQuickConnect(jellyfin):
            let initiation = try await auth.initiateJellyfinQuickConnect()
            try checkNotEnded()
            try await quickConnect.authorize(code: initiation.code, as: jellyfin)
            try checkNotEnded()
            try await auth.authenticateJellyfinQuickConnect(secret: initiation.secret)
        case let .local(credential):
            try await auth.signInWithLocal(email: credential.email, password: credential.password)
        }
    }

    /// Builds the services for a user whose permissions a kid may have; otherwise logs the user out again.
    private func admit(
        _ user: SeerrUser,
        method: SeerrSignInMethod,
        instance: SeerrInstance,
        auth: SeerrAuthRepository,
    ) async throws -> SeerrServices {
        resolvedUser = user
        resolvedMethod = method
        // A missing permission field is unknown, not "no permissions": refuse rather than admit an unreviewed user.
        guard let review = SeerrPermissionReview(user: user) else {
            permissionReview = nil
            try? await auth.signOut()
            throw SeerrSessionError.unreadablePermissions
        }
        permissionReview = review
        permissionOverrides.reconcile(profileID: profileID, user: user)
        let isAllowed = !review.isAdministrator
            && (review.risky.isEmpty || permissionOverrides.allows(profileID: profileID, user: user))
        guard isAllowed else {
            try? await auth.signOut()
            throw SeerrSessionError.blockedPermissions(review)
        }
        let gate = contentGate ?? .shared
        let catalog = SeerrCatalogRepository(
            baseURL: baseURL,
            connection: connection,
            currentUserID: user.id,
            instance: instance,
            movieCertificationHint: { gate.policy.maxMovieRating.rawValue },
        )
        let services = SeerrServices(
            catalog: catalog,
            baseURL: baseURL,
            contentGate: gate,
            certificationStore: certificationStore,
        )
        self.services = services
        state = .signedIn(user, method)
        return services
    }

    private func checkNotEnded() throws {
        if state == .ended {
            throw SeerrSessionError.ended
        }
    }

    // MARK: - Ending

    /// Ends the session: its services stop at once, then it logs out on Seerr (best effort), invalidates its
    /// `URLSession` and empties its cookie storage. Await the task to know the logout was sent.
    @discardableResult
    func end() -> Task<Void, Never> {
        if let ending {
            return ending
        }
        let sentSignIn = hasSentSignIn
        state = .ended
        services = nil
        // From here on nothing but the logout is sent, whoever still holds these services.
        connection.beginClosing()
        signInTask?.cancel()
        let task = Task { @MainActor [baseURL, connection] in
            if sentSignIn {
                try? await SeerrAuthRepository(baseURL: baseURL, connection: connection).signOut()
            }
            connection.close()
        }
        ending = task
        return task
    }

    // MARK: - Errors

    /// A sign-in Seerr or Jellyfin answered with a refusal, as opposed to a network or server failure.
    private static func isRefusal(_ error: Error) -> Bool {
        switch error {
        case let SeerrAPIError.requestFailed(statusCode):
            return (400 ..< 500).contains(statusCode)
        case let jellyfin as JellyfinAPIError:
            return jellyfin == .authenticationRequired || jellyfin == .permissionDenied
                || jellyfin == .invalidCredentials || jellyfin == .itemUnavailable
                || jellyfin == .httpStatus(400)
        case SeerrSessionError.jellyfinAdministrator:
            return true
        default:
            return false
        }
    }

    private static func sessionError(_ error: Error) -> SeerrSessionError {
        if let error = error as? SeerrSessionError {
            return error
        }
        if isRefusal(error) {
            return .refused
        }
        return .unavailable
    }
}

// MARK: - The active profile's session

/// Holds the active profile's Seerr session, and the per-profile Seerr data parents set: local users (Keychain) and
/// permission overrides. `SessionManager` ends the session whenever the active profile changes or its links do.
@MainActor
final class SeerrSessions {
    let localCredentials: SeerrLocalCredentialStore
    let permissionOverrides: SeerrPermissionOverrideStore
    private(set) var current: SeerrProfileSession?

    private let quickConnect: any SeerrQuickConnectAuthorizing
    private let makeConfiguration: () -> URLSessionConfiguration
    private let contentGate: ContentSafetyGate?
    private let certificationStore: SeerrCertificationStore?

    init(
        localCredentials: SeerrLocalCredentialStore? = nil,
        permissionOverrides: SeerrPermissionOverrideStore? = nil,
        quickConnect: (any SeerrQuickConnectAuthorizing)? = nil,
        makeConfiguration: @escaping () -> URLSessionConfiguration = SeerrProfileSession.makeConfiguration,
        contentGate: ContentSafetyGate? = nil,
        certificationStore: SeerrCertificationStore? = nil,
    ) {
        self.localCredentials = localCredentials ?? SeerrLocalCredentialStore()
        self.permissionOverrides = permissionOverrides ?? SeerrPermissionOverrideStore()
        self.quickConnect = quickConnect ?? JellyfinQuickConnectAuthorizer()
        self.makeConfiguration = makeConfiguration
        self.contentGate = contentGate
        self.certificationStore = certificationStore
    }

    /// The profile's session on the Seerr server: the current one while it belongs to the same profile, server and
    /// identity and its user is still admitted, otherwise a new one (the old one ends). A user admitted only through
    /// "Allow anyway" is not reused once a parent withdraws it: the new session runs the permission review again.
    /// Nothing is sent until `signIn()`.
    func session(profileID: String, identity: SeerrProfileIdentity, baseURL: URL) -> SeerrProfileSession {
        if let current, !current.isEnded, current.profileID == profileID, current.baseURL == baseURL,
           current.identity == identity, current.isStillAdmitted
        {
            return current
        }
        endCurrent()
        let session = makeSession(profileID: profileID, identity: identity, baseURL: baseURL)
        current = session
        return session
    }

    /// A session for parent settings to check one profile's link (`SeerrProfileLinkStatus`), with its own connection
    /// and cookies. It is never the current session, so checking every profile leaves the active one alone; the
    /// caller ends it once the check is read.
    func checkSession(profileID: String, identity: SeerrProfileIdentity, baseURL: URL) -> SeerrProfileSession {
        makeSession(profileID: profileID, identity: identity, baseURL: baseURL)
    }

    private func makeSession(profileID: String, identity: SeerrProfileIdentity, baseURL: URL) -> SeerrProfileSession {
        SeerrProfileSession(
            profileID: profileID,
            baseURL: baseURL,
            identity: identity,
            quickConnect: quickConnect,
            permissionOverrides: permissionOverrides,
            configuration: makeConfiguration(),
            contentGate: contentGate,
            certificationStore: certificationStore,
        )
    }

    /// Ends the current session, if any; see `SeerrProfileSession.end()`.
    @discardableResult
    func endCurrent() -> Task<Void, Never>? {
        guard let current else { return nil }
        self.current = nil
        return current.end()
    }

    /// Forgets removed profiles: their local users and overrides, and the session of one of them.
    func forget(profileIDs: [String]) {
        guard !profileIDs.isEmpty else { return }
        if let current, profileIDs.contains(current.profileID) {
            endCurrent()
        }
        localCredentials.remove(profileIDs: profileIDs)
        permissionOverrides.remove(profileIDs: profileIDs)
    }

    /// The family's Seerr server changed or was removed (`SeerrStore`): every profile is logged out, and the local
    /// users and "Allow anyway" overrides given for the old server's users are forgotten, so a local password is never
    /// sent to another server and an override never matches another server's user.
    func forgetServer() {
        endCurrent()
        localCredentials.removeAll()
        permissionOverrides.removeAll()
    }

    /// Log Out: ends the session, forgets every profile's local user and override, and deletes the cached
    /// certifications, whose TMDB IDs would otherwise show which titles a child browsed and searched.
    func forgetAll() {
        endCurrent()
        localCredentials.removeAll()
        permissionOverrides.removeAll()
        let certifications = certificationStore ?? .shared
        certifications.removeAll()
        certifications.save()
    }
}
