import XCTest

/// Seerr in Discover for a child (docs/product/seerr-discover.md, step 5), against the Debug Seerr fixture
/// (`SeerrUITestFixture`) served next to the sample library. The app runs its real Seerr code: the demo profile signs
/// in with the parent-made Seerr local user, and every title goes through `SafeSeerrCatalogService`.
///
/// A profile whose Seerr user the permission review refuses sees nothing from Seerr in Discover; so does every profile
/// with the kid flow off, which no build has while `seerrKidRequestsInRelease` is true. With the kid flow on and a Seerr
/// user a child may have, only titles that pass the sample library's PG and TV-PG ceilings show; Ask a grown-up sends one request as the profile's own Seerr user, the card then says
/// Asked, My asks lists it, and the title page has no trailer and no outside link. Runs on iPhone and iPad.
final class SeerrDiscoverUITests: XCTestCase {
    private enum Fixture {
        static let allowedMovie = "discover.seerr.movie.101"
        static let askedByOtherMovie = "discover.seerr.movie.102"
        static let allowedMovies = ["discover.seerr.movie.101", "discover.seerr.movie.102", "discover.seerr.movie.103",
                                    "discover.seerr.movie.104"]
        static let blocked = [
            "discover.seerr.movie.201", // R
            "discover.seerr.movie.202", // NR only
            "discover.seerr.movie.203", // G, but TMDB flags it adult
            "discover.seerr.tv.302", // TV-MA
        ]
        /// The first request the fixture creates, and the seeded request of another family member.
        static let createdRequest = "asks.seerr.100"
        static let otherMembersRequest = "asks.seerr.50"
        static let otherMemberName = "Sample Parent"
    }

