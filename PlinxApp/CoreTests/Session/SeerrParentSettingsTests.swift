import Foundation
@testable import Plinx
import Testing

// Settings › Requests › Seerr (docs/product/seerr-discover.md, step 4): the feature flag that keeps Seerr away from
// kids, what a server change forgets, what Seerr's public settings tell a parent, and each profile's link.

private let familySeerr = URL(string: "http://seerr.local:5055")!

private func publicSettings(
    mediaServerType: Int = 1,
    cacheImages: Bool = false,
    localLogin: Bool = false,
    newPlexLogin: Bool = true,
) -> String {
    """
    {"movie4kEnabled":false,"series4kEnabled":false,"partialRequestsEnabled":true,"enableSpecialEpisodes":false,\
    "cacheImages":\(cacheImages),"mediaServerType":\(mediaServerType),"localLogin":\(localLogin),\
    "newPlexLogin":\(newPlexLogin)}
    """
}

private func instance(
    version: String? = "3.5.2",
    mediaServerType: SeerrMediaServerType = .plex,
    cacheImages: Bool = false,
    localLogin: Bool = false,
    newPlexLogin: Bool = true,
) -> SeerrInstance {
    SeerrInstance(
        version: version,
        mediaServerType: mediaServerType,
        cacheImages: cacheImages,
        localLogin: localLogin,
        newPlexLogin: newPlexLogin,
        partialRequestsEnabled: true,
        enableSpecialEpisodes: false,
    )
}

@MainActor
private final class NoQuickConnect: SeerrQuickConnectAuthorizing {
    func authorize(code _: String, as _: SeerrJellyfinIdentity) async throws {
        throw SeerrSessionError.refused
    }
}

/// A Plex-backed Seerr that answers `auth/me` with the user of the last Plex token it was given.
private final class FamilySeerr: @unchecked Sendable {
    private let lock = NSLock()
    private var lastToken: String?
    /// Plex token → `auth/me` user JSON.
    let users: [String: String]
    let settings: String

    init(users: [String: String], settings: String = publicSettings()) {
        self.users = users
        self.settings = settings
    }

    func response(for request: URLRequest) -> HTTPStub.Response {
        let path = request.url?.path ?? ""
        switch path {
        case "/api/v1/settings/public":
            return .json(settings)
        case "/api/v1/status":
            return .json(#"{"version":"3.5.2"}"#)
        case "/api/v1/auth/plex":
            let body = request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
            let token = body?["authToken"] as? String
            lock.withLock { lastToken = token }
            return token.flatMap { users[$0] } == nil ? .status(403) : .json("{}")
        case "/api/v1/auth/me":
            let token = lock.withLock { lastToken }
            return token.flatMap { users[$0] }.map { .json($0) } ?? .status(403)
        case "/api/v1/auth/logout":
            return .json(#"{"status":"ok"}"#)
        case "/api/v1/user/7/quota":
            return .json("""
            {"movie":{"days":7,"limit":3,"used":1,"remaining":2,"restricted":false},\
            "tv":{"days":null,"limit":null,"used":0,"remaining":null,"restricted":false}}
            """)
        default:
            return .status(404)
        }
    }
}

@MainActor
private final class FakeDirectory: SeerrProfileDirectory {
    let seerrProfiles: [PlinxProfile]
    let identities: [String: SeerrProfileIdentity]
    let seerr: SeerrSessions

    init(profiles: [PlinxProfile], identities: [String: SeerrProfileIdentity], seerr: SeerrSessions) {
        seerrProfiles = profiles
        self.identities = identities
        self.seerr = seerr
    }

    func seerrIdentity(for profile: PlinxProfile) -> SeerrProfileIdentity {
        var identity = identities[profile.id] ?? SeerrProfileIdentity(profileID: profile.id)
        identity.localCredential = seerr.localCredentials.credential(forProfile: profile.id)
        return identity
    }
}

private func user(id: Int, name: String, permissions: Int) -> String {
    #"{"id":\#(id),"permissions":\#(permissions),"displayName":"\#(name)","userType":1}"#
}

@MainActor
struct SeerrParentSettingsTests {
    private let credentials = SeerrLocalCredentialStore(secureStore: InMemorySecureStore())
    private let overrides = SeerrPermissionOverrideStore(defaults: TestDefaults.make())

    private func makeSessions(_ stub: HTTPStub, certifications: SeerrCertificationStore? = nil) -> SeerrSessions {
        SeerrSessions(
            localCredentials: credentials,
            permissionOverrides: overrides,
            quickConnect: NoQuickConnect(),
            makeConfiguration: {
                let configuration = SeerrProfileSession.makeConfiguration()
                stub.install(in: configuration)
                return configuration
            },
            contentGate: ContentSafetyGate(policy: .ratingOnly(maxMovie: .pg, maxTV: .tvY7)),
            certificationStore: certifications ?? SeerrCertificationStore(fileURL: nil),
        )
    }

    private static func posts(to path: String, in stub: HTTPStub) -> [URLRequest] {
        stub.requests.filter { $0.httpMethod == "POST" && $0.url?.path == path }
    }

    // MARK: - Feature flag

    @Test func `Release builds never show Seerr to kids`() {
        #expect(!PlinxFeatureFlags.seerrKidRequestsInRelease, "Turn Release on only after the owner's live test")
        #expect(!PlinxFeatureFlags.seerrKidRequests(
            in: .release,
            previewEnabled: true,
            arguments: ["--ui-testing"],
            environment: [PlinxFeatureFlags.seerrEnvironmentKey: "1"],
        ), "Neither the preview switch nor the test environment reaches a Release build")
        #expect(!PlinxFeatureFlags.showsSeerrPreviewSwitch(in: .release))
        #expect(!PlinxFeatureFlags.seerrParentSettings(in: .release))
    }

