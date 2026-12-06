import Foundation
import AVFoundation
import PlinxCore
import XCTest
@testable import Plinx

/// The sample catalog answers by path and query only; any host reaches it.
private let demoBaseURL = "http://demo.plinx.invalid"

@MainActor
final class DemoFixtureTests: XCTestCase {
    func testPlexCloudStandInAnswersOnlyPlexTVRequestsCarryingARegisteredToken() throws {
        let token = "plinx-stand-in-test-\(UUID().uuidString)"
        let session = try XCTUnwrap(PlexDirectSession(
            userUUID: "plinx-stand-in-test",
            displayName: "Stand-in Test",
            token: token,
            serverName: "Stand-in Test Server",
            serverIdentifier: "plinx-stand-in-test-server",
            serverURL: URL(string: "http://127.0.0.1:32400")!
        ))
        PlexCloudStandIn.register(session)
        defer { PlexCloudStandIn.unregister(token: token) }

        func request(_ string: String, token: String?, method: String = "GET") -> URLRequest {
            var request = URLRequest(url: URL(string: string)!)
            request.httpMethod = method
            if let token {
                request.setValue(token, forHTTPHeaderField: "X-Plex-Token")
            }
            return request
        }

        // Answered on the device: plex.tv and its subdomains, with the registered token in a header or the query.
        XCTAssertTrue(PlexCloudStandIn.canInit(with: request("https://plex.tv/api/v2/resources", token: token)))
        XCTAssertTrue(PlexCloudStandIn.canInit(with: request("https://clients.plex.tv/api/v2/user", token: token)))
        XCTAssertTrue(PlexCloudStandIn.canInit(with: request("https://plex.tv/api/v2/user?X-Plex-Token=\(token)", token: nil)))
        // Never touched: other tokens, sign-in without a token, the server itself and look-alike hosts.
        XCTAssertFalse(PlexCloudStandIn.canInit(with: request("https://plex.tv/api/v2/user", token: "family-token")))
        XCTAssertFalse(PlexCloudStandIn.canInit(with: request("https://plex.tv/api/v2/pins", token: nil, method: "POST")))
        XCTAssertFalse(PlexCloudStandIn.canInit(with: request("http://127.0.0.1:32400/library/sections", token: token)))
        XCTAssertFalse(PlexCloudStandIn.canInit(with: request("https://notplex.tv/api/v2/user", token: token)))
        XCTAssertFalse(PlexCloudStandIn.canInit(with: request("https://plex.tv.example.com/api/v2/user", token: token)))

        // The resources are the session's one loopback server, which the account does not administer.
        let resources = try XCTUnwrap(PlexCloudStandIn.response(for: request("https://plex.tv/api/v2/resources", token: token)))
        XCTAssertEqual(resources.statusCode, 200)
        let decoded = try JSONDecoder().decode([PlexCloudResource].self, from: resources.body)
        XCTAssertEqual(decoded, [session.resource])
        XCTAssertEqual(decoded.first?.connections?.first?.address, "127.0.0.1")
        XCTAssertEqual(decoded.first?.owned, false)

        // Anything without a stand-in answer is refused on the device instead of being sent with the token.
        let watchlist = request("https://discover.provider.plex.tv/library/sections/watchlist/all", token: token)
        XCTAssertTrue(PlexCloudStandIn.canInit(with: watchlist))
        XCTAssertEqual(PlexCloudStandIn.response(for: watchlist)?.statusCode, 404)

        // Once unregistered, the token is no longer answered.
        PlexCloudStandIn.unregister(token: token)
        XCTAssertFalse(PlexCloudStandIn.canInit(with: request("https://plex.tv/api/v2/resources", token: token)))
        XCTAssertNil(PlexCloudStandIn.response(for: request("https://plex.tv/api/v2/resources", token: token)))
    }

    func testSampleLibraryNeverJoinsAnExistingFamilySession() async throws {
        defer { DemoFixtureBootstrap.stop() }
        let family = MediaAccount.jellyfin(JellyfinAccount(connection: JellyfinConnection(
            baseURL: URL(string: "https://family.invalid")!,
            serverID: "family-server",
            serverName: "Family",
            serverVersion: "10.11.0",
            userID: "family-user",
            username: "Family"
        )))
        let session = try makeIsolatedSession(accounts: [(family, "family-token")])
        try await waitForHydration(of: session)
        let statusBefore = session.status
        XCTAssertNotEqual(statusBefore, .needsAccount)

        await DemoFixtureBootstrap.start(sessionManager: session)

        XCTAssertFalse(DemoFixtureBootstrap.isActive)
        XCTAssertEqual(session.accounts.map(\.id), [family.id])
        XCTAssertNil(session.accountStore.account(id: DemoFixtureBootstrap.accountID))
        XCTAssertEqual(session.status, statusBefore)
    }

    /// A Plex account made on the spot (for example with Continue with Apple on plex.tv) reaches no Plex Media Server.
    /// At first launch its server step offers the sample library, which replaces the account instead of leaving the
    /// setup on an empty page.
    func testServerlessFirstAccountCanBeReplacedBySampleLibrary() async throws {
        defer { DemoFixtureBootstrap.stop() }
        let session = try makeIsolatedSession()
        try await waitForHydration(of: session)
        XCTAssertEqual(session.status, .needsAccount)
        let flow = AccountSetupFlow(purpose: .firstLaunch, sessionManager: session)
        let account = try addServerlessPlexAccount(to: session)

        await flow.plexAccountAdded(account.addition, token: account.token)
        XCTAssertEqual(flow.path.last, .plexServers(accountID: account.id, userUUID: account.uuid))
        XCTAssertTrue(flow.offersSampleLibrary(replacing: account.id))

        let started = await flow.replaceWithSampleLibrary(accountID: account.id)

        XCTAssertTrue(started)
        XCTAssertEqual(session.status, .ready)
        XCTAssertTrue(DemoFixtureBootstrap.isDemoSession(session))
        XCTAssertEqual(session.accounts.map(\.id), [DemoFixtureBootstrap.accountID])
    }

    /// Going back from the server step at first launch signs the new account out again, so the sample library (which
    /// starts only while no account exists) still opens from the sign-in information.
    func testBackingOutOfFirstLaunchServerStepRemovesTheAccount() async throws {
        defer { DemoFixtureBootstrap.stop() }
        let session = try makeIsolatedSession()
        try await waitForHydration(of: session)
        let flow = AccountSetupFlow(purpose: .firstLaunch, sessionManager: session)
        flow.continueToProviderChoice()
        let account = try addServerlessPlexAccount(to: session)
        await flow.plexAccountAdded(account.addition, token: account.token)
        XCTAssertEqual(flow.path.count, 2)

        flow.path.removeLast()

        XCTAssertEqual(flow.path, [.providerChoice])
        XCTAssertTrue(session.accounts.isEmpty)
        XCTAssertEqual(session.status, .needsAccount)
        await DemoFixtureBootstrap.start(sessionManager: session)
        XCTAssertEqual(session.status, .ready)
    }

