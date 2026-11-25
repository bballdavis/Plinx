import Foundation
import PlinxCore
import XCTest
@testable import Plinx

/// The Seerr kid flow against the family's own live Seerr server, for the owner's verification before Seerr ships to
/// kids (docs/product/seerr-discover.md, step 8). It runs only with `scripts/tests/live_seerr_tests.sh`, which reads
/// `test_creds.yaml`, and skips unless `PLINX_SEERR_URL`, `PLINX_PLEX_TOKEN` and `PLINX_SEERR_KID_PROFILE` are set
/// (`PLINX_SEERR_KID_PIN` when the Home user has a PIN).
///
/// It signs in exactly as the app does for a Plex Home kid: it switches to the named Home user through plex.tv to get
/// that kid's own token (never the owner's), signs in to Seerr with it through `SeerrProfileSession` (`/auth/plex`),
/// runs the permission review, reads one discover page through `SafeSeerrCatalogService` under a strict kid policy,
/// lists the kid's own requests and logs out.
///
/// It never asks for a title unless the owner runs the script with `--request`, which sets both
/// `PLINX_SEERR_REQUEST_TMDB_ID` and `PLINX_SEERR_SEND_REQUEST=1`: that creates a real pending request on the server,
/// owned by the kid's Seerr user, for a parent to approve or decline in Seerr. The title alone, left in
/// `test_creds.yaml` or the shell, sends nothing.
///
/// Nothing here prints or attaches a token, a cookie or the server's address: failures name a status code or an error
/// type only.
@MainActor
final class SeerrLiveTests: XCTestCase {
    /// The strict kid policy: G movies and TV-Y or TV-Y7 shows. Unrated library content is allowed, which Seerr must
    /// ignore: an uncertified Seerr title never shows.
    static let maxMovie = PlinxRating.g
    static let maxTV = PlinxRating.tvY7
    static let clientIdentifier = "plinx-live-tests"
    /// Marks the summary lines `scripts/tests/live_seerr_tests.sh` prints.
    static let summaryTag = "[seerr-live]"

    private struct Configuration {
        let seerrURL: URL
        let plexToken: String
        let kidProfile: String
        let kidPIN: String?
    }

    private struct SignedIn {
        let session: SeerrProfileSession
        let services: SeerrServices
        let instance: SeerrInstance
    }

    private var overrideDefaults: UserDefaults?
    private var overrideSuiteName: String?

    override func tearDown() async throws {
        if let overrideSuiteName {
            overrideDefaults?.removePersistentDomain(forName: overrideSuiteName)
        }
        overrideDefaults = nil
        overrideSuiteName = nil
        try await super.tearDown()
    }

    // MARK: - Tests

    func test_liveSeerr_kidSignsInSeesOnlyAllowedTitlesAndLogsOut() async throws {
        let configuration = try Self.configuration()
        do {
            let signedIn = try await signIn(configuration)
            let session = signedIn.session
            let services = signedIn.services

            // The permission review passed: never an administrator, and nothing a parent hasn't allowed.
            let review = try XCTUnwrap(session.permissionReview, "Seerr sent the kid's user without its permissions")
            XCTAssertFalse(review.isAdministrator, "The kid's Seerr user must not be an administrator")
            XCTAssertTrue(review.risky.isEmpty, "The kid's Seerr user has permissions that let requests skip a parent")
            XCTAssertTrue(SeerrKidAccess.isAvailable(featureEnabled: true, session: session.state))

            // One discover page through the safe catalog, under the strict kid policy.
            let page = try await services.catalog.discover(.trending, page: 1)
            for title in page.titles {
                assertPassesStrictPolicy(title, services: services)
            }
            // Posters only through Seerr's own image proxy, and none at all without its image caching.
            if let path = page.titles.lazy.compactMap(\.posterPath).first {
                let artwork = services.catalog.artworkURL(path: path, width: 342)
                if signedIn.instance.cacheImages {
                    // Compared, never printed: a failure must not show the server's address.
                    XCTAssertTrue(artwork?.host() == configuration.seerrURL.host(), "Posters come from Seerr itself")
                    XCTAssertTrue(artwork?.path().contains("/imageproxy/") == true, "Posters go through the proxy")
                } else {
                    XCTAssertNil(artwork, "Without image caching kids see title tiles, never TMDB")
                }
            }

            // Only the kid's own requests, each still passing the boundary.
            let requests = try await services.catalog.myRequests(page: 1)
            XCTAssertTrue(requests.asks.allSatisfy(\.isMine), "Only the kid's own requests are listed")
            for ask in requests.asks {
                let certification = services.certificationStore.certification(of: ask.ref, server: services.server)
                XCTAssertTrue(certification.map { services.contentGate.isAllowed($0) } ?? false)
            }

            attachSummary(signedIn, review: review, shownTitles: page.titles.count, requests: requests.asks.count)
            await logOut(session)
        } catch let skip as XCTSkip {
            throw skip
        } catch {
            XCTFail("Live Seerr check failed: \(Self.redacted(error))")
        }
    }

