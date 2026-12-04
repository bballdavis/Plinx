import XCTest

/// Baseline captures of the frozen and key iPhone surfaces for the design-system consolidation
/// (`docs/product/design-system-consolidation.md`, step 1). Every capture is an XCTest attachment, exported from the
/// result bundle with `xcrun xcresulttool export attachments`, so the same run yields the before/after comparison set.
/// Debug-only: the UI test target builds only into test builds, and the routes used here exist only under
/// `--ui-testing`.
final class DesignBaselineUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    /// Demo library on the phone: Home, Library, Downloads (when the tab exists) and the media detail page.
    func test_baseline_demoBrowseSurfaces() {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_MODE"] = "demo"
        app.launch()

        XCTAssertTrue(
            app.descendants(matching: .any)["home.hub.moviesAndTV"].waitForExistence(timeout: 30),
            "Demo mode should open Home"
        )
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        capture("baseline-home-demo")

        let library = app.buttons["main.tab.library"]
        if library.waitForExistence(timeout: 5) {
            library.tap()
            RunLoop.current.run(until: Date().addingTimeInterval(1.5))
            capture("baseline-library-demo")
        } else {
            XCTFail("Library tab is missing in demo mode")
        }

        let downloads = app.buttons["main.tab.downloads"]
        if downloads.waitForExistence(timeout: 3) {
            downloads.tap()
            RunLoop.current.run(until: Date().addingTimeInterval(1.5))
            capture("baseline-downloads-demo")
        } else {
            let note = XCTAttachment(string: "main.tab.downloads is not reachable in demo mode on this build.")
            note.name = "baseline-downloads-unreachable"
            note.lifetime = .keepAlways
            add(note)
        }

        app.buttons["main.tab.home"].tap()
        let card = app.buttons.matching(identifier: "home.card.moviesAndTV.0")
            .matching(NSPredicate(format: "label == %@", "Moonbound")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10), "Demo Home should expose the sample movie card")
        card.press(forDuration: 0.8)
        let details = app.buttons["quickAction.option.go-details"]
        XCTAssertTrue(details.waitForExistence(timeout: 10), "The card's quick actions should open")
        details.tap()

        XCTAssertTrue(
            app.descendants(matching: .any)["media.detail.screen"].firstMatch.waitForExistence(timeout: 20),
            "The sample movie should open its detail page"
        )
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))
        capture("baseline-media-detail-demo")
    }

    /// Player chrome in portrait, through the timeline harness with the full player overlay, and in landscape.
    func test_baseline_playerChromePortraitAndLandscape() {
        let portrait = launchTimelineHarness(landscape: false)
        let timeline = portrait.descendants(matching: .any)["player.timeline"].firstMatch
        XCTAssertTrue(timeline.waitForExistence(timeout: 15), "The timeline harness should render")
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        capture("baseline-player-chrome-portrait")
        portrait.terminate()

        XCUIDevice.shared.orientation = .landscapeLeft
        let landscape = launchTimelineHarness(landscape: true)
        let landscapeTimeline = landscape.descendants(matching: .any)["player.timeline"].firstMatch
        XCTAssertTrue(landscapeTimeline.waitForExistence(timeout: 15), "The landscape timeline harness should render")
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        capture("baseline-player-chrome-landscape")
        landscape.terminate()
        XCUIDevice.shared.orientation = .portrait
    }

    /// The production player with its controls shown, in landscape, as the App Store capture launches it.
    func test_baseline_demoPlayerLandscape() {
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations", "--app-store-landscape"]
        app.launchEnvironment["PLINX_UI_TEST_SCREEN"] = "demoPlayer"
        app.launch()
        let videoFit = app.buttons["player.videoFit"]
        XCTAssertTrue(videoFit.waitForExistence(timeout: 20), "The demo player should show its controls")
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        capture("baseline-demo-player-landscape")
        app.terminate()
        XCUIDevice.shared.orientation = .portrait
    }

    /// The Downloads grid, through the fixture route the visual audit uses (the Downloads tab does not appear in demo
    /// mode).
    func test_baseline_downloadsGrid() {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_SEED"] = "17"
        app.launchEnvironment["PLINX_UI_TEST_SCREEN"] = "downloadsGrid"
        app.launch()
        XCTAssertTrue(
            app.otherElements["downloads.thumbnail.movie-0"].waitForExistence(timeout: 15),
            "The Downloads grid fixture should render"
        )
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        capture("baseline-downloads-grid")
    }

    /// Settings: the first section, the Playback and audio section chosen from the iPhone section menu or the iPad
    /// sidebar, and one of its subpages.
    func test_baseline_settingsRootAndSubpage() {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_SCREEN"] = "settings"
        app.launch()

        XCTAssertTrue(app.staticTexts["Settings"].waitForExistence(timeout: 15), "Settings root should render")
        XCTAssertTrue(
            app.descendants(matching: .any)["settings.section.kids.page"].firstMatch.waitForExistence(timeout: 10),
            "Settings should open on Kids and content"
        )
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        capture("baseline-settings-root")

        // iPhone lists the sections in a menu; iPad in regular width shows them in a sidebar.
        let menu = app.buttons["settings.sectionMenu"]
        let sidebarRow = app.descendants(matching: .any)["settings.section.playback"].firstMatch
        if menu.exists || (!sidebarRow.exists && menu.waitForExistence(timeout: 5)) {
            menu.tap()
            let playbackSection = app.buttons["Playback and audio"]
            XCTAssertTrue(playbackSection.waitForExistence(timeout: 5))
            playbackSection.tap()
        } else {
            XCTAssertTrue(sidebarRow.waitForExistence(timeout: 5), "The iPad sidebar should list Playback and audio")
            sidebarRow.tap()
        }
        XCTAssertTrue(
            app.descendants(matching: .any)["settings.section.playback.page"].firstMatch.waitForExistence(timeout: 10),
            "Choosing Playback and audio should show its page"
        )
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        capture("baseline-settings-playback-section")

        let advanced = app.descendants(matching: .any)["settings.playback.advanced"].firstMatch
        var scrolls = 0
        while !advanced.isHittable && scrolls < 6 {
            app.swipeUp()
            scrolls += 1
        }
        XCTAssertTrue(advanced.waitForExistence(timeout: 10), "Advanced playback should close the section")
        advanced.tap()
        let advancedScreen = app.descendants(matching: .any)["settings.playback.advanced.screen"].firstMatch
        let advancedTitle = app.navigationBars["Advanced Playback"].firstMatch
        XCTAssertTrue(
            waitForEither(advancedScreen, advancedTitle, timeout: 10),
            "The Advanced playback subpage should open"
        )
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        capture("baseline-settings-playback-advanced")
    }

    private func launchTimelineHarness(landscape: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        if landscape { app.launchArguments += ["--app-store-landscape"] }
        app.launchEnvironment["PLINX_UI_TEST_SCREEN"] = "playerTimeline"
        app.launchEnvironment["PLINX_TIMELINE_POSITION"] = "50"
        app.launchEnvironment["PLINX_TIMELINE_UNAVAILABLE"] = "0"
        app.launchEnvironment["PLINX_TIMELINE_OVERLAY"] = "1"
        app.launch()
        return app
    }

    private func waitForEither(_ first: XCUIElement, _ second: XCUIElement, timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if first.exists || second.exists { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        return false
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
