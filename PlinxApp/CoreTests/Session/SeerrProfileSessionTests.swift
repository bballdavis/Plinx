import Foundation
@testable import Plinx
import Testing

private let seerrServerURL = URL(string: "http://seerr.local:5055")!

private func seerrSettings(mediaServerType: Int, localLogin: Bool = true) -> String {
    """
    {"movie4kEnabled":false,"series4kEnabled":false,"partialRequestsEnabled":true,"enableSpecialEpisodes":false,\
    "cacheImages":false,"mediaServerType":\(mediaServerType),"localLogin":\(localLogin),"newPlexLogin":true}
    """
}

private func seerrUser(id: Int = 7, permissions: Int = SeerrPermission.request.rawValue) -> String {
    #"{"id":\#(id),"permissions":\#(permissions),"displayName":"Mia","userType":1}"#
}

/// A Seerr server: each path answers what `responses` says, everything else 404.
private func seerrServer(_ responses: [String: HTTPStub.Response]) -> HTTPStub {
    HTTPStub { request in
        responses[request.url?.path ?? ""] ?? .status(404)
    }
}

private func plexSeerr(
    plex: HTTPStub.Response = .json("{}"),
    local: HTTPStub.Response = .json("{}"),
    user: String = seerrUser(),
    version: String = "3.4.0",
) -> [String: HTTPStub.Response] {
    [
        "/api/v1/settings/public": .json(seerrSettings(mediaServerType: 1)),
        "/api/v1/status": .json(#"{"version":"\#(version)"}"#),
        "/api/v1/auth/plex": plex,
        "/api/v1/auth/local": local,
        "/api/v1/auth/me": .json(user),
        "/api/v1/auth/logout": .json(#"{"status":"ok"}"#),
    ]
}

@MainActor
private final class FakeQuickConnectAuthorizer: SeerrQuickConnectAuthorizing {
    var approved: [(code: String, identity: SeerrJellyfinIdentity)] = []
    var failure: Error?

    func authorize(code: String, as identity: SeerrJellyfinIdentity) async throws {
        if let failure {
            throw failure
        }
        approved.append((code, identity))
    }
}

@MainActor
struct SeerrProfileSessionTests {
    private let overrides = SeerrPermissionOverrideStore(defaults: TestDefaults.make())

    private func makeSession(
        _ stub: HTTPStub,
        identity: SeerrProfileIdentity,
        quickConnect: (any SeerrQuickConnectAuthorizing)? = nil,
    ) -> SeerrProfileSession {
        let configuration = SeerrProfileSession.makeConfiguration()
        stub.install(in: configuration)
        return SeerrProfileSession(
            profileID: identity.profileID,
            baseURL: seerrServerURL,
            identity: identity,
            quickConnect: quickConnect ?? FakeQuickConnectAuthorizer(),
            permissionOverrides: overrides,
            configuration: configuration,
            contentGate: ContentSafetyGate(policy: .ratingOnly(maxMovie: .pg, maxTV: .tvY7)),
            certificationStore: SeerrCertificationStore(fileURL: nil),
        )
    }

    private func kid(plexHomeToken: String? = "kid-home-token", local: SeerrLocalCredential? = nil) -> SeerrProfileIdentity {
        SeerrProfileIdentity(profileID: "plex.kid", plexHomeToken: plexHomeToken, jellyfin: nil, localCredential: local)
    }

    private static func body(_ request: URLRequest) -> [String: Any] {
        request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
    }

    private static func posts(to path: String, in stub: HTTPStub) -> [URLRequest] {
        stub.requests.filter { $0.httpMethod == "POST" && $0.url?.path == path }
    }

    /// Plinx never uses Seerr's API key, never names a user to act for, and never acts as a parent.
    private static func expectNoImpersonation(in stub: HTTPStub) {
        for request in stub.requests {
            #expect(request.value(forHTTPHeaderField: "X-Api-Key") == nil)
            #expect(request.value(forHTTPHeaderField: "X-API-User") == nil)
            #expect(body(request)["userId"] == nil)
        }
    }

    // MARK: - Cookies

    @Test func `each session keeps its cookies to itself`() throws {
        let stub = HTTPStub()
        let mia = makeSession(stub, identity: kid())
        let leo = makeSession(stub, identity: SeerrProfileIdentity(profileID: "plex.leo", plexHomeToken: "leo-token"))
        let miaCookies = try #require(mia.sessionCookieStorage)
        let leoCookies = try #require(leo.sessionCookieStorage)
        #expect(miaCookies !== HTTPCookieStorage.shared)
        #expect(miaCookies !== leoCookies)

        let cookie = try #require(HTTPCookie(properties: [
            .domain: "seerr.local", .path: "/", .name: "connect.sid", .value: "mia-session",
        ]))
        miaCookies.setCookie(cookie)
        #expect(miaCookies.cookies(for: seerrServerURL)?.map(\.value) == ["mia-session"])
        #expect(leoCookies.cookies(for: seerrServerURL)?.isEmpty != false)
        #expect(HTTPCookieStorage.shared.cookies(for: seerrServerURL)?.contains { $0.value == "mia-session" } != true)
    }

    /// The dormant upstream Seerr screens and the Home trending loader build clients without a profile connection: they
    /// get a session with no cookie storage, never `URLSession.shared` and its shared cookie jar.
    @Test func `clients without a profile connection never use the shared cookie jar`() {
        let detached = SeerrNetworkClient.detachedSession
        #expect(detached !== URLSession.shared)
        #expect(detached.configuration.httpCookieStorage == nil)
        #expect(!detached.configuration.httpShouldSetCookies)
        #expect(detached.configuration.httpCookieAcceptPolicy == .never)
    }

    @Test func `redirects to another origin are refused`() {
        let same = SeerrSameOriginRedirects.hasSameOrigin
        #expect(same(URL(string: "http://seerr.local:5055/api/v1/a"), URL(string: "http://SEERR.local:5055/b")))
        #expect(same(URL(string: "https://seerr.example/a"), URL(string: "https://seerr.example:443/b")))
        #expect(!same(URL(string: "http://seerr.local:5055/a"), URL(string: "http://evil.example:5055/a")))
        #expect(!same(URL(string: "http://seerr.local:5055/a"), URL(string: "https://seerr.local:5055/a")))
        #expect(!same(URL(string: "http://seerr.local:5055/a"), URL(string: "http://seerr.local:8080/a")))
    }

    // MARK: - Signing in as the profile

    @Test func `a kid signs in with the Home token of their own Plex user`() async throws {
        let stub = seerrServer(plexSeerr())
        let session = makeSession(stub, identity: kid())
        _ = try await session.signIn()

        let signIn = try #require(Self.posts(to: "/api/v1/auth/plex", in: stub).first)
        #expect(Self.body(signIn)["authToken"] as? String == "kid-home-token")
        #expect(session.state == .signedIn(
            SeerrUser(id: 7, permissions: 32, displayName: "Mia", avatar: nil, userType: 1),
            .plexHome,
        ))
        #expect(session.services?.catalog is SafeSeerrCatalogService)
        Self.expectNoImpersonation(in: stub)
    }

    @Test func `requests are made as the signed-in user and name no user`() async throws {
        var responses = plexSeerr()
        responses["/api/v1/movie/42"] = .json("""
        {"id":42,"title":"Robots","adult":false,"releases":{"results":[\
        {"iso_3166_1":"US","release_dates":[{"certification":"PG","type":3}]}]}}
        """)
        responses["/api/v1/request"] = .json(#"{"id":5,"status":1}"#)
        let stub = seerrServer(responses)
        let session = makeSession(stub, identity: kid())
        let services = try await session.signIn()

        _ = try await services.catalog.ask(SeerrKidRequest(title: .movie(42)))
        let request = try #require(Self.posts(to: "/api/v1/request", in: stub).first)
        #expect(Set(Self.body(request).keys) == ["mediaId", "mediaType", "is4k"])
        #expect(Self.body(request)["is4k"] as? Bool == false)

        stub.respond { request in
            request.url?.path == "/api/v1/request"
                ? .json(#"{"pageInfo":{"page":1,"pages":1,"results":0},"results":[]}"#)
                : .status(404)
        }
        _ = try await services.catalog.myRequests(page: 1)
        let listing = try #require(stub.requests.last?.url)
        #expect(listing.query?.contains("requestedBy=7") == true, "Only the signed-in user's own requests")
        Self.expectNoImpersonation(in: stub)
    }

    @Test func `a Jellyfin kid signs in through Quick Connect approved by their own account`() async throws {
        let stub = seerrServer([
            "/api/v1/settings/public": .json(seerrSettings(mediaServerType: 2)),
            "/api/v1/status": .json(#"{"version":"3.5.0"}"#),
            "/api/v1/auth/jellyfin/quickconnect/initiate": .json(#"{"code":"123456","secret":"seerr-secret"}"#),
            "/api/v1/auth/jellyfin/quickconnect/authenticate": .json("{}"),
            "/api/v1/auth/me": .json(seerrUser(id: 9)),
        ])
        let connection = JellyfinConnection(
            baseURL: URL(string: "http://jellyfin.local:8096")!,
            serverID: "server",
            serverName: "Family",
            serverVersion: "10.10.0",
            userID: "leo",
            username: "Leo",
        )
        let jellyfin = SeerrJellyfinIdentity(connection: connection, token: "leo-jellyfin-token")
        let authorizer = FakeQuickConnectAuthorizer()
        let session = makeSession(
            stub,
            identity: SeerrProfileIdentity(profileID: "local.leo", plexHomeToken: "unused", jellyfin: jellyfin),
            quickConnect: authorizer,
        )
        _ = try await session.signIn()

        #expect(authorizer.approved.map(\.code) == ["123456"])
        #expect(authorizer.approved.first?.identity == jellyfin)
        let authenticate = try #require(Self.posts(to: "/api/v1/auth/jellyfin/quickconnect/authenticate", in: stub).first)
        #expect(Self.body(authenticate)["secret"] as? String == "seerr-secret")
        #expect(Self.posts(to: "/api/v1/auth/plex", in: stub).isEmpty, "Seerr on Jellyfin never gets a Plex token")
        #expect(stub.requests.allSatisfy { $0.url?.path != "/api/v1/auth/jellyfin" }, "No Jellyfin password")
        if case let .signedIn(user, method) = session.state {
            #expect(user.id == 9)
            #expect(method == .jellyfinQuickConnect)
        } else {
            Issue.record("Not signed in: \(session.state)")
        }
    }

    @Test func `a refused own identity falls back to the local user a parent linked`() async throws {
        let stub = seerrServer(plexSeerr(plex: .status(403)))
        let local = SeerrLocalCredential(email: "mia@family.example", password: "seerr-local")
        let session = makeSession(stub, identity: kid(local: local))
        _ = try await session.signIn()

        let signIn = try #require(Self.posts(to: "/api/v1/auth/local", in: stub).first)
        #expect(Self.body(signIn)["email"] as? String == "mia@family.example")
        if case let .signedIn(_, method) = session.state {
            #expect(method == .local)
        } else {
            Issue.record("Not signed in: \(session.state)")
        }
    }

    @Test func `a server that cannot be reached is not a refusal`() async throws {
        let stub = seerrServer(plexSeerr(plex: .status(503)))
        let local = SeerrLocalCredential(email: "mia@family.example", password: "seerr-local")
        let session = makeSession(stub, identity: kid(local: local))
        await #expect(throws: SeerrAPIError.self) { _ = try await session.signIn() }
        #expect(Self.posts(to: "/api/v1/auth/local", in: stub).isEmpty)
        #expect(session.services == nil)
    }

    @Test func `a profile without an identity of its own never signs in`() async throws {
        let stub = seerrServer(plexSeerr())
        let session = makeSession(stub, identity: kid(plexHomeToken: nil))
        await #expect(throws: SeerrSessionError.noIdentity) { _ = try await session.signIn() }
        #expect(Self.posts(to: "/api/v1/auth/plex", in: stub).isEmpty)
        #expect(session.state == .failed(.noIdentity))
    }

    @Test func `Seerr before 3.4.0 is not signed in to`() async throws {
        let stub = seerrServer(plexSeerr(version: "2.7.3"))
        let session = makeSession(stub, identity: kid())
        await #expect(throws: SeerrSessionError.unsupportedServer(version: "2.7.3")) { _ = try await session.signIn() }
        #expect(Self.posts(to: "/api/v1/auth/plex", in: stub).isEmpty)
    }

    // MARK: - Permissions

    @Test func `an administrator is blocked outright and logged out`() async throws {
        let admin = SeerrPermission.admin.rawValue
        let stub = seerrServer(plexSeerr(user: seerrUser(permissions: admin)))
        let session = makeSession(stub, identity: kid())
        overrides.allow(profileID: "plex.kid", user: SeerrUser(id: 7, permissions: admin, displayName: nil, avatar: nil))

        await #expect(throws: SeerrSessionError.blockedPermissions(SeerrPermissionReview(permissions: admin))) {
            _ = try await session.signIn()
        }
        #expect(session.services == nil)
        #expect(Self.posts(to: "/api/v1/auth/logout", in: stub).count == 1)
    }

    @Test func `a user sent without permissions is refused and logged out`() async throws {
        let stub = seerrServer(plexSeerr(user: #"{"id":7,"displayName":"Mia","userType":1}"#))
        let session = makeSession(stub, identity: kid())
        let user = SeerrUser(id: 7, permissions: nil, displayName: "Mia", avatar: nil)
        overrides.allow(profileID: "plex.kid", user: user)
        #expect(!overrides.allows(profileID: "plex.kid", user: user), "Unknown permissions are never allowed")

        await #expect(throws: SeerrSessionError.unreadablePermissions) { _ = try await session.signIn() }
        #expect(session.services == nil)
        #expect(session.permissionReview == nil)
        #expect(session.state == .failed(.unreadablePermissions))
        #expect(Self.posts(to: "/api/v1/auth/logout", in: stub).count == 1)
    }

    @Test func `Seerr's owner is refused even without the Admin bit`() async throws {
        let request = SeerrPermission.request.rawValue
        let stub = seerrServer(plexSeerr(user: seerrUser(id: SeerrPermissionReview.ownerUserID, permissions: request)))
        let session = makeSession(stub, identity: kid())
        let owner = SeerrUser(id: SeerrPermissionReview.ownerUserID, permissions: request, displayName: nil, avatar: nil)
        overrides.allow(profileID: "plex.kid", user: owner)

        await #expect(throws: SeerrSessionError.blockedPermissions(SeerrPermissionReview(permissions: request, isOwner: true))) {
            _ = try await session.signIn()
        }
        #expect(session.permissionReview?.isAdministrator == true)
        #expect(session.services == nil)
        #expect(Self.posts(to: "/api/v1/auth/logout", in: stub).count == 1)
    }

    @Test func `auto-approve blocks until a parent allows it for that user`() async throws {
        let permissions = SeerrPermission.request.rawValue | SeerrPermission.autoApprove.rawValue
        let stub = seerrServer(plexSeerr(user: seerrUser(permissions: permissions)))
        let session = makeSession(stub, identity: kid())
        await #expect(throws: SeerrSessionError.blockedPermissions(SeerrPermissionReview(permissions: permissions))) {
            _ = try await session.signIn()
        }
        #expect(session.permissionReview?.risky == [.autoApprove])

        let user = SeerrUser(id: 7, permissions: permissions, displayName: "Mia", avatar: nil)
        overrides.allow(profileID: "plex.kid", user: user)
        _ = try await session.signIn()
        #expect(session.services != nil)
    }

    @Test func `a changed Seerr user or permissions clears the parent's override`() async throws {
        let autoApprove = SeerrPermission.request.rawValue | SeerrPermission.autoApprove.rawValue
        overrides.allow(profileID: "plex.kid", user: SeerrUser(id: 7, permissions: autoApprove, displayName: nil, avatar: nil))

        let morePermissions = autoApprove | SeerrPermission.manageRequests.rawValue
        let stub = seerrServer(plexSeerr(user: seerrUser(permissions: morePermissions)))
        let session = makeSession(stub, identity: kid())
        await #expect(throws: SeerrSessionError.self) { _ = try await session.signIn() }
        #expect(!overrides.allows(
            profileID: "plex.kid",
            user: SeerrUser(id: 7, permissions: autoApprove, displayName: nil, avatar: nil),
        ), "The override was cleared, so the old permissions are not allowed either")
    }

    @Test func `request view and 4K only warn`() {
        let review = SeerrPermissionReview(
            permissions: SeerrPermission.request.rawValue | SeerrPermission.requestView.rawValue
                | SeerrPermission.request4K.rawValue,
        )
        #expect(review.risky.isEmpty)
        #expect(review.warned == [.requestView, .request4K])
        #expect(review.canRequest)
        #expect(!SeerrPermissionReview(permissions: SeerrPermission.vote.rawValue).canRequest)
    }

    // MARK: - Ending

    @Test func `ending the session logs out and stops its services`() async throws {
        let stub = seerrServer(plexSeerr())
        let session = makeSession(stub, identity: kid())
        let services = try await session.signIn()
        let cookies = try #require(session.sessionCookieStorage)
        cookies.setCookie(try #require(HTTPCookie(properties: [
            .domain: "seerr.local", .path: "/", .name: "connect.sid", .value: "mia-session",
        ])))

        await session.end().value
        #expect(Self.posts(to: "/api/v1/auth/logout", in: stub).count == 1)
        #expect(session.services == nil)
        #expect(session.isEnded)
        #expect(cookies.cookies(for: seerrServerURL)?.isEmpty != false, "The cookie is gone with the session")
        await #expect(throws: SeerrSessionError.ended) { _ = try await session.signIn() }
        let requestsBefore = stub.requests.count
        await #expect(throws: SeerrSessionError.ended, "Services held past the end send nothing more") {
            _ = try await services.catalog.instance()
        }
        #expect(stub.requests.count == requestsBefore)
    }

    @Test func `a closing connection sends only the logout`() async throws {
        let stub = seerrServer(plexSeerr())
        let configuration = SeerrProfileSession.makeConfiguration()
        stub.install(in: configuration)
        let connection = SeerrConnection(configuration: configuration)
        let auth = SeerrAuthRepository(baseURL: seerrServerURL, connection: connection)
        _ = try await auth.fetchStatus()

        connection.beginClosing()
        #expect(!connection.isOpen)
        await #expect(throws: SeerrSessionError.ended) { _ = try await auth.fetchCurrentUser() }
        try await auth.signOut()
        connection.close()
        await #expect(throws: SeerrSessionError.ended) { try await auth.signOut() }
        #expect(stub.requests.map { $0.url?.path } == ["/api/v1/status", "/api/v1/auth/logout"])
    }

    @Test func `switching profile ends the previous profile's session`() async throws {
        let stub = seerrServer(plexSeerr())
        let sessions = SeerrSessions(
            localCredentials: SeerrLocalCredentialStore(secureStore: InMemorySecureStore()),
            permissionOverrides: overrides,
            quickConnect: FakeQuickConnectAuthorizer(),
            makeConfiguration: {
                let configuration = SeerrProfileSession.makeConfiguration()
                stub.install(in: configuration)
                return configuration
            },
            contentGate: ContentSafetyGate(policy: .ratingOnly(maxMovie: .pg, maxTV: .tvY7)),
            certificationStore: SeerrCertificationStore(fileURL: nil),
        )
        let mia = sessions.session(profileID: "plex.mia", identity: kid(), baseURL: seerrServerURL)
        #expect(sessions.session(profileID: "plex.mia", identity: kid(), baseURL: seerrServerURL) === mia)
        _ = try await mia.signIn()

        let leoIdentity = SeerrProfileIdentity(profileID: "plex.leo", plexHomeToken: "leo-token")
        let leo = sessions.session(profileID: "plex.leo", identity: leoIdentity, baseURL: seerrServerURL)
        #expect(leo !== mia)
        #expect(mia.isEnded)
        await mia.end().value
        #expect(Self.posts(to: "/api/v1/auth/logout", in: stub).count == 1)
        #expect(mia.sessionCookieStorage !== leo.sessionCookieStorage)

        _ = try await leo.signIn()
        let plexSignIns = Self.posts(to: "/api/v1/auth/plex", in: stub).map { Self.body($0)["authToken"] as? String }
        #expect(plexSignIns == ["kid-home-token", "leo-token"])

        sessions.endCurrent()
        #expect(leo.isEnded)
        #expect(sessions.current == nil)
    }

    @Test func `a changed identity starts a new session`() {
        let sessions = SeerrSessions(
            localCredentials: SeerrLocalCredentialStore(secureStore: InMemorySecureStore()),
            permissionOverrides: overrides,
            quickConnect: FakeQuickConnectAuthorizer(),
        )
        let before = sessions.session(profileID: "plex.kid", identity: kid(), baseURL: seerrServerURL)
        let after = sessions.session(
            profileID: "plex.kid",
            identity: kid(local: SeerrLocalCredential(email: "a@b.example", password: "p")),
            baseURL: seerrServerURL,
        )
        #expect(before !== after)
        #expect(before.isEnded)
        sessions.endCurrent()
    }
}