    /// Owner opt-in only (`live_seerr_tests.sh --request`): creates a real pending request on the server.
    func test_liveSeerr_optInRequestIsTheKidsOwnAndWaitsForAParent() async throws {
        let configuration = try Self.configuration()
        guard LiveTestCredentials.value(named: "PLINX_SEERR_SEND_REQUEST") == "1" else {
            throw XCTSkip("No request is sent unless live_seerr_tests.sh runs with --request (it creates a real request).")
        }
        guard let raw = LiveTestCredentials.value(named: "PLINX_SEERR_REQUEST_TMDB_ID") else {
            throw XCTSkip("No request is sent unless PLINX_SEERR_REQUEST_TMDB_ID is set (it creates a real request).")
        }
        guard let ref = Self.titleRef(raw) else {
            throw XCTSkip("PLINX_SEERR_REQUEST_TMDB_ID must be a TMDB ID, movie:<id> or tv:<id>.")
        }
        do {
            let signedIn = try await signIn(configuration)
            let services = signedIn.services
            let review = try XCTUnwrap(signedIn.session.permissionReview)
            guard review.canRequest(ref.kind) else {
                await logOut(signedIn.session)
                throw XCTSkip("The kid's Seerr user has no Request permission for this kind of title.")
            }

            // The title must pass the strict policy before anything is sent.
            do {
                _ = try await services.catalog.title(ref)
            } catch ContentSafetyError.blocked {
                await logOut(signedIn.session)
                XCTFail("The chosen title doesn't pass the strict kid policy (G movies, TV-Y7 shows); nothing was sent")
                return
            }
            let receipt = try await services.catalog.ask(SeerrKidRequest(title: ref))
            XCTAssertNotNil(receipt.requestID, "Seerr answered with the request it created")

            let requests = try await services.catalog.myRequests(page: 1)
            let ask = try XCTUnwrap(
                requests.asks.first { $0.ref == ref },
                "The request is listed among the kid's own requests"
            )
            XCTAssertTrue(ask.isMine, "The request is owned by the kid's own Seerr user")
            XCTAssertEqual(ask.status, .pending, "The request waits for a parent in Seerr")
            await logOut(signedIn.session)
        } catch let skip as XCTSkip {
            throw skip
        } catch {
            XCTFail("Live Seerr request failed: \(Self.redacted(error))")
        }
    }

    // MARK: - Steps

