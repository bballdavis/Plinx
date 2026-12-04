import XCTest

/// The Search tab's unified search (docs/product/seerr-discover.md, step 6), against the sample library, its Youtarr
/// catalog and the Debug Seerr fixture (`SeerrUITestFixture`). The app runs its real code: the library through the
/// safety boundary, Seerr through the profile's own safe catalog, Youtarr through its catalog policy.
///
/// "garden" finds, in the library, Hidden Gardens and Make a Tiny Garden; in Seerr, Comet Garden (G), Hidden Gardens
/// (G, which the library has under the same TMDB ID) and Garden Heist (R); in Youtarr, the Make a Tiny Garden video.
/// Search must show Hidden Gardens under Watch Now only, Comet Garden under Ask a Grown-Up, never Garden Heist, and the
/// video under Youtarr. With the kid flow off, nothing from Seerr shows.
final class UnifiedSearchUITests: XCTestCase {
    private enum Fixture {
        static let query = "garden"
        static let libraryTitle = "search.watchNow.hidden-gardens"
        static let askTitle = "discover.seerr.movie.104"
        static let inLibrarySeerrTitle = "discover.seerr.movie.105"
        static let blockedSeerrTitle = "discover.seerr.movie.204"
        static let video = "youtarr.explore.video.demo0000003"
    }

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    private func launch(kidRequests: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        // The Debug preview switch is off for this launch, whatever an earlier run saved.
        app.launchArguments += ["-plinx.debug.seerrKidRequestsPreview", "NO"]
        app.launchEnvironment["PLINX_UI_TEST_MODE"] = "demo"
        app.launchEnvironment["PLINX_UI_TEST_SEERR"] = "fixture"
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

    private func search(_ app: XCUIApplication, waitingFor identifier: String) {
        let searchButton = app.buttons["home.header.search"]
        XCTAssertTrue(searchButton.waitForExistence(timeout: 15), "Home offers search")
        searchButton.tap()
        let field = element(app, "search.field")
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText(Fixture.query + "\n")
        XCTAssertTrue(element(app, identifier).waitForExistence(timeout: 20), "\(identifier) should show")
    }

    // MARK: - On

    func test_kidFlowOn_searchShowsWatchNowAskAndVideos() {
        let app = launch(kidRequests: true)
        // Seerr signs in when the profile activates; the sections fill as each source answers.
        search(app, waitingFor: "search.section.ask")

        XCTAssertTrue(element(app, "search.section.watchNow").exists, "The library comes first")
        XCTAssertTrue(element(app, Fixture.libraryTitle).waitForExistence(timeout: 10))
        XCTAssertTrue(element(app, Fixture.askTitle).waitForExistence(timeout: 10), "Comet Garden can be asked for")
        XCTAssertTrue(element(app, Fixture.askTitle).label.contains("Ask"), element(app, Fixture.askTitle).label)
        XCTAssertTrue(element(app, "search.section.videos").waitForExistence(timeout: 20), "Youtarr's videos show")
        XCTAssertTrue(element(app, Fixture.video).exists)
        XCTAssertFalse(
            element(app, Fixture.inLibrarySeerrTitle).exists,
            "A title the library has shows under Watch now only"
        )
        XCTAssertFalse(element(app, Fixture.blockedSeerrTitle).exists, "An R title never reaches a child")

        // The sections keep their order: Watch Now, Ask a Grown-Up, Youtarr.
        let watchNow = element(app, "search.section.watchNow").frame
        let ask = element(app, "search.section.ask").frame
        let videos = element(app, "search.section.videos").frame
        XCTAssertLessThan(watchNow.minY, ask.minY)
        XCTAssertLessThan(ask.minY, videos.minY)
        attach(app, "unified-search")

        // A Seerr title opens its kid title page on the Search tab.
        element(app, Fixture.askTitle).tap()
        XCTAssertTrue(element(app, "seerr.title.screen").waitForExistence(timeout: 15))
        XCTAssertTrue(element(app, "seerr.title.ask").waitForExistence(timeout: 15), "The page offers Ask a grown-up")
        XCTAssertEqual(app.links.count, 0, "The kid title page has no link")
        attach(app, "unified-search-title")
        element(app, "seerr.title.back").tap()
        XCTAssertTrue(element(app, Fixture.askTitle).waitForExistence(timeout: 10), "Back returns to the results")
    }

    // MARK: - Off

    func test_kidFlowOff_searchShowsNothingFromSeerr() {
        let app = launch(kidRequests: false)
        search(app, waitingFor: "search.section.videos")

        XCTAssertTrue(element(app, "search.section.watchNow").exists)
        XCTAssertTrue(element(app, Fixture.libraryTitle).exists)
        XCTAssertTrue(element(app, Fixture.video).exists)
        // Give a Seerr search, if anything started one, time to land.
        XCTAssertFalse(element(app, "search.section.ask").waitForExistence(timeout: 5), "No Seerr section")
        let seerrElements = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "discover.seerr."))
        XCTAssertEqual(seerrElements.count, 0)
        attach(app, "unified-search-seerr-off")
    }

    // MARK: - Keyboard

    /// iPhone and iPad keep every tab mounted, so the search field must give up its focus when Search leaves the
    /// screen: the keyboard never stays up over Discover or My asks, nor over a page opened from the results.
    func test_leavingSearchPutsTheKeyboardAway() throws {
        let app = launch(kidRequests: false)
        let keyboard = app.keyboards.firstMatch

        let field = openSearchAndType(app)
        guard keyboard.waitForExistence(timeout: 5) else {
            throw XCTSkip("The simulator shows no software keyboard (a hardware keyboard is connected)")
        }
        XCTAssertTrue(field.exists)

        let discover = app.buttons["main.tab.discover"]
        XCTAssertTrue(discover.waitForExistence(timeout: 10), "The sample library shows Discover")
        discover.tap()
        XCTAssertTrue(element(app, "youtarr.explore.screen").waitForExistence(timeout: 15))
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 5), "The keyboard must not stay up over Discover")
        attach(app, "search-keyboard-discover")

        let myAsks = app.buttons["youtarr.explore.myRequests"]
        XCTAssertTrue(myAsks.waitForExistence(timeout: 15), "Discover offers My asks")
        myAsks.tap()
        XCTAssertTrue(element(app, "asks.screen").waitForExistence(timeout: 15))
        XCTAssertFalse(keyboard.exists, "The keyboard must not come back over My asks")

        // A page opened from the results (a route on Search's own stack) puts the keyboard away too.
        let home = app.buttons["main.tab.home"]
        XCTAssertTrue(home.waitForExistence(timeout: 10))
        home.tap()
        openSearchAndType(app)
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
        let result = element(app, Fixture.libraryTitle)
        XCTAssertTrue(result.waitForExistence(timeout: 20), "Typing searches live")
        result.press(forDuration: 0.8)
        let details = app.buttons["quickAction.option.go-details"]
        XCTAssertTrue(details.waitForExistence(timeout: 10), "The result's quick actions open")
        details.tap()
        XCTAssertTrue(element(app, "media.detail.screen").waitForExistence(timeout: 20))
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 5), "The keyboard must not stay up over the title page")
    }

    /// Opens Search from Home's header, focuses the field and types the query without submitting it, so the keyboard
    /// stays up.
    @discardableResult
    private func openSearchAndType(_ app: XCUIApplication) -> XCUIElement {
        let searchButton = app.buttons["home.header.search"]
        XCTAssertTrue(searchButton.waitForExistence(timeout: 15), "Home offers search")
        searchButton.tap()
        let field = element(app, "search.field")
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        if let current = field.value as? String, current == Fixture.query {
            return field
        }
        field.typeText(Fixture.query)
        return field
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