// MARK: - Identity

@MainActor
struct SeerrIdentityTests {
    private static let ownerUUID = "owner-uuid"
    private static let accountID = MediaAccount.plexID(ownerUUID)
    private static let owner = PlexHomeUser(
        id: 1, uuid: ownerUUID, title: "Parent", username: nil, email: nil, friendlyName: nil, thumb: nil,
        protected: true, pin: nil, admin: true,
    )
    private static let mia = PlexHomeUser(
        id: 2, uuid: "mia-uuid", title: "Mia", username: nil, email: nil, friendlyName: nil, thumb: nil,
        protected: false, pin: nil, admin: false, restricted: true,
    )
    /// A Home user stored without plex.tv's admin flag, as an older cache or a migrated user is.
    private static let unknownAdmin = PlexHomeUser(
        id: 4, uuid: "unknown-admin-uuid", title: "Unknown", username: nil, email: nil, friendlyName: nil, thumb: nil,
        protected: false, pin: nil,
    )
    private static let coParent = PlexHomeUser(
        id: 3, uuid: "co-parent-uuid", title: "Co-parent", username: nil, email: nil, friendlyName: nil, thumb: nil,
        protected: true, pin: nil, admin: true,
    )

    @MainActor
    private struct Stores {
        let accounts: AccountStore
        let profiles: ProfileStore
        let credentials: SeerrLocalCredentialStore