    private static func configuration() throws -> Configuration {
        guard LiveTestCredentials.hasSeerrKidCredentials,
              let rawURL = LiveTestCredentials.value(named: "PLINX_SEERR_URL"),
              let plexToken = LiveTestCredentials.value(named: "PLINX_PLEX_TOKEN"),
              let kidProfile = LiveTestCredentials.value(named: "PLINX_SEERR_KID_PROFILE")
        else {
            throw XCTSkip(
                "Live Seerr credentials are not configured. Set PLINX_SEERR_URL, PLINX_PLEX_TOKEN and "
                    + "PLINX_SEERR_KID_PROFILE in test_creds.yaml and run scripts/tests/live_seerr_tests.sh."
            )
        }
        // The same address rule as parent settings; the address itself is never printed.
        guard let seerrURL = try? SeerrServerAddress.normalized(rawURL) else {
            throw XCTSkip("PLINX_SEERR_URL is not an address Plinx accepts (https, or http on the home network).")
        }
        return Configuration(
            seerrURL: seerrURL,
            plexToken: plexToken,
            kidProfile: kidProfile,
            kidPIN: LiveTestCredentials.value(named: "PLINX_SEERR_KID_PIN")
        )
    }

    /// Checks Seerr's public settings and version, switches to the kid through plex.tv, and signs in to Seerr as the
    /// kid with a session of the test's own.
    private func signIn(_ configuration: Configuration) async throws -> SignedIn {
        let instance = try await SeerrPublicProbe().instance(at: configuration.seerrURL)
        guard instance.isSupportedVersion else {
            throw LiveSeerrFailure("Seerr \(instance.version ?? "of an unknown version") is older than 3.4.0")
        }
        guard instance.mediaServerType == .plex else {
            throw XCTSkip("This Seerr server isn't on Plex; the live test signs a Plex Home kid in.")
        }

        let kidToken = try await kidHomeToken(configuration)
        // Compared, never printed.
        XCTAssertTrue(kidToken != configuration.plexToken, "Seerr must never see the owner's token")

        let suiteName = "plinx.live.seerr.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        overrideDefaults = defaults
        overrideSuiteName = suiteName
        let session = SeerrProfileSession(
            profileID: "live-seerr-kid",
            baseURL: configuration.seerrURL,
            identity: SeerrProfileIdentity(profileID: "live-seerr-kid", plexHomeToken: kidToken),
            quickConnect: JellyfinQuickConnectAuthorizer(),
            permissionOverrides: SeerrPermissionOverrideStore(defaults: defaults),
            contentGate: ContentSafetyGate(policy: .ratingOnly(
                maxMovie: Self.maxMovie,
                maxTV: Self.maxTV,
                allowUnrated: true
            )),
            certificationStore: SeerrCertificationStore(fileURL: nil)
        )
        do {
            let services = try await session.signIn()
            XCTAssertEqual(session.resolvedMethod, .plexHome, "The kid signs in with their own Plex Home user")
            return SignedIn(session: session, services: services, instance: instance)
        } catch {
            let wasRefused = session.state == .failed(.refused)
            await session.end().value
            if wasRefused {
                throw LiveSeerrFailure(
                    "Seerr refused the kid's Plex sign-in. Import the user in Seerr or turn on new Plex sign-in"
                )
            }
            throw error
        }
    }

    /// The named Home user's own token, from plex.tv's switch. Only a Home user plex.tv says is not an admin.
    private func kidHomeToken(_ configuration: Configuration) async throws -> String {
        let client = PlexCloudNetworkClient(
            authToken: configuration.plexToken,
            clientIdentifier: Self.clientIdentifier,
            session: URLSession(configuration: .ephemeral)
        )
        let home: PlexHome = try await client.request(path: "/home/users", method: "GET")
        let wanted = configuration.kidProfile.lowercased()
        let matches = home.users.filter { user in
            [user.title, user.username, user.friendlyName].compactMap { $0?.lowercased() }.contains(wanted)
        }
        guard matches.count == 1, let kid = matches.first else {
            throw LiveSeerrFailure("PLINX_SEERR_KID_PROFILE names \(matches.count) Plex Home users; it must name one")
        }
        guard kid.admin == false else {
            throw LiveSeerrFailure("The named Home user is an admin (or plex.tv didn't say); use a kid's Home user")
        }
        var headers: [String: String] = [:]
        var body: Data?
        if let pin = configuration.kidPIN {
            headers["Content-Type"] = "application/json"
            body = try JSONEncoder().encode(["pin": pin])
        }
        let switched: PlexCloudUser = try await client.request(
            path: "/home/users/\(kid.uuid)/switch",
            method: "POST",
            headers: headers,
            body: body
        )
        guard !switched.authToken.isEmpty else { throw LiveSeerrFailure("plex.tv returned no Home token") }
        return switched.authToken
    }

