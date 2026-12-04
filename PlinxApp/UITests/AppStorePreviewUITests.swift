import XCTest

/// Uses the sample library the way a family would, for the demo video: each test is one beat of the video, a few
/// seconds of continuous use. A beat does one thing at the pace a person would, because the video plays it at the
/// speed it was recorded: one slow glide along a row, or one tap and what it opens. No beat drags a page up or
/// down: the sample library's pages fit the screen, so a drag only stretches them and lets them spring back.
/// Words are typed on the on-screen keyboard, a key at a time, so the keyboard stays up as it would in a hand. `scripts/record_demo_video.sh` records the simulator while each test runs, one
/// recording a test, and `scripts/release/render_demo_video.mjs` cuts the beats at the marks they print
/// (`PREVIEW_MARK <name> <seconds since 1970>`).
///
/// A beat's test first gets to where the beat starts, then goes to the Home Screen and back, marks the beat's
/// start, moves, marks its end and goes to the Home Screen again. The two trips are how a recording is lined up
/// with the marks: the recorder's clock is not the wall clock (it runs slow while the screen is busy), so the
/// script finds the two moments the Home Screen appears and places the marks between them. These are not behavior
/// tests: a step that cannot be reached records a failure and the beat ends.
///
/// The launch is the one the screenshot captures use, with animations left on: the sample library, the Debug Seerr
/// fixture, the kid request flow and the three family libraries.
final class AppStorePreviewUITests: XCTestCase {
    private let samplePIN = "2468"

    override func setUp() {
        super.setUp()
        continueAfterFailure = true
        // An earlier test can leave the simulator turned: a phone is recorded upright, an iPad in landscape.
        XCUIDevice.shared.orientation = UIDevice.current.userInterfaceIdiom == .pad ? .landscapeLeft : .portrait
    }

    private func launch() -> XCUIApplication? {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing"]
        app.launchArguments += ["-plinx.debug.seerrKidRequestsPreview", "NO"]
        app.launchEnvironment["PLINX_UI_TEST_MODE"] = "demo"
        app.launchEnvironment["PLINX_UI_TEST_SEERR"] = "fixture"
        app.launchEnvironment["PLINX_SEERR_KID_REQUESTS"] = "1"
        app.launchEnvironment["PLINX_UI_TEST_DEMO_LIBRARIES"] = "family"
        app.launch()
        guard element("home.hub.moviesAndTV", in: app).waitForExistence(timeout: 40) else {
            XCTFail("The sample library should open Home")
            return nil
        }
        settle(2.5)
        return app
    }

    /// Home, and one slow glide along its row of movies and shows.
    func test_1_home() {
        guard let app = launch() else { return }
        defer { leave() }
        let row = app.scrollViews["home.hub.moviesAndTV"].firstMatch
        guard row.waitForExistence(timeout: 10) else { return XCTFail("Home should show its movies and shows") }
        frame(app)
        mark("home.start")
        settle(1.3)
        glide(along: row, from: 0.86, to: 0.2)
        mark("home.glided")
        settle(2.0)
        mark("home.end")
    }

    /// A title's page, Play, and the sample film from its first frame.
    func test_2_play() {
        guard let app = launch() else { return }
        defer { leave() }
        let card = app.buttons.matching(
            NSPredicate(format: "label CONTAINS %@ AND identifier BEGINSWITH %@", "Moonbound", "home.card.moviesAndTV.")
        ).firstMatch
        guard card.waitForExistence(timeout: 10) else { return XCTFail("Home should show Moonbound") }
        card.press(forDuration: 0.8)
        let details = app.buttons["quickAction.option.go-details"]
        guard details.waitForExistence(timeout: 10) else { return XCTFail("Moonbound should offer its details") }
        details.tap()
        let play = app.buttons["media.detail.play"]
        guard play.waitForExistence(timeout: 20) else { return XCTFail("Moonbound's page should open") }
        settle(1.5)
        frame(app)
        mark("play.start")
        settle(1.6)
        // Restart where there is progress to restart, so the film always opens on its title.
        let restart = app.buttons["media.detail.play-from-start"]
        if restart.exists, restart.isHittable { restart.tap() } else { play.tap() }
        guard app.buttons["player.back"].waitForExistence(timeout: 25) else { return XCTFail("The page should play the film") }
        mark("play.player")
        settle(7.5)
        mark("play.end")
    }

    /// The Library's list, into one library, and that library as a grid.
    func test_3_library() {
        guard let app = launch() else { return }
        defer { leave() }
        tap("main.tab.library", in: app)
        let movies = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Family Movies")).firstMatch
        guard movies.waitForExistence(timeout: 8) else { return XCTFail("The Library should list Family Movies") }
        settle(1.2)
        frame(app)
        mark("library.start")
        settle(1.2)
        movies.tap()
        settle(1.8)
        mark("library.opened")
        // The whole library as a grid, where there is one to show.
        let grid = app.buttons.matching(
            NSPredicate(format: "identifier == %@ OR label == %@", "library.detail.filter.browse", "Browse")
        ).firstMatch
        if grid.exists, grid.isHittable {
            grid.tap()
        }
        settle(2.2)
        mark("library.end")
    }