        var resolver: SeerrIdentityResolver {
            SeerrIdentityResolver(accountStore: accounts, profileStore: profiles, localCredentials: credentials)
        }

        func profile(_ user: PlexHomeUser) -> PlinxProfile {
            .plexHome(PlexHomeProfile(accountID: SeerrIdentityTests.accountID, user: user))
        }
    }

    private func makeStores() throws -> Stores {
        let defaults = TestDefaults.make()
        let accounts = AccountStore(userDefaults: defaults, secureStore: InMemorySecureStore())
        try accounts.save(.plex(PlexAccount(id: Self.ownerUUID, displayName: "Family")), token: "account-token")
        accounts.setHomeToken("account-token", accountID: Self.accountID, userUUID: Self.ownerUUID)
        let profiles = ProfileStore(userDefaults: defaults)
        profiles.updatePlexHomeUsers([Self.owner, Self.mia, Self.coParent, Self.unknownAdmin], accountID: Self.accountID)
        return Stores(
            accounts: accounts,
            profiles: profiles,
            credentials: SeerrLocalCredentialStore(secureStore: InMemorySecureStore()),
        )
    }

    @Test func `the account owner gets no Seerr identity`() throws {
        let stores = try makeStores()
        let identity = stores.resolver.identity(for: stores.profile(Self.owner))
        #expect(identity.plexHomeToken == nil)
        #expect(!identity.hasOwnIdentity)
    }

