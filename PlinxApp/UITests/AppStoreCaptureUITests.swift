import XCTest

/// Walks the sample library and attaches one screenshot per App Store screen. `scripts/capture_demo_screenshots.sh`
/// runs this on each simulator and exports the attachments; it is not a behavior test, so a screen that cannot be
/// reached records a failure and the walk goes on to the next one.
///
/// The launch is the sample library with the Debug Seerr fixture and the kid request flow, so Discover shows movies,
/// shows and videos. Each capture's name is its file name. A capture can name the control its screen is about; where
/// that control sits is attached beside the image as `<name>.highlight`, for the caption frames to enlarge.
final class AppStoreCaptureUITests: XCTestCase {
    private let samplePIN = "2468"

    override func setUp() {
        super.setUp()
        continueAfterFailure = true
        // iPad screenshots are landscape; phones, and the iPhone Duo in either posture, keep the way they are held.
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .landscapeLeft
        }
    }

    /// The sample library on Home, or `nil` after recording why it did not open.
    private func launch() -> XCUIApplication? {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchArguments += ["-plinx.debug.seerrKidRequestsPreview", "NO"]
        app.launchEnvironment["PLINX_UI_TEST_MODE"] = "demo"
        app.launchEnvironment["PLINX_UI_TEST_SEERR"] = "fixture"
        app.launchEnvironment["PLINX_SEERR_KID_REQUESTS"] = "1"
        // The rating-test libraries are for reviewers; a store screenshot shows a family's own three.
        app.launchEnvironment["PLINX_UI_TEST_DEMO_LIBRARIES"] = "family"
        app.launch()
        guard element("home.hub.moviesAndTV", in: app).waitForExistence(timeout: 40) else {
            capture("launch-failure")
            XCTFail("The sample library should open Home")
            return nil
        }
        settle(3)
        return app
    }

    func test_capture_browse() {
        guard let app = launch() else { return }
        capture("home")

        // Moonbound, the sample film: its page shows every kind of rating mark. The open movies are real films and
        // carry no scores.
        captureDetail(of: "Moonbound", as: "movie", in: app)
        captureDetail(of: "Space Camp", as: "show", in: app)

        tap("main.tab.library", in: app)
        settle(2.5)
        capture("library")

        tap("main.tab.discover", in: app)
        let title = element("discover.seerr.movie.101", in: app)
        if title.waitForExistence(timeout: 30) {
            settle(3)
            capture("discover")

            tap("discover.chip.movies", in: app)
            if element("discover.seerr.grid.popularMovies", in: app).waitForExistence(timeout: 15) {
                settle(2.5)
                capture("discover-movies")
            } else {
                XCTFail("The Movies chip should show the sample Seerr movies")
            }

            if title.waitForExistence(timeout: 10) {
                title.tap()
                if element("seerr.title.ask", in: app).waitForExistence(timeout: 20) {
                    settle(2)
                    capture("discover-title", highlight: [element("seerr.title.ask", in: app)])
                } else {
                    XCTFail("The Seerr title page should offer Ask a grown-up")
                }
                tap("seerr.title.back", in: app)
            } else {
                XCTFail("Discover should list the sample Seerr movie")
            }

            let videos = element("discover.chip.videos", in: app)
            if videos.waitForExistence(timeout: 10) {
                videos.tap()
                settle(2.5)
                capture("discover-videos")
            } else {
                XCTFail("Discover should offer the Videos chip")
            }
        } else {
            XCTFail("Discover should show the sample Seerr movies")
        }
    }

    func test_capture_search() {
        guard let app = launch() else { return }
        captureSearch(for: "garden", in: app)
    }

    func test_capture_settings() {
        guard let app = launch() else { return }
        captureSettings(in: app)
    }

    // MARK: - Screens

    /// Opens a Home card's page through its quick actions, as a long press does, and comes back.
    private func captureDetail(of title: String, as name: String, in app: XCUIApplication) {
        let card = app.buttons.matching(
            NSPredicate(format: "label CONTAINS %@ AND identifier BEGINSWITH %@", title, "home.card.moviesAndTV.")
        ).firstMatch
        let row = app.scrollViews["home.hub.moviesAndTV"].firstMatch
        var sideways = 0
        while !(card.exists && app.frame.contains(card.frame)), row.exists, sideways < 10 {
            let start = row.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.3))
            start.press(forDuration: 0.05, thenDragTo: row.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.3)))
            settle(0.5)
            sideways += 1
        }
        guard card.exists else { return XCTFail("Home should show \(title)") }
        card.press(forDuration: 0.8)
        let details = app.buttons["quickAction.option.go-details"]
        guard details.waitForExistence(timeout: 10) else { return XCTFail("\(title) should offer its details") }
        details.tap()
        if app.buttons["media.detail.play"].waitForExistence(timeout: 20) {
            settle(3)
            capture("detail-\(name)", highlight: [app.buttons["media.detail.play"]])
        } else {
            XCTFail("\(title)'s page should open")
        }
        // The header's button carries the identifier on some layouts and only its "Back" label on others.
        let identified = app.buttons["media.detail.back"]
        let labeled = app.buttons.matching(NSPredicate(format: "label == %@", "Back")).firstMatch
        let back = identified.waitForExistence(timeout: 3) ? identified
            : labeled.exists ? labeled : app.navigationBars.buttons.firstMatch
        if back.exists {
            back.tap()
        } else {
            XCTFail("\(title)'s page should offer a way back")
        }
        _ = app.buttons["home.header.search"].waitForExistence(timeout: 10)
        settle(1.5)
    }

    private func captureSearch(for query: String, in app: XCUIApplication) {
        let button = app.buttons["home.header.search"]
        guard button.waitForExistence(timeout: 15) else { return XCTFail("Home should offer search") }
        button.tap()
        let field = element("search.field", in: app)
        guard field.waitForExistence(timeout: 10) else { return XCTFail("Search should open") }
        field.tap()
        field.typeText(query + "\n")
        settle(5)
        capture("search", highlight: [field])
    }

    /// The parent gate, the parental controls behind it, and the credits in About.
    private func captureSettings(in app: XCUIApplication) {
        let settings = app.buttons["home.header.settings"]
        guard settings.waitForExistence(timeout: 15) else { return XCTFail("Home should offer Settings") }
        settings.tap()
        let pinField = app.secureTextFields["parentalGate.numberEntry"]
        guard pinField.waitForExistence(timeout: 10) else { return XCTFail("The sample library has a parent PIN") }
        settle(1)
        capture("parent-gate")
        pinField.tap()
        pinField.typeText(samplePIN)
        let unlock = app.buttons["parentalGate.unlock"]
        if unlock.exists, unlock.isHittable {
            unlock.tap()
        } else {
            app.buttons["Done"].firstMatch.tap()
        }
        guard element("settings.section.kids.page", in: app).waitForExistence(timeout: 10) else {
            return XCTFail("Settings should open on the kids' section")
        }
        settle(1.5)
        capture("parental-controls", highlight: [
            "settings.rating.movie", "settings.rating.tv", "settings.rating.excludeUnrated",
        ].map { element($0, in: app) })

        let menu = app.buttons["settings.sectionMenu"]
        let sidebarRow = element("settings.section.about", in: app)
        if menu.exists || (!sidebarRow.exists && menu.waitForExistence(timeout: 5)) {
            menu.tap()
            let item = app.buttons["About and legal"]
            if item.waitForExistence(timeout: 5) { item.tap() }
        } else if sidebarRow.waitForExistence(timeout: 5) {
            sidebarRow.tap()
        }
        guard element("settings.section.about.page", in: app).waitForExistence(timeout: 10) else {
            return XCTFail("Settings should open About and legal")
        }
        settle(1)
        capture("settings-about")
        let credits = element("settings.about.sampleCredits", in: app)
        guard credits.waitForExistence(timeout: 5) else { return XCTFail("About should list the sample library credits") }
        credits.tap()
        settle(1.5)
        capture("settings-sample-credits")
    }

    // MARK: - Helpers

    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    private func tap(_ identifier: String, in app: XCUIApplication) {
        let target = app.buttons[identifier].exists ? app.buttons[identifier] : element(identifier, in: app)
        if target.waitForExistence(timeout: 15) {
            target.tap()
        } else {
            XCTFail("\(identifier) should be on screen")
        }
    }

    private func settle(_ seconds: TimeInterval = 1) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    /// The whole display the app is on. An iPhone Duo has two, and `XCUIScreen.main` is the outer one even while
    /// the app is on the open inner display, so the display is chosen by the app window's shape.
    ///
    /// `highlight` is the control, or the controls whose union, the screen is about. Its place is recorded as
    /// fractions of the app window, which hold for the upright image whatever way the display stores it.
    private func capture(_ name: String, highlight: [XCUIElement] = []) {
        let frame = XCUIApplication().windows.firstMatch.frame
        let wanted = frame.height > 0 ? frame.width / frame.height : 0
        let shots = XCUIScreen.screens.map { $0.screenshot() }
        let shot = shots.min { first, second in
            abs(first.image.size.width / first.image.size.height - wanted)
                < abs(second.image.size.width / second.image.size.height - wanted)
        } ?? XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)

        let frames = highlight.filter(\.exists).map(\.frame).filter { !$0.isEmpty }
        guard let first = frames.first, frame.width > 0, frame.height > 0 else { return }
        let area = frames.dropFirst().reduce(first) { $0.union($1) }
        let note = XCTAttachment(string: String(
            format: "{\"x\":%.5f,\"y\":%.5f,\"w\":%.5f,\"h\":%.5f}",
            (area.minX - frame.minX) / frame.width, (area.minY - frame.minY) / frame.height,
            area.width / frame.width, area.height / frame.height
        ))
        note.name = "\(name).highlight"
        note.lifetime = .keepAlways
        add(note)
    }
}