    /// Logs out on Seerr and closes the session: its services stop and its cookies are gone.
    private func logOut(_ session: SeerrProfileSession) async {
        await session.end().value
        XCTAssertTrue(session.state == .ended, "The session ended")
        XCTAssertNil(session.services, "Services stop when the session ends")
        XCTAssertTrue(session.sessionCookieStorage?.cookies?.isEmpty ?? true, "The session's cookies are gone")
    }

    // MARK: - Checks

    /// Judges a title independently of the gate: not adult, a recognized US certification, none adult-only, and every
    /// recognized one within the strict ceiling of its own scale.
    private func assertPassesStrictPolicy(
        _ title: SeerrTitle,
        services: SeerrServices,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let label = "\(title.ref.kind.rawValue) \(title.ref.tmdbID)"
        XCTAssertNotEqual(title.isAdult, true, "\(label): TMDB flags it adult", file: file, line: line)
        guard let certification = services.certificationStore.certification(of: title.ref, server: services.server)
        else {
            XCTFail("\(label): shown without a certification the boundary judged", file: file, line: line)
            return
        }
        XCTAssertFalse(certification.isAdult, "\(label): adult", file: file, line: line)
        var recognized: [PlinxRating] = []
        for value in certification.usCertifications {
            switch ContentRatingNormalizer.classify(value) {
            case let .rated(rating):
                recognized.append(rating)
            case .adultOnly:
                XCTFail("\(label): adult-only certification \(value)", file: file, line: line)
            case .unrated:
                continue
            }
        }
        XCTAssertFalse(recognized.isEmpty, "\(label): unrated titles must never pass", file: file, line: line)
        for rating in recognized {
            let ceiling = rating.isTVRating ? Self.maxTV : Self.maxMovie
            XCTAssertLessThanOrEqual(rating, ceiling, "\(label): \(rating.rawValue) is over the ceiling", file: file,
                                     line: line)
        }
    }