    @Test func `a kid without a Home token of their own never gets the owner's token`() throws {
        let stores = try makeStores()
        #expect(stores.resolver.identity(for: stores.profile(Self.mia)).plexHomeToken == nil)

        // However it got there, the account's own token is not a kid's.
        stores.accounts.setHomeToken("account-token", accountID: Self.accountID, userUUID: Self.mia.uuid)
        #expect(stores.resolver.identity(for: stores.profile(Self.mia)).plexHomeToken == nil)

        stores.accounts.setHomeToken("mia-home-token", accountID: Self.accountID, userUUID: Self.mia.uuid)
        #expect(stores.resolver.identity(for: stores.profile(Self.mia)).plexHomeToken == "mia-home-token")
    }

    @Test func `a Home admin gets no Seerr identity`() throws {
        let stores = try makeStores()
        stores.accounts.setHomeToken("co-parent-token", accountID: Self.accountID, userUUID: Self.coParent.uuid)
        #expect(stores.resolver.identity(for: stores.profile(Self.coParent)).plexHomeToken == nil)
    }

    @Test func `a Home user whose admin flag is unknown gets no Seerr identity`() throws {
        let stores = try makeStores()
        stores.accounts.setHomeToken("unknown-token", accountID: Self.accountID, userUUID: Self.unknownAdmin.uuid)
        #expect(stores.resolver.identity(for: stores.profile(Self.unknownAdmin)).plexHomeToken == nil)
    }