    /// A title a child wants: the ask, and the answer that a grown-up will check.
    func test_4_ask() {
        guard let app = launch() else { return }
        defer { leave() }
        tap("main.tab.discover", in: app)
        let title = element("discover.seerr.movie.101", in: app)
        guard title.waitForExistence(timeout: 30) else { return XCTFail("Discover should show the sample Seerr movies") }
        settle(1.2)
        title.tap()
        let ask = element("seerr.title.ask", in: app)
        guard ask.waitForExistence(timeout: 20) else { return XCTFail("The title page should offer Ask a grown-up") }
        settle(1.2)
        frame(app)
        mark("ask.start")
        settle(1.4)
        ask.tap()
        let confirm = element("seerr.title.confirmAsk", in: app)
        if confirm.waitForExistence(timeout: 8) {
            mark("ask.confirm")
            settle(1.2)
            confirm.tap()
        }
        _ = element("seerr.title.thanksOK", in: app).waitForExistence(timeout: 10)
        mark("ask.thanks")
        settle(2.4)
        mark("ask.end")
    }

    /// One search across the library, the asks and the videos.
    func test_5_search() {
        guard let app = launch() else { return }
        defer { leave() }
        let button = app.buttons["home.header.search"]
        guard button.waitForExistence(timeout: 15) else { return XCTFail("Home should offer search") }
        frame(app)
        mark("search.start")
        settle(0.8)
        button.tap()
        let field = element("search.field", in: app)
        guard field.waitForExistence(timeout: 10) else { return XCTFail("Search should open") }
        field.tap()
        mark("search.open")
        settle(0.8)
        type("garden", into: field, in: app)
        mark("search.typed")
        settle(0.9)
        let go = app.keyboards.buttons.matching(NSPredicate(format: "identifier ==[c] %@ OR label ==[c] %@", "search", "search")).firstMatch
        if go.exists, go.isHittable { go.tap() } else { field.typeText("\n") }
        mark("search.found")
        settle(3.0)
        mark("search.end")
    }

    /// The parent gate and the limits behind it.
    func test_6_parents() {
        guard let app = launch() else { return }
        defer { leave() }
        let settings = app.buttons["home.header.settings"]
        guard settings.waitForExistence(timeout: 15) else { return XCTFail("Home should offer Settings") }
        frame(app)
        mark("parents.start")
        settle(0.8)
        settings.tap()
        let pinField = app.secureTextFields["parentalGate.numberEntry"]
        guard pinField.waitForExistence(timeout: 10) else { return XCTFail("The sample library has a parent PIN") }
        pinField.tap()
        mark("parents.gate")
        settle(0.9)
        type(samplePIN, into: pinField, in: app)
        mark("parents.typed")
        settle(0.5)
        let unlock = app.buttons["parentalGate.unlock"]
        if unlock.exists, unlock.isHittable {
            unlock.tap()
        } else {
            app.buttons["Done"].firstMatch.tap()
        }
        guard element("settings.section.kids.page", in: app).waitForExistence(timeout: 10) else {
            return XCTFail("Settings should open on the kids' section")
        }
        mark("parents.unlocked")
        settle(3.0)
        mark("parents.end")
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

    /// A slow glide along a row, as fractions of its width, that comes to rest where it ends.
    private func glide(along row: XCUIElement, from: CGFloat, to: CGFloat) {
        row.coordinate(withNormalizedOffset: CGVector(dx: from, dy: 0.45)).press(
            forDuration: 0.05,
            thenDragTo: row.coordinate(withNormalizedOffset: CGVector(dx: to, dy: 0.45)),
            withVelocity: XCUIGestureVelocity(130),
            thenHoldForDuration: 0.35
        )
    }

    /// Types on the on-screen keyboard, a key at a time. Typing the text into the field instead goes through the
    /// simulator's hardware keyboard, which hides the on-screen one at the first letter; that is the fallback for
    /// a key that is not on screen.
    private func type(_ text: String, into field: XCUIElement, in app: XCUIApplication) {
        for character in text {
            let key = app.keys[String(character)]
            if key.exists, key.isHittable { key.tap() } else { field.typeText(String(character)) }
        }
    }

    private func settle(_ seconds: TimeInterval = 1) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    /// Opens a beat on a moment the recording can be timed by: a Home press this marks, and back into the app.
    private func frame(_ app: XCUIApplication) {
        mark("sync.begin")
        XCUIDevice.shared.press(.home)
        settle(1.4)
        app.activate()
        _ = app.wait(for: .runningForeground, timeout: 10)
        settle(1.6)
    }

    /// Ends a recording on a moment it can be timed by: the Home press this marks.
    private func leave() {
        mark("sync")
        XCUIDevice.shared.press(.home)
        settle(1.6)
    }

    /// A cut point for the recording: the simulator and the Mac that records it share a clock.
    private func mark(_ name: String) {
        print(String(format: "PREVIEW_MARK %@ %.3f", name, Date().timeIntervalSince1970))
    }
}