    /// Seerr's version and settings, the user ID and permissions, and counts. No token, cookie, address or name.
    private func attachSummary(_ signedIn: SignedIn, review: SeerrPermissionReview, shownTitles: Int, requests: Int) {
        let instance = signedIn.instance
        var userID = "?"
        if case let .signedIn(user, _) = signedIn.session.state {
            userID = String(user.id)
        }
        let notices = SeerrServerNotice.notices(for: instance).map { String(describing: $0) }
        let lines = [
            "Seerr version: \(instance.version ?? "unknown")",
            "Image caching: \(instance.cacheImages ? "on" : "off (kids see title tiles)")",
            "Local sign-in: \(instance.localLogin ? "on" : "off (Seerr local users can't sign in)")",
            "New Plex sign-in: \(instance.newPlexLogin ? "on" : "off")",
            "Notices for parents: \(notices.isEmpty ? "none" : notices.joined(separator: ", "))",
            "Kid's Seerr user ID: \(userID)",
            "Can request movies: \(review.canRequest(.movie)), shows: \(review.canRequest(.tv))",
            "Warnings: \(review.warned.map { String(describing: $0) }.joined(separator: ", "))",
            "Trending titles shown under G / TV-Y7: \(shownTitles)",
            "Kid's own requests listed: \(requests)",
        ]
        // Safe to print: the log shows the owner what the parent pages will say. `live_seerr_tests.sh` prints only
        // these tagged lines from the log.
        for line in lines {
            print("\(Self.summaryTag) \(line)")
        }
        let attachment = XCTAttachment(string: lines.joined(separator: "\n"))
        attachment.name = "seerr-live-summary"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    // MARK: - Values

    /// `123`, `movie:123` or `tv:123`.
    static func titleRef(_ raw: String) -> SeerrTitleRef? {
        let parts = raw.lowercased().split(separator: ":", maxSplits: 1).map(String.init)
        switch parts.count {
        case 1:
            return Int(parts[0]).map(SeerrTitleRef.movie)
        case 2:
            guard let id = Int(parts[1]) else { return nil }
            switch parts[0] {
            case "movie": return .movie(id)
            case "tv", "show": return .tv(id)
            default: return nil
            }
        default:
            return nil
        }
    }

    /// What a failure may say: a status code or an error's kind, never a URL, a token or a cookie.
    static func redacted(_ error: Error) -> String {
        switch error {
        case let failure as LiveSeerrFailure:
            failure.message
        case let SeerrAPIError.requestFailed(statusCode):
            "Seerr answered HTTP \(statusCode)"
        case SeerrAPIError.decodingFailed:
            "Seerr's answer could not be read"
        case let PlexAPIError.requestFailed(statusCode):
            "plex.tv answered HTTP \(statusCode)"
        case PlexAPIError.decodingFailed:
            "plex.tv's answer could not be read"
        case let session as SeerrSessionError:
            "Seerr session: \(Self.describe(session))"
        case ContentSafetyError.blocked:
            "a title was blocked by the safety boundary"
        case let urlError as URLError:
            "network error \(urlError.code.rawValue)"
        default:
            "\(type(of: error))"
        }
    }

    private static func describe(_ error: SeerrSessionError) -> String {
        switch error {
        case .noIdentity: "no identity"
        case let .unsupportedServer(version): "unsupported server \(version ?? "of an unknown version")"
        case .refused: "sign-in refused"
        case .jellyfinAdministrator: "Jellyfin administrator"
        case let .blockedPermissions(review): "blocked permissions \(review.risky.map { String(describing: $0) })"
        case .unreadablePermissions: "permissions not sent"
        case .ended: "ended"
        case .unavailable: "Seerr or the network failed"
        }
    }
}

/// A failure the live test words itself, safe to print.
struct LiveSeerrFailure: Error {
    let message: String

    init(_ message: String) {
        self.message = message
    }
}

/// The opt-in request's value parsing runs everywhere, without a server.
final class SeerrLiveTestValueTests: XCTestCase {
    @MainActor
    func test_requestTitleAcceptsAnIDOrAKind() {
        XCTAssertEqual(SeerrLiveTests.titleRef("603"), .movie(603))
        XCTAssertEqual(SeerrLiveTests.titleRef("movie:603"), .movie(603))
        XCTAssertEqual(SeerrLiveTests.titleRef("TV:1396"), .tv(1396))
        XCTAssertNil(SeerrLiveTests.titleRef("person:1"))
        XCTAssertNil(SeerrLiveTests.titleRef("tv:abc"))
        XCTAssertNil(SeerrLiveTests.titleRef(""))
    }

    @MainActor
    func test_failuresNeverCarryAnAddressOrToken() {
        let urlError = URLError(
            .cannotConnectToHost,
            userInfo: [NSURLErrorFailingURLStringErrorKey: "https://seerr.invalid/api/v1/auth/plex?token=secret"]
        )
        let message = SeerrLiveTests.redacted(urlError)
        XCTAssertFalse(message.contains("seerr.invalid"))
        XCTAssertFalse(message.contains("secret"))
        XCTAssertEqual(SeerrLiveTests.redacted(SeerrAPIError.requestFailed(statusCode: 403)), "Seerr answered HTTP 403")
    }
}