    @Test func `a profile with no identity of its own signs in only as a linked local user`() throws {
        let stores = try makeStores()
        let identity = stores.resolver.identity(for: stores.profile(Self.mia))
        let plex = SeerrInstance(
            version: "3.4.0", mediaServerType: .plex, cacheImages: false, localLogin: true, newPlexLogin: true,
            partialRequestsEnabled: true, enableSpecialEpisodes: false,
        )
        #expect(identity.signIns(for: plex).isEmpty)

        let local = SeerrLocalCredential(email: "mia@family.example", password: "seerr-local")
        try stores.credentials.setCredential(local, forProfile: stores.profile(Self.mia).id)
        let linked = stores.resolver.identity(for: stores.profile(Self.mia))
        #expect(linked.signIns(for: plex) == [.local(local)])
        #expect(!linked.description.contains("seerr-local"), "Descriptions never print a password")
    }

    @Test func `a Jellyfin profile uses its one Jellyfin user`() throws {
        let stores = try makeStores()
        let connection = JellyfinConnection(
            baseURL: URL(string: "http://jellyfin.local:8096")!,
            serverID: "server",
            serverName: "Family",
            serverVersion: "10.10.0",
            userID: "leo",
            username: "Leo",
        )
        let account = MediaAccount.jellyfin(JellyfinAccount(connection: connection))
        try stores.accounts.save(account, token: "leo-jellyfin-token")
        let leo = stores.profiles.createLocalProfile(name: "Leo")
        stores.profiles.addLink(ProfileLink(profileID: leo.id, accountID: account.id, user: .jellyfin(userID: "leo")))

        let identity = stores.resolver.identity(for: .local(leo))
        #expect(identity.jellyfin == SeerrJellyfinIdentity(connection: connection, token: "leo-jellyfin-token"))
        #expect(identity.plexHomeToken == nil)
    }