    /// A protected Home user's switch answers after the user went back past the account: the late answer neither
    /// brings the account's server step back nor leaves its Home token behind.
    func testLateHomeUserChoiceAfterBackingOutIsIgnored() async throws {
        let session = try makeIsolatedSession()
        try await waitForHydration(of: session)
        let flow = AccountSetupFlow(purpose: .firstLaunch, sessionManager: session)
        flow.continueToProviderChoice()
        let account = try addServerlessPlexAccount(to: session)
        let child = PlexHomeUser(
            id: 2, uuid: "child-\(UUID().uuidString)", title: "Child", username: nil, email: nil,
            friendlyName: nil, thumb: nil, protected: true, pin: nil
        )
        let addition = SessionManager.PlexAccountAddition(
            account: account.addition.account,
            homeUsers: account.addition.homeUsers + [child],
            ownerUUID: account.uuid,
            wasAlreadyAdded: false
        )
        await flow.plexAccountAdded(addition, token: account.token)
        XCTAssertEqual(flow.path.last, .plexHomeUser(accountID: account.id))

        flow.path.removeLast()
        XCTAssertTrue(session.accounts.isEmpty)
        // The switch finished on plex.tv and stored the child's token before reporting back.
        session.accountStore.setHomeToken("late-child-token", accountID: account.id, userUUID: child.uuid)
        await flow.plexHomeUserChosen(accountID: account.id, userUUID: child.uuid, token: "late-child-token")

        XCTAssertEqual(flow.path, [.providerChoice])
        XCTAssertTrue(session.accounts.isEmpty)
        XCTAssertNil(session.accountStore.homeToken(accountID: account.id, userUUID: child.uuid))
    }

    /// Once its servers are chosen, the first account stays when the setup's later steps change.
    func testChosenFirstLaunchAccountIsKept() async throws {
        let session = try makeIsolatedSession()
        try await waitForHydration(of: session)
        let flow = AccountSetupFlow(purpose: .firstLaunch, sessionManager: session)
        flow.continueToProviderChoice()
        let account = try addServerlessPlexAccount(to: session)
        await flow.plexAccountAdded(account.addition, token: account.token)

        flow.plexServersChosen(accountID: account.id, userUUID: account.uuid, disabledServerIDs: [])
        XCTAssertEqual(flow.path.last, .addAnotherAccount)
        flow.path.removeAll()

        XCTAssertEqual(session.accounts.map(\.id), [account.id])
    }