    /// The Seerr user the fixture links to the sample profile (`PLINX_UI_TEST_SEERR`).
    private enum SeerrUser: String {
        /// A request-only user, which a child may have.
        case kid = "fixture"
        /// An administrator, which the permission review refuses after the sign-in succeeds.
        case administrator = "fixture-admin"
    }

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    private func launch(kidRequests: Bool, seerrUser: SeerrUser = .kid) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        // The Debug preview switch is off for this launch, whatever an earlier run saved.
        app.launchArguments += ["-plinx.debug.seerrKidRequestsPreview", "NO"]
        app.launchEnvironment["PLINX_UI_TEST_MODE"] = "demo"
        app.launchEnvironment["PLINX_UI_TEST_SEERR"] = seerrUser.rawValue
        if kidRequests {
            app.launchEnvironment["PLINX_SEERR_KID_REQUESTS"] = "1"
        }
        app.launch()
        XCTAssertTrue(
            app.descendants(matching: .any)["home.hub.moviesAndTV"].waitForExistence(timeout: 30),
            "Demo mode should open Home"
        )
        return app
    }

    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    private func openDiscover(_ app: XCUIApplication) {
        let discover = app.buttons["main.tab.discover"]
        XCTAssertTrue(discover.waitForExistence(timeout: 20), "The sample library shows Discover")
        discover.tap()
    }

    // MARK: - Nothing from Seerr

    /// The fixture would list its titles for this profile's Seerr user too, but the user is an administrator: the
    /// permission review refuses it once the sign-in succeeds, so Discover shows nothing from Seerr.
    func test_refusedSeerrUser_discoverShowsNothingFromSeerr() {
        let app = launch(kidRequests: true, seerrUser: .administrator)
        assertDiscoverShowsNothingFromSeerr(app, screenshot: "seerr-refused-discover")
    }

    /// Seerr ships in Release since 2026-11-29 (`seerrKidRequestsInRelease`), so every build has the kid flow on
    /// and the preview switch can no longer turn it off. Skipped while the constant is `true`; it runs again if the
    /// constant goes back to `false`.
    func test_kidFlowOff_discoverShowsNothingFromSeerr() throws {
        try XCTSkipIf(
            PlinxFeatureFlags.seerrKidRequestsInRelease,
            "Seerr is on in every build while seerrKidRequestsInRelease is true"
        )
        let app = launch(kidRequests: false)
        assertDiscoverShowsNothingFromSeerr(app, screenshot: "seerr-off-discover")
    }

    /// Discover is the Youtarr page alone: no chips and nothing from Seerr.
    private func assertDiscoverShowsNothingFromSeerr(_ app: XCUIApplication, screenshot: String) {
        openDiscover(app)
        XCTAssertTrue(element(app, "youtarr.explore.screen").waitForExistence(timeout: 15))
        // Give a Seerr sign-in, if anything started one, time to land.
        XCTAssertFalse(element(app, "discover.chip.all").waitForExistence(timeout: 10), "No chips without Seerr")
        for identifier in Fixture.allowedMovies + Fixture.blocked {
            XCTAssertFalse(element(app, identifier).exists, "\(identifier) must not show without Seerr")
        }
        let seerrElements = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "discover.seerr."))
        XCTAssertEqual(seerrElements.count, 0)
        attach(app, screenshot)
    }

    // MARK: - On

    func test_kidFlowOn_showsOnlyAllowedTitlesAndAsksAsTheProfile() {
        let app = launch(kidRequests: true)
        openDiscover(app)

        let all = element(app, "discover.chip.all")
        XCTAssertTrue(all.waitForExistence(timeout: 20), "Seerr adds the chips")
        for chip in ["discover.chip.movies", "discover.chip.shows", "discover.chip.videos"] {
            XCTAssertTrue(element(app, chip).exists, chip)
        }
        XCTAssertTrue(element(app, Fixture.allowedMovie).waitForExistence(timeout: 20), "The allowed title shows")
        for identifier in Fixture.blocked {
            XCTAssertFalse(element(app, identifier).exists, "\(identifier) must never reach Discover")
        }
        attach(app, "seerr-discover-all")

        element(app, "discover.chip.movies").tap()
        XCTAssertTrue(element(app, "discover.seerr.grid.popularMovies").waitForExistence(timeout: 15))
        for identifier in Fixture.allowedMovies {
            XCTAssertTrue(element(app, identifier).waitForExistence(timeout: 10), identifier)
        }
        for identifier in Fixture.blocked {
            XCTAssertFalse(element(app, identifier).exists, "\(identifier) must never reach Discover")
        }
        attach(app, "seerr-discover-movies")

        // Someone else's request reads Asked, and the title page never says who asked.
        XCTAssertTrue(element(app, Fixture.askedByOtherMovie).label.contains("Asked"))
        element(app, Fixture.askedByOtherMovie).tap()
        XCTAssertTrue(element(app, "seerr.title.othersAsked").waitForExistence(timeout: 15))
        XCTAssertFalse(app.staticTexts[Fixture.otherMemberName].exists)
        XCTAssertFalse(element(app, "seerr.title.ask").exists)
        element(app, "seerr.title.back").tap()

        // The allowed title: no trailer, no outside link, only Ask a grown-up.
        let card = element(app, Fixture.allowedMovie)
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        XCTAssertTrue(card.label.contains("Ask"))
        card.tap()
        XCTAssertTrue(element(app, "seerr.title.screen").waitForExistence(timeout: 15))
        let ask = element(app, "seerr.title.ask")
        XCTAssertTrue(ask.waitForExistence(timeout: 15), "The title page offers Ask a grown-up")
        XCTAssertEqual(app.links.count, 0, "The kid title page has no link")
        let trailers = app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier CONTAINS[c] %@ OR label CONTAINS[c] %@",
            "trailer",
            "trailer"
        ))
        XCTAssertEqual(trailers.count, 0, "The kid title page has no trailer")
        attach(app, "seerr-title")

        ask.tap()
        let confirm = app.alerts.buttons["Yes, ask"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Asking is confirmed once")
        confirm.tap()
        let thanks = app.alerts.buttons["OK"].firstMatch
        XCTAssertTrue(thanks.waitForExistence(timeout: 15), "A thank-you follows the request")
        thanks.tap()
        XCTAssertTrue(element(app, "seerr.title.waiting").waitForExistence(timeout: 10))
        XCTAssertTrue(element(app, "seerr.title.neverMind").exists, "The child may cancel their own request")
        XCTAssertFalse(element(app, "seerr.title.ask").exists)
        attach(app, "seerr-title-asked")

        element(app, "seerr.title.back").tap()
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        XCTAssertTrue(card.label.contains("Asked"), "The card shows Asked: \(card.label)")

        // My asks lists the child's own request, attributed to the profile's Seerr user, and nobody else's.
        let myAsks = element(app, "discover.myAsks")
        XCTAssertTrue(myAsks.waitForExistence(timeout: 10))
        myAsks.tap()
        XCTAssertTrue(element(app, "asks.screen").waitForExistence(timeout: 15))
        XCTAssertTrue(element(app, Fixture.createdRequest).waitForExistence(timeout: 20), "My asks lists the request")
        XCTAssertTrue(element(app, Fixture.createdRequest).label.contains("Lantern Valley"))
        XCTAssertTrue(element(app, "asks.group.waiting").exists)
        XCTAssertFalse(element(app, Fixture.otherMembersRequest).exists, "Another member's request is not listed")
        attach(app, "seerr-my-asks")
    }

    // MARK: - Rail titles

    /// A rail's title and its chevron are one button that opens everything in the rail: a Seerr row's paged grid, every
    /// Youtarr video (New Videos, and All Videos, a rail under All) and every channel (Browse Channels).
    func test_kidFlowOn_railTitlesOpenTheirPages() {
        let app = launch(kidRequests: true)
        openDiscover(app)
        XCTAssertTrue(element(app, "discover.chip.all").waitForExistence(timeout: 20))
        XCTAssertEqual(element(app, "discover.chip.videos").label, "Youtarr", "The videos chip is named for its source")

        let popularMovies = app.buttons["discover.seerr.row.popularMovies.seeAll"]
        XCTAssertTrue(popularMovies.waitForExistence(timeout: 20), "Popular Movies' title is a button")
        XCTAssertEqual(popularMovies.label, "Popular Movies")
        popularMovies.tap()
        XCTAssertTrue(element(app, "discover.seerr.grid.popularMovies").waitForExistence(timeout: 15))
        attach(app, "rail-page-popular-movies")
        element(app, "seerr.row.back").tap()

        let newVideos = app.buttons["youtarr.explore.newVideos.seeAll"]
        XCTAssertTrue(newVideos.waitForExistence(timeout: 15), "New Videos' title is a button")
        newVideos.tap()
        XCTAssertTrue(element(app, "youtarr.videos.grid").waitForExistence(timeout: 20), "It opens every video")
        attach(app, "rail-page-all-videos")
        element(app, "youtarr.videos.back").tap()

        let channels = app.buttons["youtarr.explore.channels.seeAll"]
        for _ in 0..<6 where !(channels.exists && channels.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(channels.isHittable, "Browse Channels' title is a button")
        channels.tap()
        XCTAssertTrue(element(app, "youtarr.channels.grid").waitForExistence(timeout: 20), "It opens every channel")
        attach(app, "rail-page-channels")
        element(app, "youtarr.channels.back").tap()

        // Under All, All Videos is a rail, not the grid of every video.
        let allVideos = app.buttons["youtarr.explore.allVideos.seeAll"]
        for _ in 0..<8 where !(allVideos.exists && allVideos.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(allVideos.isHittable, "All Videos' title is a button")
        attach(app, "rail-all-videos")
        allVideos.tap()
        XCTAssertTrue(element(app, "youtarr.videos.grid").waitForExistence(timeout: 20), "It opens every video")
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