    @Test func `removed profiles and Log Out forget the local users`() throws {
        let credentials = SeerrLocalCredentialStore(secureStore: InMemorySecureStore())
        let local = SeerrLocalCredential(email: "mia@family.example", password: "seerr-local")
        try credentials.setCredential(local, forProfile: "plex.mia")
        try credentials.setCredential(local, forProfile: "plex.leo")
        let overrides = SeerrPermissionOverrideStore(defaults: TestDefaults.make())
        let user = SeerrUser(id: 7, permissions: SeerrPermission.autoApprove.rawValue, displayName: nil, avatar: nil)
        overrides.allow(profileID: "plex.mia", user: user)
        let certificationFile = FileManager.default.temporaryDirectory
            .appendingPathComponent("SeerrCertifications-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: certificationFile) }
        let certifications = SeerrCertificationStore(fileURL: certificationFile)
        let server = SeerrCertificationStore.serverKey(for: seerrServerURL)
        certifications.record(SeerrCertification(ref: .movie(42), isAdult: false, usCertifications: ["G"]), server: server)
        certifications.save()
        let sessions = SeerrSessions(
            localCredentials: credentials,
            permissionOverrides: overrides,
            quickConnect: FakeQuickConnectAuthorizer(),
            certificationStore: certifications,
        )

        sessions.forget(profileIDs: ["plex.mia"])
        #expect(credentials.credential(forProfile: "plex.mia") == nil)
        #expect(credentials.credential(forProfile: "plex.leo") == local)
        #expect(!overrides.allows(profileID: "plex.mia", user: user))
        #expect(certifications.certification(of: .movie(42), server: server) != nil, "Removing a profile keeps the cache")

        sessions.forgetAll()
        #expect(credentials.credential(forProfile: "plex.leo") == nil)
        #expect(certifications.certification(of: .movie(42), server: server) == nil)
        #expect(
            SeerrCertificationStore(fileURL: certificationFile).certification(of: .movie(42), server: server) == nil,
            "Log Out deletes the titles a child looked at from the caches file too"
        )
    }

    @Test func `changing the Seerr server forgets the old server's certifications`() {
        let certifications = SeerrCertificationStore(fileURL: nil)
        let old = SeerrCertificationStore.serverKey(for: seerrServerURL)
        let other = SeerrCertificationStore.serverKey(for: URL(string: "http://other.local:5055")!)
        let certification = SeerrCertification(ref: .movie(42), isAdult: false, usCertifications: ["G"])
        certifications.record(certification, server: old)
        certifications.record(certification, server: other)
        let defaults = TestDefaults.make()
        let store = SeerrStore(userDefaults: defaults, certifications: certifications)
        store.setBaseURL(seerrServerURL.absoluteString)

        store.setBaseURL("HTTP://SEERR.local:5055/")
        #expect(certifications.certification(of: .movie(42), server: old) != nil, "The same server keeps its cache")

        store.setBaseURL("http://new.local:5055")
        #expect(certifications.certification(of: .movie(42), server: old) == nil)
        #expect(certifications.certification(of: .movie(42), server: other) != nil)
    }
}