    @Test func `Debug builds keep Seerr off until a parent turns the preview on`() {
        #expect(!PlinxFeatureFlags.seerrKidRequests(in: .debug, previewEnabled: false))
        #expect(!TestDefaults.make().bool(forKey: PlinxFeatureFlags.seerrPreviewKey), "The switch starts off")
        #expect(PlinxFeatureFlags.seerrKidRequests(in: .debug, previewEnabled: true))
        #expect(PlinxFeatureFlags.showsSeerrPreviewSwitch(in: .debug))
        #expect(PlinxFeatureFlags.seerrParentSettings(in: .debug))
    }

    @Test func `a UI-test launch keeps the preview switch in a scratch store it empties`() {
        let scratch = PlinxFeatureFlags.seerrPreviewStore(arguments: ["--ui-testing"])
        scratch.set(true, forKey: PlinxFeatureFlags.seerrPreviewKey)
        let nextLaunch = PlinxFeatureFlags.seerrPreviewStore(arguments: ["--ui-testing"])
        #expect(nextLaunch !== UserDefaults.standard, "A walk never writes the simulator's own setting")
        #expect(!nextLaunch.bool(forKey: PlinxFeatureFlags.seerrPreviewKey), "Each UI-test launch starts with it off")
        #expect(PlinxFeatureFlags.seerrPreviewStore(arguments: []) === UserDefaults.standard)
    }