    func testSectionsFixtureIncludesDedicatedRatingLibraries() throws {
        let request = URLRequest(url: URL(string: "\(demoBaseURL)/library/sections/all")!)
        let response = DemoFixtureCatalog.response(for: request)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: response.data) as? [String: Any])
        let container = try XCTUnwrap(object["MediaContainer"] as? [String: Any])
        let sections = try XCTUnwrap(container["Directory"] as? [[String: Any]])

        XCTAssertEqual(response.statusCode, 200)
        XCTAssertEqual(sections.count, 5)
        XCTAssertEqual(sections.compactMap { $0["title"] as? String }, ["Family Movies", "Family TV", "Learning Videos", "Rating Test Movies", "Rating Test TV"])
    }

    func testCaptureRunsCanListOnlyTheFamilyLibraries() throws {
        DemoFixtureCatalog.listsFamilyLibrariesOnly = true
        defer { DemoFixtureCatalog.listsFamilyLibrariesOnly = false }
        let request = URLRequest(url: URL(string: "\(demoBaseURL)/library/sections/all")!)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: DemoFixtureCatalog.response(for: request).data) as? [String: Any])
        let sections = try XCTUnwrap((object["MediaContainer"] as? [String: Any])?["Directory"] as? [[String: Any]])

        XCTAssertEqual(sections.compactMap { $0["title"] as? String }, ["Family Movies", "Family TV", "Learning Videos"])
    }

    func testDemoHomeContainsContinueWatchingAndEnoughRows() throws {
        let request = URLRequest(url: URL(string: "\(demoBaseURL)/hubs/continueWatching")!)
        let response = DemoFixtureCatalog.response(for: request)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: response.data) as? [String: Any])
        let mediaContainer = try XCTUnwrap(object["MediaContainer"] as? [String: Any])
        let hubs = try XCTUnwrap(mediaContainer["Hub"] as? [[String: Any]])
        let items = try XCTUnwrap(hubs.first?["Metadata"] as? [[String: Any]])

        XCTAssertEqual(hubs.first?["title"] as? String, "Continue Watching")
        XCTAssertGreaterThanOrEqual(items.count, 6)
        XCTAssertTrue(items.allSatisfy { ($0["contentRating"] as? String) != nil })
    }

    func testDemoSearchReturnsFictionalMatchingContent() throws {
        var components = URLComponents(string: "\(demoBaseURL)/library/search")!
        components.queryItems = [URLQueryItem(name: "query", value: "moon")]
        let request = URLRequest(url: components.url!)
        let response = DemoFixtureCatalog.response(for: request)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: response.data) as? [String: Any])
        let mediaContainer = try XCTUnwrap(object["MediaContainer"] as? [String: Any])
        let results = try XCTUnwrap(mediaContainer["SearchResult"] as? [[String: Any]])

        XCTAssertEqual(results.count, 1)
        XCTAssertEqual((results.first?["Metadata"] as? [String: Any])?["title"] as? String, "Moonbound")
    }

    /// The sample titles' ratings, read as the app reads a Plex server's, show every mark the title pages, the Apple TV
    /// hero and the playlist rows can draw.
    func testSampleTitlesCarryRatingsWithEveryMark() throws {
        func ratings(of id: String) throws -> (scores: [MediaRating], sourceless: Double?) {
            let request = URLRequest(url: URL(string: "\(demoBaseURL)/library/metadata/\(id)")!)
            let container = try JSONDecoder().decode(
                PlexItemMediaContainer.self,
                from: DemoFixtureCatalog.response(for: request).data
            )
            let media = MediaItem(plexItem: try XCTUnwrap(container.mediaContainer.metadata?.first, id))
            return (media.ratings, media.rating)
        }

        XCTAssertEqual(
            try ratings(of: "moonbound").scores.inDisplayOrder.map(\.source),
            [.rottenTomatoesCritic, .rottenTomatoesAudience, .imdb, .tmdb]
        )
        let rottenTomatoes = try ["moonbound", "big-build", "hidden-gardens"].flatMap { try ratings(of: $0).scores }
            .compactMap { rating in rating.isRottenTomatoesFresh.map { "\(rating.source) \($0 ? "fresh" : "rotten")" } }
        XCTAssertEqual(Set(rottenTomatoes), [
            "rottenTomatoesCritic fresh", "rottenTomatoesCritic rotten",
            "rottenTomatoesAudience fresh", "rottenTomatoesAudience rotten",
        ])
        // A title an older agent matched sends no Rating list: its rating images still name its scores.
        XCTAssertEqual(try ratings(of: "robot-club").scores.map(\.source), [.imdb, .tmdb])
        XCTAssertEqual(try ratings(of: "space-camp").scores.inDisplayOrder.map(\.source), [.imdb, .tmdb])
        // Only a title's own metadata carries the Rating list, as on a Plex server; listings name their two scores.
        let listing = try metadata(at: "/library/sections/1/all")
        XCTAssertTrue(listing.allSatisfy { $0["Rating"] == nil })
        XCTAssertEqual(listing.first { $0["ratingKey"] as? String == "moonbound" }?["ratingImage"] as? String,
                       "rottentomatoes://image.rating.ripe")
        // The open movies are real films: no invented scores, and nothing without a source either.
        for id in ["big-buck-bunny", "spring", "rating-example", "rating-movie-pg", "backyard-sky"] {
            let result = try ratings(of: id)
            XCTAssertEqual(result.scores, [], id)
            XCTAssertNil(result.sourceless, id)
        }
    }

    /// Every title of every sample library has its own bundled poster and backdrop, not the plain fallback card.
    func testEverySampleTitleHasItsOwnArtwork() throws {
        let fallbackPoster = DemoArtwork.response(.poster, id: "sample").data
        let fallbackBackdrop = DemoArtwork.response(.backdrop, id: "sample").data
        XCTAssertFalse(fallbackPoster.isEmpty)
        var checked = 0
        for section in 1...5 {
            let request = URLRequest(url: URL(string: "\(demoBaseURL)/library/sections/\(section)/all")!)
            let object = try XCTUnwrap(
                JSONSerialization.jsonObject(with: DemoFixtureCatalog.response(for: request).data) as? [String: Any]
            )
            let items = try XCTUnwrap((object["MediaContainer"] as? [String: Any])?["Metadata"] as? [[String: Any]])
            for item in items {
                let title = item["title"] as? String ?? ""
                for (key, fallback) in [("thumb", fallbackPoster), ("art", fallbackBackdrop)] {
                    let path = try XCTUnwrap(item[key] as? String, title)
                    let response = DemoFixtureCatalog.response(for: URLRequest(url: URL(string: demoBaseURL + path)!))
                    XCTAssertEqual(response.statusCode, 200, "\(title) \(key)")
                    XCTAssertEqual(response.mimeType, "image/jpeg", "\(title) \(key)")
                    XCTAssertNotEqual(response.data, fallback, "\(title) \(key) is the fallback card")
                    checked += 1
                }
            }
        }
        XCTAssertGreaterThanOrEqual(checked, 90)
    }

    /// The other-editions lookup asks a section for one GUID; a sample title has no other edition.
    func testSectionListingFilteredByGUIDReturnsOnlyThatTitle() throws {
        var components = URLComponents(string: "\(demoBaseURL)/library/sections/1/all")!
        components.queryItems = [
            URLQueryItem(name: "type", value: "1"),
            URLQueryItem(name: "guid", value: "plex://fixture/moonbound"),
        ]
        let response = DemoFixtureCatalog.response(for: URLRequest(url: try XCTUnwrap(components.url)))
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: response.data) as? [String: Any])
        let items = try XCTUnwrap((object["MediaContainer"] as? [String: Any])?["Metadata"] as? [[String: Any]])

        XCTAssertEqual(items.compactMap { $0["ratingKey"] as? String }, ["moonbound"])
    }

    /// An image transcode request carries the artwork path percent-encoded in its `url`.
    func testTranscodedArtworkRequestServesTheSameImage() throws {
        var components = URLComponents(string: "\(demoBaseURL)/photo/:/transcode")!
        components.queryItems = [
            URLQueryItem(name: "url", value: "/artwork/backdrop/big-buck-bunny.jpg"),
            URLQueryItem(name: "width", value: "640"),
        ]
        let response = DemoFixtureCatalog.response(for: URLRequest(url: try XCTUnwrap(components.url)))

        XCTAssertEqual(response.statusCode, 200)
        XCTAssertEqual(response.data, DemoArtwork.response(.backdrop, id: "big-buck-bunny").data)
        XCTAssertNotEqual(response.data, DemoArtwork.response(.backdrop, id: "sample").data)
    }

    /// Sample Youtarr channels and videos, and a title without a drawing, each get an image.
    func testYoutarrAssetsAndUnknownTitlesGetAnImage() throws {
        let channel = DemoArtwork.response(forYoutarrAsset: "channel-sky-club.jpg")
        let video = DemoArtwork.response(forYoutarrAsset: "video-pond-watch.jpg")
        let unknown = DemoArtwork.response(forPlexArtwork: "/artwork/poster/not-a-title.jpg")

        XCTAssertEqual(channel.statusCode, 200)
        XCTAssertEqual(video.statusCode, 200)
        XCTAssertEqual(video.data, DemoArtwork.response(.thumb, id: "pond-watch").data)
        XCTAssertNotEqual(video.data, DemoArtwork.response(.backdrop, id: "sample").data)
        XCTAssertEqual(unknown.data, DemoArtwork.response(.poster, id: "sample").data)
    }

    func testDemoRelatedContentReturnsAHub() throws {
        let request = URLRequest(url: URL(string: "\(demoBaseURL)/library/metadata/moonbound/related")!)
        let response = DemoFixtureCatalog.response(for: request)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: response.data) as? [String: Any])
        let mediaContainer = try XCTUnwrap(object["MediaContainer"] as? [String: Any])
        let hubs = try XCTUnwrap(mediaContainer["Hub"] as? [[String: Any]])

        XCTAssertEqual(response.statusCode, 200)
        XCTAssertEqual(hubs.first?["title"] as? String, "More Like This")
        XCTAssertGreaterThanOrEqual((hubs.first?["Metadata"] as? [[String: Any]])?.count ?? 0, 1)
        let decoded = try JSONDecoder().decode(PlexHubMediaContainer.self, from: response.data)
        XCTAssertEqual(decoded.mediaContainer.hub?.first?.title, "More Like This")
    }

    func testDemoPlayQueueReturnsTheRequestedItem() throws {
        var components = URLComponents(string: "\(demoBaseURL)/playQueues")!
        components.queryItems = [URLQueryItem(name: "uri", value: "/library/metadata/moonbound")]
        var request = URLRequest(url: components.url!)
        request.httpMethod = "POST"

        let response = DemoFixtureCatalog.response(for: request)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: response.data) as? [String: Any])
        let mediaContainer = try XCTUnwrap(object["MediaContainer"] as? [String: Any])
        let items = try XCTUnwrap(mediaContainer["Metadata"] as? [[String: Any]])

        XCTAssertEqual(response.statusCode, 200)
        XCTAssertEqual(items.first?["title"] as? String, "Moonbound")
        XCTAssertEqual(mediaContainer["playQueueSelectedItemID"] as? Int, 1)
        let decoded = try JSONDecoder().decode(PlexPlayQueueResponse.self, from: response.data)
        XCTAssertEqual(decoded.mediaContainer.metadata?.first?.title, "Moonbound")
    }
    func testByteRangesAndHeadPreserveMediaLengths() throws {
        XCTAssertEqual(DemoHTTPResponse.byteRange("bytes=10-19", count: 100), 10...19)
        XCTAssertEqual(DemoHTTPResponse.byteRange("bytes=95-", count: 100), 95...99)
        XCTAssertEqual(DemoHTTPResponse.byteRange("bytes=-10", count: 100), 90...99)
        for invalid in ["bytes=100-", "bytes=-0", "bytes=9-1", "bytes=0-1,3-4", "bytes=no-", "items=1-2"] {
            XCTAssertNil(DemoHTTPResponse.byteRange(invalid, count: 100), invalid)
        }
        let data = Data(0..<100)
        let response = DemoFixtureResponse(statusCode: 200, mimeType: "video/mp4", data: data)
        var request = URLRequest(url: URL(string: "http://127.0.0.1/video/movie.mp4")!)
        request.setValue("bytes=10-19", forHTTPHeaderField: "Range")
        let payload = DemoHTTPResponse.encode(response, request: request)
        XCTAssertTrue(String(decoding: payload, as: UTF8.self).contains("Content-Range: bytes 10-19/100"))
        XCTAssertTrue(payload.suffix(10).elementsEqual(data[10..<20]))
        request.httpMethod = "HEAD"
        let head = String(decoding: DemoHTTPResponse.encode(response, request: request), as: UTF8.self)
        XCTAssertTrue(head.hasSuffix("\r\n\r\n"))
        XCTAssertTrue(head.contains("Content-Length: 10"))
    }

    func testBundledSampleFilmHasVideoTwoAudioTracksAndCaptions() async throws {
        XCTAssertTrue(DemoSampleMedia.isAvailable)
        let asset = AVURLAsset(url: try XCTUnwrap(DemoSampleMedia.url))
        let duration = try await asset.load(.duration)
        XCTAssertEqual(duration.seconds, Double(DemoSampleMedia.durationMilliseconds) / 1000, accuracy: 0.1)
        let video = try await asset.loadTracks(withMediaType: .video)
        let audio = try await asset.loadTracks(withMediaType: .audio)
        let captions = try await asset.loadTracks(withMediaType: .subtitle)
        XCTAssertEqual(video.count, 1)
        XCTAssertEqual(audio.count, 2)
        XCTAssertEqual(captions.count, 1)
    }

    func testEpisodeQueueKeepsTheRequestedEpisode() throws {
        let id = "space-camp-season-1-e-2"
        var request = URLRequest(url: URL(string: "\(demoBaseURL)/playQueues?uri=/library/metadata/\(id)")!)
        request.httpMethod = "POST"
        let response = try JSONDecoder().decode(PlexPlayQueueResponse.self, from: DemoFixtureCatalog.response(for: request).data)
        XCTAssertEqual(response.mediaContainer.metadata?.first?.ratingKey, id)
        let videoRequest = URLRequest(url: URL(string: "\(demoBaseURL)/video/\(id).mp4")!)
        let video = DemoFixtureCatalog.response(for: videoRequest)
        XCTAssertEqual(video.mimeType, "video/mp4")
        XCTAssertEqual(video.data.count, DemoSampleMedia.byteCount)
        let unknown = URLRequest(url: URL(string: "\(demoBaseURL)/video/not-an-item.mp4")!)
        XCTAssertEqual(DemoFixtureCatalog.response(for: unknown).statusCode, 404)
    }

    func testMixedCollectionActuallyExercisesSafetyFiltering() throws {
        let request = URLRequest(url: URL(string: "\(demoBaseURL)/library/collections/demo-mix/children")!)
        let response = try JSONDecoder().decode(PlexItemMediaContainer.self, from: DemoFixtureCatalog.response(for: request).data)
        let items = try XCTUnwrap(response.mediaContainer.metadata)
        XCTAssertEqual(items.count, 4)
        let gate = ContentSafetyGate(policy: .ratingOnly(maxMovie: .pg, maxTV: .tvPg, allowUnrated: false))
        let permitted = items.filter { gate.isAllowed(MediaItem(plexItem: $0)) }
        XCTAssertEqual(Set(permitted.map(\.ratingKey)), ["moonbound", "hidden-gardens"])
    }

    func testRatingLibrariesFilterEveryCeilingIndependentlyThroughProductionLoader() async throws {
        defer { DemoFixtureBootstrap.stop() }
        // Every request goes through `SafeMediaServices`, which follows the shared gate; restore the app's policy.
        let originalPolicy = ContentSafetyGate.shared.policy
        defer { ContentSafetyGate.shared.policy = originalPolicy }
        let (_, services) = try await startSampleLibrary()
        let libraries = try await services.library.libraries()
        let movies = try XCTUnwrap(libraries.first(where: { $0.sectionId == 4 }))
        let television = try XCTUnwrap(libraries.first(where: { $0.sectionId == 5 }))
        let loader = LibraryCatalogLoader(services: services)
        let movieCases: [(PlinxRating, [String])] = [
            (.g, ["g"]), (.pg, ["g", "pg"]), (.pg13, ["g", "pg", "pg13"]), (.r, ["g", "pg", "pg13", "r"]),
        ]
        let tvCases: [(PlinxRating, [String])] = [
            (.tvY, ["tvy"]), (.tvY7, ["tvy", "tvy7"]), (.tvG, ["tvy", "tvy7", "tvg"]),
            (.tvPg, ["tvy", "tvy7", "tvg", "tvpg"]),
            (.tv14, ["tvy", "tvy7", "tvg", "tvpg", "tv14"]),
            (.tvMa, ["tvy", "tvy7", "tvg", "tvpg", "tv14", "tvma"]),
        ]
        // Every movie/TV ceiling pair, in both unrated modes. Requests return
        // the full fixture; production authorization does the filtering.
        for (movieCeiling, movieIDs) in movieCases {
            for (tvCeiling, tvIDs) in tvCases {
                for allowUnrated in [false, true] {
                    ContentSafetyGate.shared.policy = SafetyPolicy.ratingOnly(maxMovie: movieCeiling, maxTV: tvCeiling, allowUnrated: allowUnrated)
                    let movieResult = try await loader.recentItems(for: movies, limit: 20)
                    let tvResult = try await loader.recentItems(for: television, limit: 20)
                    let expectedMovies = (movieIDs + (allowUnrated ? ["unrated"] : [])).map { "rating-movie-\($0)" }
                    let expectedTV = (tvIDs + (allowUnrated ? ["unrated"] : [])).map { "rating-tv-\($0)" }
                    XCTAssertEqual(Set(movieResult.items.map { $0.id }), Set(expectedMovies), "Movie \(movieCeiling), TV \(tvCeiling), unrated \(allowUnrated)")
                    XCTAssertEqual(Set(tvResult.items.map { $0.id }), Set(expectedTV), "Movie \(movieCeiling), TV \(tvCeiling), unrated \(allowUnrated)")
                }
            }
        }
        // Lower again after the permissive cases; prior access must not stick.
        ContentSafetyGate.shared.policy = SafetyPolicy.ratingOnly(maxMovie: .pg, maxTV: .tvPg, allowUnrated: false)
        let resetMovies = try await loader.recentItems(for: movies, limit: 20)
        XCTAssertEqual(Set(resetMovies.items.map { $0.id }), ["rating-movie-g", "rating-movie-pg"])
    }

    func testLearningVideosAreShapedLikeAYouTubeLibrary() throws {
        // Like a real agentless library, Learning Videos has no recently added hub; Family Movies and Family TV keep theirs.
        let learningHubs = try mediaContainer(at: "/hubs/sections/3")
        XCTAssertEqual(learningHubs["size"] as? Int, 0)
        XCTAssertNil(learningHubs["Hub"])
        let movieHub = try XCTUnwrap(try mediaContainer(at: "/hubs/sections/1")["Hub"] as? [[String: Any]])
            .first
        XCTAssertEqual(movieHub?["title"] as? String, "Recently Added Movies")
        XCTAssertEqual(movieHub?["hubIdentifier"] as? String, "movie.recentlyadded.1")
        XCTAssertEqual(movieHub?["key"] as? String, "/hubs/movie.recentlyadded.1")
        let tvHub = try XCTUnwrap(try mediaContainer(at: "/hubs/sections/2")["Hub"] as? [[String: Any]])
            .first
        XCTAssertEqual(tvHub?["title"] as? String, "Recently Added TV")
        XCTAssertEqual(tvHub?["hubIdentifier"] as? String, "tv.recentlyadded.2")
        XCTAssertEqual(tvHub?["key"] as? String, "/hubs/tv.recentlyadded.2")

        // Every video carries a channel, a category and a release date; three have been watched.
        let all = try metadata(at: "/library/sections/3/all")
        XCTAssertEqual(all.count, 10)
        XCTAssertEqual(Set(all.compactMap { $0["studio"] as? String }), ["Curious Builders", "Sky Watchers Club", "Maker Corner"])
        XCTAssertTrue(all.allSatisfy { ($0["Genre"] as? [[String: Any]])?.count == 1 })
        XCTAssertTrue(all.allSatisfy { $0["originallyAvailableAt"] is String })
        let watched = all.filter { $0["lastViewedAt"] != nil }
        XCTAssertEqual(Set(watched.compactMap { $0["ratingKey"] as? String }), ["backyard-sky", "friendly-dragons", "bread-science"])
        XCTAssertTrue(watched.allSatisfy { ($0["viewCount"] as? Int) == 1 })

        // The section listing honors the queries the recommendation rows send.
        let unwatched = try metadata(at: "/library/sections/3/all?unwatched=1&sort=addedAt:desc")
        XCTAssertEqual(unwatched.count, 7)
        XCTAssertTrue(unwatched.allSatisfy { $0["lastViewedAt"] == nil })
        let newest = try metadata(at: "/library/sections/3/all?sort=originallyAvailableAt:desc")
        XCTAssertEqual(newest.first?["ratingKey"] as? String, "cloud-journal")
        let dates = newest.compactMap { $0["originallyAvailableAt"] as? String }
        XCTAssertEqual(dates, dates.sorted(by: >))

        // Other libraries keep the fixture's default studio and genres.
        let movie = try XCTUnwrap(try metadata(at: "/library/sections/1/all").first)
        XCTAssertEqual(movie["studio"] as? String, "Plinx Fixture Studio")
        XCTAssertNil(movie["lastViewedAt"])
    }

    /// The Learning Videos rows, through the production loader, `SafeMediaServices` and the projection.
    func testLearningVideosGetThePlinxRecommendationRows() async throws {
        defer { DemoFixtureBootstrap.stop() }
        let originalPolicy = ContentSafetyGate.shared.policy
        defer { ContentSafetyGate.shared.policy = originalPolicy }
        let (_, services) = try await startSampleLibrary()
        ContentSafetyGate.shared.policy = SafetyPolicy.ratingOnly(maxMovie: .pg, maxTV: .tvPg, allowUnrated: false)
        let libraries = try await services.library.libraries()
        let library = try XCTUnwrap(libraries.first(where: { $0.sectionId == 3 }))
        XCTAssertTrue(LibraryDiscoveryProjection.usesExtendedRows(for: library))

        let loaded = await LibraryCatalogLoader(services: services).discoverySnapshot(for: library, scope: .extended)
        let snapshot = try XCTUnwrap(loaded)
        let hubs = LibraryDiscoveryProjection.hubs(for: library, snapshot: snapshot, existing: [])

        XCTAssertEqual(hubs.map(\.id), [
            "plinx.discovery.recentlyAdded",
            "plinx.discovery.newest",
            "plinx.discovery.unwatched",
            "plinx.discovery.channel.curious%20builders",
            "plinx.discovery.channel.maker%20corner",
            "plinx.discovery.watchAgain",
            "plinx.discovery.genre.science%20%26%20technology",
        ])
        XCTAssertEqual(hubs.first(where: { $0.id == "plinx.discovery.watchAgain" })?.items.map(\.id),
                       ["friendly-dragons", "backyard-sky", "bread-science"])
        XCTAssertTrue(hubs.allSatisfy(\.canOpenDetail), "Every row offers see all")

        // A server-backed row's page lists the same videos from the same query.
        let newest = try XCTUnwrap(hubs.first(where: { $0.id == "plinx.discovery.newest" }))
        let page = try await services.home.items(in: newest, startIndex: 0, limit: 50)
        XCTAssertEqual(page.items.map(\.id), newest.items.map(\.id))
    }

    /// Every sample library's own recently added row opens its page of everything in it (`Hub.canOpenDetail`: the row
    /// title's View all on iPhone and iPad, the See all card that ends the rail on Apple TV), and that page lists the
    /// row's titles, through the production loader and `SafeMediaServices`, instead of an error. Learning Videos'
    /// Plinx rows are covered by `testLearningVideosGetThePlinxRecommendationRows`.
    func testEveryLibraryRecommendedRowOpensAPageOfItsTitles() async throws {
        defer { DemoFixtureBootstrap.stop() }
        let originalPolicy = ContentSafetyGate.shared.policy
        defer { ContentSafetyGate.shared.policy = originalPolicy }
        let (_, services) = try await startSampleLibrary()
        ContentSafetyGate.shared.policy = SafetyPolicy.ratingOnly(maxMovie: .pg, maxTV: .tvPg, allowUnrated: false)
        let libraries = try await services.library.libraries()

        var openedRowIDs: [String] = []
        for library in libraries {
            let hubs = try await services.library.recommended(in: library, mergesNextUp: false)
            for hub in hubs where hub.hasItems {
                XCTAssertTrue(hub.canOpenDetail, "\(library.title): \(hub.id)")
                let page = try await services.home.items(in: hub, startIndex: 0, limit: 50)
                XCTAssertEqual(page.items.map(\.id), hub.items.map(\.id), "\(library.title): \(hub.id)")
                openedRowIDs.append(hub.id)
            }
        }
        XCTAssertTrue(openedRowIDs.contains("movie.recentlyadded.1"), "Family Movies' recently added row: \(openedRowIDs)")
        XCTAssertTrue(openedRowIDs.contains("tv.recentlyadded.2"), "Family TV's recently added row: \(openedRowIDs)")
    }

    /// No row a sample library's server sends for its Recommended tab repeats the tab's name. The tab's chip already
    /// reads it, so a row with the same title reads twice on Apple TV and twice to VoiceOver on iPhone and iPad.
    /// Learning Videos sends none; its tab shows Plinx's own rows (`testLearningVideosGetThePlinxRecommendationRows`).
    func testNoLibraryRecommendedRowRepeatsTheTabName() async throws {
        defer { DemoFixtureBootstrap.stop() }
        let originalPolicy = ContentSafetyGate.shared.policy
        defer { ContentSafetyGate.shared.policy = originalPolicy }
        let (_, services) = try await startSampleLibrary()
        ContentSafetyGate.shared.policy = SafetyPolicy.ratingOnly(maxMovie: .pg, maxTV: .tvPg, allowUnrated: false)
        let libraries = try await services.library.libraries()
        let tabNames = ["Recommended", LibraryDetailTab.recommended.title]

        var rowTitles: [String] = []
        for library in libraries {
            let hubs = try await services.library.recommended(in: library, mergesNextUp: false)
            for hub in hubs {
                rowTitles.append(hub.title)
                for tabName in tabNames {
                    XCTAssertNotEqual(hub.title.lowercased(), tabName.lowercased(), "\(library.title): \(hub.id)")
                }
            }
        }
        XCTAssertFalse(rowTitles.isEmpty, "The sample libraries should have recommended rows to check")
    }

    func testDiscoveryListsNeverReturnABlockedTitle() async throws {
        defer { DemoFixtureBootstrap.stop() }
        let originalPolicy = ContentSafetyGate.shared.policy
        defer { ContentSafetyGate.shared.policy = originalPolicy }
        let (_, services) = try await startSampleLibrary()
        let libraries = try await services.library.libraries()
        let loader = LibraryCatalogLoader(services: services)
        ContentSafetyGate.shared.policy = SafetyPolicy.ratingOnly(maxMovie: .g, maxTV: .tvY, allowUnrated: false)

        let expected: [Int: Set<String>] = [
            3: ["tiny-garden", "friendly-dragons", "bird-feeder", "bread-science"],
            4: ["rating-movie-g"],
        ]
        for (sectionID, allowed) in expected {
            let library = try XCTUnwrap(libraries.first(where: { $0.sectionId == sectionID }))
            for scope in [LibraryDiscoveryScope.extended, .recentOnly] {
                let loaded = await loader.discoverySnapshot(for: library, scope: scope)
                let snapshot = try XCTUnwrap(loaded, "Section \(sectionID), \(scope)")
                let lists = [snapshot.recent, snapshot.newest, snapshot.unwatched].compactMap { $0 }
                XCTAssertFalse(lists.isEmpty, "Section \(sectionID), \(scope)")
                for list in lists {
                    XCTAssertTrue(Set(list.map(\.id)).isSubset(of: allowed), "Section \(sectionID), \(scope): \(list.map(\.id))")
                }
            }
        }
    }

    /// A row Plinx assembled itself has no key. Its page lists the row's items through the real Plex adapter and
    /// `SafeHomeService`, checked against the current policy, instead of paging the server root.
    func testKeylessRowPagesItsOwnItemsUnderTheCurrentPolicy() async throws {
        defer { DemoFixtureBootstrap.stop() }
        let originalPolicy = ContentSafetyGate.shared.policy
        defer { ContentSafetyGate.shared.policy = originalPolicy }
        let (_, services) = try await startSampleLibrary()
        let server = DemoFixtureBootstrap.server
        let items = [("tiny-garden", "G"), ("bridge-basics", "PG"), ("rating-movie-r", "R")].map { id, rating in
            MediaDisplayItem.playable(MediaItem.make(id: id, server: server, title: id, contentRating: rating))
        }
        let row = Hub(
            id: "plinx.discovery.watchAgain", key: "", hubKey: nil, title: "Watch Again",
            size: items.count, more: false, items: items, server: server
        )
        XCTAssertTrue(row.canOpenDetail)

        ContentSafetyGate.shared.policy = SafetyPolicy.ratingOnly(maxMovie: .pg, maxTV: .tvPg, allowUnrated: false)
        let permissive = try await services.home.items(in: row, startIndex: 0, limit: 50)
        XCTAssertEqual(permissive.items.map(\.id), ["tiny-garden", "bridge-basics"])

        ContentSafetyGate.shared.policy = SafetyPolicy.ratingOnly(maxMovie: .g, maxTV: .tvY, allowUnrated: false)
        let strict = try await services.home.items(in: row, startIndex: 0, limit: 50)
        XCTAssertEqual(strict.items.map(\.id), ["tiny-garden"], "A stricter policy applies to an open page at once")
    }

    func testTVRatingExamplesPropagateToSeasonsEpisodesAndPlaybackAuthorization() throws {
        for (key, rating) in [("tvy", "TV-Y"), ("tvy7", "TV-Y7"), ("tvg", "TV-G"), ("tvpg", "TV-PG"), ("tv14", "TV-14"), ("tvma", "TV-MA"), ("unrated", "")] {
            let showID = "rating-tv-\(key)"
            for id in [showID, "\(showID)-season-1", "\(showID)-season-1-e-1"] {
                let request = URLRequest(url: URL(string: "\(demoBaseURL)/library/metadata/\(id)")!)
                let result = DemoFixtureCatalog.response(for: request)
                let response = try JSONDecoder().decode(PlexItemMediaContainer.self, from: result.data)
                let item = try XCTUnwrap(response.mediaContainer.metadata?.first)
                XCTAssertEqual(item.contentRating ?? "", rating)
                XCTAssertEqual(item.librarySectionID, 5)
                let gate = ContentSafetyGate(policy: .ratingOnly(maxMovie: .r, maxTV: .tvPg, allowUnrated: false))
                XCTAssertEqual(gate.isAllowed(MediaItem(plexItem: item)), !["tv14", "tvma", "unrated"].contains(key))
            }
            let episodesRequest = URLRequest(url: URL(string: "\(demoBaseURL)/library/metadata/\(showID)/grandchildren")!)
            let episodes = try JSONDecoder().decode(PlexItemMediaContainer.self, from: DemoFixtureCatalog.response(for: episodesRequest).data)
            XCTAssertEqual(episodes.mediaContainer.metadata?.count, 4)
        }
        let raw = URLRequest(url: URL(string: "\(demoBaseURL)/library/metadata/rating-movie-unrated")!)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: DemoFixtureCatalog.response(for: raw).data) as? [String: Any])
        let container = try XCTUnwrap(object["MediaContainer"] as? [String: Any])
        let items = try XCTUnwrap(container["Metadata"] as? [[String: Any]])
        XCTAssertNil(items.first?["contentRating"], "Unrated samples must exercise missing rating metadata")
    }

    func testProductionDownloadCompletesAndRemainsPlayableWithoutServer() async throws {
        defer { DemoFixtureBootstrap.stop() }
        // Downloads are prepared through `SafeMediaServices`, which follows the shared gate; restore the app's policy.
        let originalPolicy = ContentSafetyGate.shared.policy
        defer { ContentSafetyGate.shared.policy = originalPolicy }
        let policy = SafetyPolicy.ratingOnly(maxMovie: .pg, maxTV: .tvPg, allowUnrated: false)
        ContentSafetyGate.shared.policy = policy
        let (session, services) = try await startSampleLibrary()
        let manager = try XCTUnwrap(DownloadManager.shared)
        let owner = services.owner
        let gate = ContentSafetyGate(policy: policy)
        let personalOwner = MediaOwner(server: ServerIdentity(provider: .plex, id: "personal-server"), userID: "parent")
        var downloaded: [(DownloadItem, URL)] = []
        for itemID in ["hidden-gardens", "space-camp-season-1-e-2"] {
            // The sample server has no transcoder, so downloads keep the original file.
            let ids = await manager.enqueueItem(itemID: itemID, quality: .original, services: services)
            let id = try XCTUnwrap(ids.first, manager.lastErrorMessage ?? "Download was not created")
            for _ in 0..<200 {
                if manager.items.first(where: { $0.id == id })?.status == .completed { break }
                try await Task.sleep(for: .milliseconds(100))
            }
            let item = try XCTUnwrap(manager.items.first(where: { $0.id == id }))
            XCTAssertEqual(item.status, .completed, item.errorMessage ?? "Download did not finish")
            let file = try XCTUnwrap(manager.localVideoURL(for: item))
            XCTAssertEqual(try Data(contentsOf: file), DemoSampleMedia.data)
            // Owned by the sample profile's server user, and only that owner may use it.
            XCTAssertEqual(item.ownerID, owner.id)
            XCTAssertEqual(DownloadAccessPolicy(activeOwnerIDs: [owner.id], gate: gate).decision(for: item), .allowed)
            XCTAssertEqual(DownloadAccessPolicy(activeOwnerIDs: [personalOwner.id], gate: gate).decision(for: item), .wrongOwner)
            downloaded.append((item, file))
        }
        // Ending the sample library removes its account and services; it never leaves a session behind.
        DemoFixtureBootstrap.stop()
        XCTAssertFalse(DemoFixtureBootstrap.isActive)
        XCTAssertNil(session.registry.services(for: DemoFixtureBootstrap.server))
        XCTAssertNil(session.activeProfile)
        XCTAssertTrue(session.accounts.isEmpty)
        XCTAssertEqual(session.status, .needsAccount)
        for (item, file) in downloaded {
            let duration = try await AVURLAsset(url: file).load(.duration)
            XCTAssertEqual(duration.seconds, 90, accuracy: 0.1)
            await manager.delete(item)
        }
    }

    func testYoutarrSampleSupportsCatalogAndRequestLifecycleOverHTTP() async throws {
        let baseURL = try await DemoMediaServer.shared.start()
        defer { DemoMediaServer.shared.stop() }
        DemoYoutarrCatalog.reset()
        let client = YoutarrClient(configuration: try YoutarrConfiguration(baseURL: baseURL, apiKey: "sample"))
        let capabilities = try await client.capabilities()
        XCTAssertTrue(capabilities.features.catalog)
        let channels = try await client.channels()
        XCTAssertFalse(channels.data.isEmpty)
        let videos = try await client.catalogVideos()
        let video = try XCTUnwrap(videos.data.first)
        let detail = try await client.videoDetail(youtubeID: video.youtubeId)
        XCTAssertEqual(detail.youtubeId, video.youtubeId)
        let channelID = try XCTUnwrap(video.channelDatabaseId)
        let created = try await client.requestVideo(youtubeID: video.youtubeId, channelID: channelID)
        XCTAssertEqual(created.outcome, .created)
        let duplicate = try await client.requestVideo(youtubeID: video.youtubeId, channelID: channelID)
        XCTAssertEqual(duplicate.outcome, .duplicate)
        let requests = try await client.requests()
        XCTAssertEqual(requests.data.count, 1)
        XCTAssertEqual(requests.data.first?.videoYoutubeID, video.youtubeId)
        XCTAssertEqual(requests.data.first?.status, .pending)
    }

    /// iOS reclaims a suspended app's listening socket. The sample session keeps the server's first address, so the
    /// server must answer there again once the app returns to the foreground.
    func testSampleServerReopensAtTheSameAddressAfterItsListenerIsReclaimed() async throws {
        let baseURL = try await DemoMediaServer.shared.start()
        defer { DemoMediaServer.shared.stop() }
        let session = URLSession(configuration: .ephemeral)
        let root = baseURL.appendingPathComponent("/")

        let (_, before) = try await session.data(from: root)
        XCTAssertEqual((before as? HTTPURLResponse)?.statusCode, 200)

        await DemoMediaServer.shared.simulateReclaimedListenerForTesting()
        let isListeningWhileReclaimed = await DemoMediaServer.shared.isListeningForTesting()
        XCTAssertFalse(isListeningWhileReclaimed)
        do {
            _ = try await session.data(from: root)
            XCTFail("A reclaimed listener must not answer")
        } catch {}

        DemoMediaServer.shared.resume()
        var isListening = false
        for _ in 0..<50 {
            isListening = await DemoMediaServer.shared.isListeningForTesting()
            if isListening { break }
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertTrue(isListening)
        let restartedURL = try await DemoMediaServer.shared.start()
        XCTAssertEqual(restartedURL, baseURL)
        let (_, after) = try await session.data(from: root)
        XCTAssertEqual((after as? HTTPURLResponse)?.statusCode, 200)
    }

    func testDemoPreferencesAndPINAreIsolatedFromFamilySettings() {
        let personalMovieRating = UserDefaults.standard.object(forKey: "plinx.maxMovieRating") as? String
        DemoPreferences.reset()
        XCTAssertEqual(DemoPreferences.defaults.string(forKey: "plinx.maxMovieRating"), "PG")
        XCTAssertEqual(DemoPreferences.parentalAccess.unlock(withPIN: "2468"), .allowed)
        DemoPreferences.defaults.set("R", forKey: "plinx.maxMovieRating")
        XCTAssertEqual(UserDefaults.standard.object(forKey: "plinx.maxMovieRating") as? String, personalMovieRating)
        DemoPreferences.reset()
        XCTAssertEqual(DemoPreferences.defaults.string(forKey: "plinx.maxMovieRating"), "PG")
    }

    func testProductionEnginePlaysAndSeeksBundledHTTPMedia() async throws {
        let baseURL = try await DemoMediaServer.shared.start()
        defer { DemoMediaServer.shared.stop() }
        let controller = PlayerController()
        defer { controller.stop() }
        controller.load(
            url: baseURL.appendingPathComponent("video/hidden-gardens.mp4"),
            startPosition: nil,
            preferredAudioTrackID: nil,
            losslessAudio: false,
            spatialAudioLayout: nil,
            styledASSSubtitles: false,
            mediaIdentifier: "hidden-gardens",
            providerStreamIDsByFFIndex: [:],
            externalSubtitles: []
        )
        for _ in 0..<150 {
            if controller.position > 1 || controller.errorMessage != nil { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertNil(controller.errorMessage)
        XCTAssertGreaterThan(controller.position, 1, "The real playback engine must advance")
        controller.seek(to: 45)
        for _ in 0..<100 {
            if controller.position >= 44 { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertGreaterThanOrEqual(controller.position, 44)
        controller.setMaximumVolume(0.2)
        XCTAssertEqual(controller.maximumVolume, 0.2, accuracy: 0.001)
        controller.pause()
        for _ in 0..<30 {
            if controller.isPaused { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertTrue(controller.isPaused)
    }

    // MARK: - Helpers

    private func mediaContainer(at pathAndQuery: String) throws -> [String: Any] {
        let request = URLRequest(url: try XCTUnwrap(URL(string: demoBaseURL + pathAndQuery)))
        let response = DemoFixtureCatalog.response(for: request)
        XCTAssertEqual(response.statusCode, 200)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: response.data) as? [String: Any])
        return try XCTUnwrap(object["MediaContainer"] as? [String: Any])
    }

    private func metadata(at pathAndQuery: String) throws -> [[String: Any]] {
        try XCTUnwrap(try mediaContainer(at: pathAndQuery)["Metadata"] as? [[String: Any]])
    }

    /// A `SessionManager` on stores of its own: a throwaway defaults suite and an in-memory secret store. The sample
    /// account never reaches the Keychain or the family's preferences, and the sample library's first-launch condition
    /// (no account yet) holds whatever the simulator has stored.
    private func makeIsolatedSession(accounts: [(MediaAccount, String)] = []) throws -> SessionManager {
        let suite = "PlinxDemoFixtureTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: suite) }
        let accountStore = AccountStore(userDefaults: defaults, secureStore: DemoFixtureTestSecureStore())
        for (account, token) in accounts {
            try accountStore.save(account, token: token)
        }
        let settings = SettingsManager(userDefaults: defaults)
        return SessionManager(
            settingsManager: settings,
            favoritesStore: FavoritesStore(userDefaults: defaults),
            trackSelectionCoordinator: TrackSelectionCoordinator(
                store: TrackSelectionStore(userDefaults: defaults),
                settingsManager: settings
            ),
            versionSelectionStore: MediaVersionSelectionStore(userDefaults: defaults),
            accountStore: accountStore,
            profileStore: ProfileStore(userDefaults: defaults)
        )
    }

    /// Stores a Plex account the way `SessionManager.addPlexAccount` does after a plex.tv sign-in, for an account
    /// with a single Home user and no server.
    private func addServerlessPlexAccount(
        to session: SessionManager
    ) throws -> (addition: SessionManager.PlexAccountAddition, id: String, uuid: String, token: String) {
        let uuid = "serverless-\(UUID().uuidString)"
        let token = "serverless-token"
        let account = MediaAccount.plex(PlexAccount(id: uuid, displayName: "New Account"))
        let owner = PlexHomeUser(
            id: 1, uuid: uuid, title: "New Account", username: nil, email: nil, friendlyName: nil, thumb: nil,
            protected: false, pin: nil
        )
        try session.accountStore.save(account, token: token)
        session.accountStore.setHomeToken(token, accountID: account.id, userUUID: uuid)
        session.profileStore.updatePlexHomeUsers([owner], accountID: account.id)
        return (
            SessionManager.PlexAccountAddition(account: account, homeUsers: [owner], ownerUUID: uuid, wasAlreadyAdded: false),
            account.id,
            uuid,
            token
        )
    }

    private func waitForHydration(of session: SessionManager) async throws {
        var attempts = 0
        while session.status == .hydrating, attempts < 100 {
            attempts += 1
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertNotEqual(session.status, .hydrating, "Session did not finish hydrating")
    }

    /// Starts the sample library on an isolated session through the production bootstrap, `ServerRegistry` and
    /// `SafeMediaServices`, and returns the session with the sample server's services. Callers stop it.
    private func startSampleLibrary() async throws -> (SessionManager, MediaServices) {
        let session = try makeIsolatedSession()
        try await waitForHydration(of: session)
        XCTAssertEqual(session.status, .needsAccount)
        await DemoFixtureBootstrap.start(sessionManager: session)
        XCTAssertEqual(session.status, .ready)
        XCTAssertTrue(DemoFixtureBootstrap.isDemoSession(session))
        let services = try XCTUnwrap(session.registry.services(for: DemoFixtureBootstrap.server))
        return (session, services)
    }
}

/// Secrets of an isolated test session; nothing reaches the Keychain.
private final class DemoFixtureTestSecureStore: SecureStore {
    private var values: [String: String] = [:]

    func string(forKey key: String) throws -> String? {
        values[key]
    }

    func setString(_ value: String, forKey key: String) throws {
        values[key] = value
    }

    func deleteValue(forKey key: String) throws {
        values[key] = nil
    }
}