    @Test func `the test environment turns the preview on only for UI tests`() {
        let environment = [PlinxFeatureFlags.seerrEnvironmentKey: "1"]
        #expect(PlinxFeatureFlags.seerrKidRequests(
            in: .debug, previewEnabled: false, arguments: ["--ui-testing"], environment: environment,
        ))
        #expect(!PlinxFeatureFlags.seerrKidRequests(
            in: .debug, previewEnabled: false, arguments: [], environment: environment,
        ))
        #expect(!PlinxFeatureFlags.seerrKidRequests(
            in: .debug, previewEnabled: false, arguments: ["--ui-testing"],
            environment: [PlinxFeatureFlags.seerrEnvironmentKey: "0"],
        ))
    }

    @Test func `Seerr pages and kid access follow the flag`() {
        let user = SeerrUser(id: 7, permissions: SeerrPermission.request.rawValue, displayName: "Mia", avatar: nil)
        #expect(DiscoverRoute.allowsSeerr == PlinxFeatureFlags.seerrKidRequests)
        #expect(!SeerrKidAccess.isAvailable(featureEnabled: false, session: .signedIn(user, .plexHome)))
        #expect(!SeerrKidAccess.isAvailable(featureEnabled: true, session: .failed(.noIdentity)))
        #expect(!SeerrKidAccess.isAvailable(featureEnabled: true, session: .idle))
        #expect(SeerrKidAccess.isAvailable(featureEnabled: true, session: .signedIn(user, .plexHome)))
    }

    /// There is no app-wide Seerr switch: with the flag on, each profile is judged on its own link. A linked kid sees
    /// Seerr while a sibling without a working link, an unsupported server, a blocked or refused user, or an ended
    /// session does not.
    @Test func `kid access is decided per profile by its own link`() {
        let linked = SeerrUser(id: 7, permissions: SeerrPermission.request.rawValue, displayName: "Mia", avatar: nil)
        let local = SeerrUser(id: 8, permissions: SeerrPermission.request.rawValue, displayName: "Leo", avatar: nil)
        #expect(SeerrKidAccess.isAvailable(featureEnabled: true, session: .signedIn(linked, .plexHome)))
        #expect(SeerrKidAccess.isAvailable(featureEnabled: true, session: .signedIn(local, .local)))
        let unlinked: [SeerrProfileSession.State] = [
            .failed(.noIdentity),
            .failed(.refused),
            .failed(.unsupportedServer(version: "3.3.1")),
            .failed(.blockedPermissions(SeerrPermissionReview(permissions: SeerrPermission.admin.rawValue))),
            .failed(.unreadablePermissions),
            .failed(.jellyfinAdministrator),
            .failed(.unavailable),
            .signingIn,
            .ended,
        ]
        for state in unlinked {
            #expect(!SeerrKidAccess.isAvailable(featureEnabled: true, session: state), "\(state)")
        }
    }

    // MARK: - Server address

    @Test func `a parent's address is normalized to the server's root`() throws {
        #expect(try SeerrServerAddress.normalized(" http://192.168.1.20:5055/ ").absoluteString
            == "http://192.168.1.20:5055")
        #expect(try SeerrServerAddress.normalized("HTTPS://requests.example.com/api/v1/").absoluteString
            == "https://requests.example.com")
        #expect(try SeerrServerAddress.normalized("http://seerr.local:5055").absoluteString == "http://seerr.local:5055")
        for invalid in [
            "", "seerr.local:5055", "ftp://seerr.local", "http://requests.example.com",
            "https://parent:secret@requests.example.com", "https://requests.example.com/?key=1",
            "https://requests.example.com/#fragment",
        ] {
            #expect(throws: SeerrServerAddress.Error.invalid, "\(invalid)") {
                _ = try SeerrServerAddress.normalized(invalid)
            }
        }
    }

    // MARK: - Server change

    @Test func `changing the Seerr server signs every profile out and forgets its local users`() async throws {
        let family = FamilySeerr(users: ["mia-token": user(id: 7, name: "Mia", permissions: 32)])
        let stub = HTTPStub { family.response(for: $0) }
        let certifications = SeerrCertificationStore(fileURL: nil)
        let sessions = makeSessions(stub, certifications: certifications)
        let oldServer = SeerrCertificationStore.serverKey(for: familySeerr)
        certifications.record(SeerrCertification(ref: .movie(42), isAdult: false, usCertifications: ["G"]), server: oldServer)
        let store = SeerrStore(userDefaults: TestDefaults.make(), certifications: certifications, sessions: sessions)
        store.setBaseURL(familySeerr.absoluteString)

        let local = SeerrLocalCredential(email: "zoe@family.example", password: "seerr-local")
        try credentials.setCredential(local, forProfile: "local.zoe")
        let leo = SeerrUser(id: 8, permissions: SeerrPermission.autoApprove.rawValue, displayName: "Leo", avatar: nil)
        overrides.allow(profileID: "local.leo", user: leo)
        let mia = sessions.session(
            profileID: "local.mia",
            identity: SeerrProfileIdentity(profileID: "local.mia", plexHomeToken: "mia-token"),
            baseURL: familySeerr,
        )
        _ = try await mia.signIn()

        store.setBaseURL("HTTP://SEERR.local:5055/")
        #expect(!mia.isEnded, "The same server written differently is not a change")
        #expect(credentials.credential(forProfile: "local.zoe") == local)

        store.setBaseURL("http://other-seerr.local:5055")
        #expect(mia.isEnded)
        #expect(sessions.current == nil)
        await mia.end().value
        #expect(Self.posts(to: "/api/v1/auth/logout", in: stub).count == 1, "The old session logged out on Seerr")
        #expect(credentials.credential(forProfile: "local.zoe") == nil, "A local password never goes to another server")
        #expect(!overrides.allows(profileID: "local.leo", user: leo), "An allowance never matches another server's user")
        #expect(certifications.certification(of: .movie(42), server: oldServer) == nil)
        #expect(store.baseURL?.absoluteString == "http://other-seerr.local:5055")
    }

    @Test func `removing the Seerr server forgets it and its address`() async throws {
        let stub = HTTPStub()
        let sessions = makeSessions(stub)
        let defaults = TestDefaults.make()
        let store = SeerrStore(userDefaults: defaults, certifications: SeerrCertificationStore(fileURL: nil), sessions: sessions)
        store.setBaseURL(familySeerr.absoluteString)
        try credentials.setCredential(
            SeerrLocalCredential(email: "zoe@family.example", password: "seerr-local"),
            forProfile: "local.zoe",
        )
        let session = sessions.session(
            profileID: "local.zoe", identity: SeerrProfileIdentity(profileID: "local.zoe"), baseURL: familySeerr,
        )

        store.removeServer()

        #expect(store.baseURL == nil)
        #expect(defaults.string(forKey: SeerrStore.baseURLKey) == nil)
        #expect(session.isEnded)
        #expect(credentials.credential(forProfile: "local.zoe") == nil)
    }

    // MARK: - Server notices

    @Test func `a Plex Seerr without image caching or password sign-in explains both`() {
        // The owner's server: Seerr 3.5.2 on Plex, local sign-in off, image caching off.
        #expect(SeerrServerNotice.notices(for: instance()) == [.imageCachingOff, .localSignInOff])
        #expect(SeerrServerNotice.notices(for: instance(cacheImages: true, localLogin: true)).isEmpty)
    }

    @Test func `public settings map to the notices a parent needs`() {
        #expect(SeerrServerNotice.notices(for: instance(version: "3.3.1", cacheImages: true, localLogin: true))
            == [.unsupportedVersion("3.3.1")])
        #expect(SeerrServerNotice.notices(for: instance(version: "develop", cacheImages: true, localLogin: true))
            == [.unreadableVersion])
        #expect(SeerrServerNotice.notices(for: instance(version: nil, cacheImages: true, localLogin: true))
            == [.unreadableVersion])
        #expect(SeerrServerNotice.notices(for: instance(cacheImages: true, localLogin: true, newPlexLogin: false))
            == [.newPlexSignInOff])
        #expect(SeerrServerNotice.notices(for: instance(
            mediaServerType: .jellyfin, cacheImages: true, localLogin: true, newPlexLogin: false,
        )).isEmpty, "New Plex sign-in matters only on Plex")
        #expect(SeerrServerNotice.notices(for: instance(mediaServerType: .emby, cacheImages: true, localLogin: true))
            == [.mediaServerUnsupported])
        #expect(SeerrServerNotice.unsupportedVersion("3.3.1").blocksEveryProfile)
        #expect(!SeerrServerNotice.imageCachingOff.blocksEveryProfile)
    }

    @Test func `every notice reads as plain parent copy`() {
        let notices: [SeerrServerNotice] = [
            .unsupportedVersion("3.3.1"), .unreadableVersion, .mediaServerUnsupported, .imageCachingOff,
            .localSignInOff, .newPlexSignInOff,
        ]
        for notice in notices {
            #expect(!SeerrParentCopy.notice(notice).hasPrefix("seerr."), "\(notice) has copy")
        }
        #expect(SeerrParentCopy.notice(.imageCachingOff).contains("plain title tiles"))
        #expect(SeerrParentCopy.notice(.localSignInOff).contains("password"))
        #expect(SeerrParentCopy.notice(.unsupportedVersion("3.3.1")).contains("3.3.1"))
    }

    // MARK: - Profile links

    @Test func `parent settings show the Seerr user each profile resolves to`() async throws {
        let family = FamilySeerr(users: [
            "mia-token": user(id: 7, name: "Mia", permissions: SeerrPermission.request.rawValue),
            "leo-token": user(
                id: 8, name: "Leo",
                permissions: SeerrPermission.request.rawValue | SeerrPermission.autoApprove.rawValue,
            ),
            "owner-token": user(id: 1, name: "Parent", permissions: SeerrPermission.request.rawValue),
        ])
        let stub = HTTPStub { family.response(for: $0) }
        let sessions = makeSessions(stub)
        try credentials.setCredential(
            SeerrLocalCredential(email: "zoe@family.example", password: "seerr-local"),
            forProfile: "local.zoe",
        )
        let names = ["mia": "Mia", "leo": "Leo", "sam": "Sam", "zoe": "Zoe", "owner": "Parent"]
        let profiles = ["mia", "leo", "sam", "zoe", "owner"].map {
            PlinxProfile.local(LocalProfile(id: "local.\($0)", name: names[$0]!))
        }
        let directory = FakeDirectory(
            profiles: profiles,
            identities: [
                "local.mia": SeerrProfileIdentity(profileID: "local.mia", plexHomeToken: "mia-token"),
                "local.leo": SeerrProfileIdentity(profileID: "local.leo", plexHomeToken: "leo-token"),
                "local.owner": SeerrProfileIdentity(profileID: "local.owner", plexHomeToken: "owner-token"),
            ],
            seerr: sessions,
        )
        let store = SeerrStore(userDefaults: TestDefaults.make(), certifications: SeerrCertificationStore(fileURL: nil))
        store.setBaseURL(familySeerr.absoluteString)
        let model = SeerrSettingsModel(store: store, directory: directory, probe: SeerrPublicProbe(session: stub.session))

        #expect(model.needsRefresh)
        await model.refresh()

        #expect(model.instance?.version == "3.5.2")
        #expect(model.notices == [.imageCachingOff, .localSignInOff])
        #expect(!model.needsRefresh)
        func status(_ id: String) -> SeerrProfileLinkStatus? {
            model.profiles.first { $0.id == "local.\(id)" }?.status
        }

        guard case let .linked(mia)? = status("mia") else {
            Issue.record("Mia: \(String(describing: status("mia")))")
            return
        }
        #expect(mia.name == "Mia")
        #expect(mia.method == .plexHome)
        #expect(mia.review.risky.isEmpty && mia.review.canRequest)
        #expect(model.profiles.first { $0.id == "local.mia" }?.quota?.movie.limit == 3)
        #expect(SeerrParentCopy.summary(.linked(mia)).contains("Mia"))

        guard case let .blocked(leo)? = status("leo") else {
            Issue.record("Leo: \(String(describing: status("leo")))")
            return
        }
        #expect(leo.review.risky == [.autoApprove])
        #expect(status("sam") == .noIdentity)
        #expect(status("zoe") == .localSignInOff, "A local user can't sign in while password sign-in is off")
        guard case let .blocked(owner)? = status("owner") else {
            Issue.record("Owner: \(String(describing: status("owner")))")
            return
        }
        #expect(owner.review.isAdministrator, "Seerr's owner is blocked outright")
        #expect(model.profiles.first { $0.id == "local.zoe" }?.localUserEmail == "zoe@family.example")

        let plexSignIns = Self.posts(to: "/api/v1/auth/plex", in: stub)
        #expect(plexSignIns.count == 3, "Only profiles with a sign-in Seerr accepts are signed in")
        #expect(Self.posts(to: "/api/v1/auth/local", in: stub).isEmpty)
        // A blocked user is logged out at once, and again when its check session ends.
        #expect(
            Self.posts(to: "/api/v1/auth/logout", in: stub).count >= plexSignIns.count,
            "Every check signs out again"
        )
        #expect(stub.requests.last?.url?.path == "/api/v1/auth/logout")
        #expect(sessions.current == nil, "Checks never become the active profile's session")

        await model.allowAnyway(profileID: "local.leo")
        guard case let .linked(allowed)? = status("leo") else {
            Issue.record("Leo after Allow anyway: \(String(describing: status("leo")))")
            return
        }
        #expect(allowed.isAllowedAnyway)

        await model.allowAnyway(profileID: "local.owner")
        if case .blocked? = status("owner") {} else {
            Issue.record("An administrator is never allowed: \(String(describing: status("owner")))")
        }

        await model.stopAllowing(profileID: "local.leo")
        if case .blocked? = status("leo") {} else {
            Issue.record("Stop allowing blocks Leo again: \(String(describing: status("leo")))")
        }
    }

    /// "Stop allowing" takes Seerr away from the active kid at once: the kid's session, admitted only through "Allow
    /// anyway", ends, and the next sign-in runs the permission review again and is blocked.
    @Test func `stop allowing ends the active kid's Seerr session`() async throws {
        let leoUser = user(
            id: 8, name: "Leo",
            permissions: SeerrPermission.request.rawValue | SeerrPermission.autoApprove.rawValue,
        )
        let family = FamilySeerr(users: ["leo-token": leoUser])
        let stub = HTTPStub { family.response(for: $0) }
        let sessions = makeSessions(stub)
        let leoIdentity = SeerrProfileIdentity(profileID: "local.leo", plexHomeToken: "leo-token")
        let directory = FakeDirectory(
            profiles: [.local(LocalProfile(id: "local.leo", name: "Leo"))],
            identities: ["local.leo": leoIdentity],
            seerr: sessions,
        )
        let store = SeerrStore(userDefaults: TestDefaults.make(), certifications: SeerrCertificationStore(fileURL: nil))
        store.setBaseURL(familySeerr.absoluteString)
        let model = SeerrSettingsModel(store: store, directory: directory, probe: SeerrPublicProbe(session: stub.session))
        await model.refresh()
        await model.allowAnyway(profileID: "local.leo")

        // Leo is the active profile, signed in through the parent's "Allow anyway".
        let active = sessions.session(profileID: "local.leo", identity: leoIdentity, baseURL: familySeerr)
        _ = try await active.signIn()
        #expect(SeerrKidAccess.isAvailable(featureEnabled: true, session: active.state))
        #expect(sessions.session(profileID: "local.leo", identity: leoIdentity, baseURL: familySeerr) === active)

        await model.stopAllowing(profileID: "local.leo")

        #expect(active.isEnded, "The kid's session ends as soon as the parent stops allowing it")
        #expect(sessions.current == nil)
        let next = sessions.session(profileID: "local.leo", identity: leoIdentity, baseURL: familySeerr)
        #expect(next !== active)
        await #expect(throws: SeerrSessionError.self) { try await next.signIn() }
        #expect(!SeerrKidAccess.isAvailable(featureEnabled: true, session: next.state), "Discover drops Seerr")
        await next.end().value
    }

    /// Defense in depth: a session admitted through "Allow anyway" is never reused once the override is gone, however
    /// it went.
    @Test func `a session admitted through Allow anyway is not reused once the override is gone`() async throws {
        let leo = SeerrUser(
            id: 8,
            permissions: SeerrPermission.request.rawValue | SeerrPermission.autoApprove.rawValue,
            displayName: "Leo",
            avatar: nil,
        )
        let family = FamilySeerr(users: [
            "leo-token": user(id: 8, name: "Leo", permissions: leo.permissions ?? 0),
            "mia-token": user(id: 7, name: "Mia", permissions: SeerrPermission.request.rawValue),
        ])
        let stub = HTTPStub { family.response(for: $0) }
        let sessions = makeSessions(stub)
        overrides.allow(profileID: "local.leo", user: leo)
        let leoIdentity = SeerrProfileIdentity(profileID: "local.leo", plexHomeToken: "leo-token")
        let active = sessions.session(profileID: "local.leo", identity: leoIdentity, baseURL: familySeerr)
        _ = try await active.signIn()
        #expect(active.isStillAdmitted)

        overrides.remove(profileIDs: ["local.leo"])

        #expect(!active.isStillAdmitted)
        let next = sessions.session(profileID: "local.leo", identity: leoIdentity, baseURL: familySeerr)
        #expect(next !== active)
        #expect(active.isEnded)
        await next.end().value

        // A user with no risky permissions needs no override and keeps its session.
        let miaIdentity = SeerrProfileIdentity(profileID: "local.mia", plexHomeToken: "mia-token")
        let mia = sessions.session(profileID: "local.mia", identity: miaIdentity, baseURL: familySeerr)
        _ = try await mia.signIn()
        #expect(mia.isStillAdmitted)
        #expect(sessions.session(profileID: "local.mia", identity: miaIdentity, baseURL: familySeerr) === mia)
        await mia.end().value
    }

    @Test func `an unreachable server marks every profile`() async {
        let stub = HTTPStub { _ in .status(503) }
        let directory = FakeDirectory(
            profiles: [.local(LocalProfile(id: "local.mia", name: "Mia"))],
            identities: ["local.mia": SeerrProfileIdentity(profileID: "local.mia", plexHomeToken: "mia-token")],
            seerr: makeSessions(stub),
        )
        let store = SeerrStore(userDefaults: TestDefaults.make(), certifications: SeerrCertificationStore(fileURL: nil))
        store.setBaseURL(familySeerr.absoluteString)
        let model = SeerrSettingsModel(store: store, directory: directory, probe: SeerrPublicProbe(session: stub.session))

        await model.refresh()

        #expect(model.server == .unreachable)
        #expect(model.profiles.map(\.status) == [.serverUnreachable])
        #expect(Self.posts(to: "/api/v1/auth/plex", in: stub).isEmpty)
    }

    @Test func `an old Seerr signs no profile in`() async {
        let stub = HTTPStub { request in
            switch request.url?.path {
            case "/api/v1/settings/public": .json(publicSettings(cacheImages: true, localLogin: true))
            case "/api/v1/status": .json(#"{"version":"3.3.0"}"#)
            default: .status(404)
            }
        }
        let directory = FakeDirectory(
            profiles: [.local(LocalProfile(id: "local.mia", name: "Mia"))],
            identities: ["local.mia": SeerrProfileIdentity(profileID: "local.mia", plexHomeToken: "mia-token")],
            seerr: makeSessions(stub),
        )
        let store = SeerrStore(userDefaults: TestDefaults.make(), certifications: SeerrCertificationStore(fileURL: nil))
        store.setBaseURL(familySeerr.absoluteString)
        let model = SeerrSettingsModel(store: store, directory: directory, probe: SeerrPublicProbe(session: stub.session))

        await model.refresh()

        #expect(model.notices == [.unsupportedVersion("3.3.0")])
        #expect(model.profiles.map(\.status) == [.serverUnsupported])
        #expect(Self.posts(to: "/api/v1/auth/plex", in: stub).isEmpty)
    }

    @Test func `a saved address is normalized and an invalid one is refused`() async {
        let stub = HTTPStub { _ in .status(503) }
        let directory = FakeDirectory(profiles: [], identities: [:], seerr: makeSessions(stub))
        let store = SeerrStore(userDefaults: TestDefaults.make(), certifications: SeerrCertificationStore(fileURL: nil))
        let model = SeerrSettingsModel(store: store, directory: directory, probe: SeerrPublicProbe(session: stub.session))
        #expect(model.server == .notSet)
        #expect(!model.needsRefresh)

        model.address = "http://requests.example.com"
        #expect(await model.saveAddress() == false)
        #expect(model.addressIsInvalid)
        #expect(store.baseURL == nil)

        model.address = "http://seerr.local:5055/api/v1"
        #expect(await model.saveAddress() == true)
        #expect(!model.addressIsInvalid)
        #expect(store.baseURL?.absoluteString == "http://seerr.local:5055")
        #expect(model.approvalsURL?.absoluteString == "http://seerr.local:5055/requests")

        model.removeServer()
        #expect(model.server == .notSet)
        #expect(store.baseURL == nil)
    }
}
