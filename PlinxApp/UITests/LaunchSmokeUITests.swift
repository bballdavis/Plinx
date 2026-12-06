import XCTest
import UIKit

final class LaunchSmokeUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    func test_appLaunches() {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launch()

        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10), "App should launch into foreground")
    }

    /// A saved session whose server answers late but within five seconds: Plinx loading until it answers, then Home,
    /// with no sign-in, offline or connection screen in between (`PlinxLaunchHold`). The Debug sample library stands
    /// in for the family's server; `PLINX_UI_TEST_DEMO_SERVER_DELAY` makes it answer late.
    func test_launch_serverAnsweringLate_showsLoadingThenHome() {
        let app = launchWithDemoServerDelay(seconds: 2)
        let home = app.descendants(matching: .any)["home.hub.moviesAndTV"]
        var sawLoading = false
        var sawOther: [String] = []
        let deadline = Date().addingTimeInterval(30)
        while Date() < deadline, !home.exists {
            if app.descendants(matching: .any)["launch.loading"].exists {
                sawLoading = true
            }
            sawOther += launchInterruptions(in: app)
            RunLoop.current.run(until: Date().addingTimeInterval(0.15))
        }
        XCTAssertTrue(home.exists, "The sample library's Home should open once its server answers")
        XCTAssertTrue(sawLoading, "Plinx loading shows while the server has not answered")
        XCTAssertEqual(sawOther, [], "No sign-in, offline or connection screen before Home")
    }

    /// A saved session whose server never answers in time: Plinx loading for the five-second grace period, then the
    /// app's usual behavior takes over.
    func test_launch_serverNotAnswering_leavesLoadingAfterTheGracePeriod() {
        let app = launchWithDemoServerDelay(seconds: 14)
        let loading = app.descendants(matching: .any)["launch.loading"]
        XCTAssertTrue(loading.waitForExistence(timeout: 10), "Plinx loading shows at launch")
        let start = Date()
        let gone = NSPredicate(format: "exists == false")
        let expectation = XCTNSPredicateExpectation(predicate: gone, object: loading)
        XCTAssertEqual(XCTWaiter().wait(for: [expectation], timeout: 15), .completed)
        XCTAssertLessThan(Date().timeIntervalSince(start), 9, "The launch loading ends at the grace period")
    }

    private func launchWithDemoServerDelay(seconds: Int) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_MODE"] = "demo"
        app.launchEnvironment["PLINX_UI_TEST_DEMO_SERVER_DELAY"] = String(seconds)
        app.launch()
        return app
    }

    /// Screens that must never flash while the launch is still connecting.
    private func launchInterruptions(in app: XCUIApplication) -> [String] {
        [
            "provider.plex", "signIn.primaryButton", "connectionRecovery.banner", "connectionRecovery.retry",
            "connectionRecovery", "state.error", "state.unavailable",
        ].filter { app.descendants(matching: .any)[$0].exists }
    }

    /// First launch opens on the welcome screen; Continue leads to Plex and Jellyfin as two equal options.
    func test_firstLaunchWelcomeContinuesToProviderChoice() {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launch()

        let continueButton = app.buttons["signIn.primaryButton"]
        XCTAssertTrue(continueButton.waitForExistence(timeout: 15), "First launch should start at the welcome screen")
        XCTAssertTrue(app.staticTexts["signIn.portal.title"].exists)
        XCTAssertTrue(app.buttons["signIn.infoButton"].exists, "Sign-in help stays on the welcome screen")
        XCTAssertFalse(app.buttons["provider.plex"].exists, "The provider choice comes after Continue")
        XCTAssertFalse(app.buttons["onboarding.back"].exists, "The first screen has nothing to go back to")
        let welcome = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        welcome.name = "sign-in-welcome"
        welcome.lifetime = .keepAlways
        add(welcome)

        continueButton.tap()

        let plex = app.buttons["provider.plex"]
        let jellyfin = app.buttons["provider.jellyfin"]
        XCTAssertTrue(plex.waitForExistence(timeout: 10), "Continue should open the provider choice")
        XCTAssertTrue(jellyfin.exists, "Jellyfin should be offered beside Plex")
        XCTAssertEqual(plex.frame.size.height, jellyfin.frame.size.height, accuracy: 1, "Plex and Jellyfin weigh the same")
        XCTAssertEqual(plex.frame.size.width, jellyfin.frame.size.width, accuracy: 1, "Plex and Jellyfin weigh the same")
        XCTAssertTrue(app.staticTexts["providerSelection.title"].exists)
        XCTAssertFalse(app.buttons["providerSelection.cancel"].exists, "First launch cannot be abandoned")
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "provider-choice"
        attachment.lifetime = .keepAlways
        add(attachment)

        let back = app.buttons["onboarding.back"]
        XCTAssertTrue(back.exists, "The provider choice goes back to the welcome screen")
        back.tap()
        XCTAssertTrue(continueButton.waitForExistence(timeout: 10))
    }

    func test_demoModeRendersProductionHomeAndRealPlayback() {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launch()
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .landscapeLeft
        }

        // First launch starts at the welcome screen; its footnote holds sign-in help and the sample library.
        let welcomeContinue = app.buttons["signIn.primaryButton"]
        XCTAssertTrue(welcomeContinue.waitForExistence(timeout: 15), "First launch should start at the welcome screen")
        let information = app.buttons["signIn.infoButton"]
        XCTAssertTrue(information.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["signIn.demoButton"].exists, "Demo access belongs in sign-in information")
        let welcome = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        welcome.name = "sign-in-welcome"
        welcome.lifetime = .keepAlways
        add(welcome)

        information.tap()
        let demoButton = app.buttons["signIn.demoButton"]
        XCTAssertTrue(demoButton.waitForExistence(timeout: 10), "The information sheet must explain and expose demo access")
        XCTAssertTrue(app.staticTexts["Connect your Plex account"].exists)
        let help = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        help.name = "sign-in-information"
        help.lifetime = .keepAlways
        add(help)
        app.buttons["signIn.infoDone"].tap()
        XCTAssertTrue(welcomeContinue.isHittable)
        XCTAssertFalse(demoButton.exists, "Dismissing help must not start demo mode")
        information.tap()
        XCTAssertTrue(demoButton.waitForExistence(timeout: 10))
        demoButton.tap()

        XCTAssertTrue(
            app.descendants(matching: .any)["home.hub.moviesAndTV"].waitForExistence(timeout: 20),
            "Demo mode should render the production Home view from synthetic fixtures",
        )

        let home = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        home.name = "demo-browse-navigation"
        home.lifetime = .keepAlways
        add(home)
        let navigation = app.descendants(matching: .any)["main.navigation.surface"].firstMatch
        XCTAssertTrue(navigation.exists)
        XCTAssertEqual(navigation.frame.midX, app.frame.midX, accuracy: 3,
                       "Floating navigation should center on the full display, including any side status region")

        // The card's artwork and title share the container identifier. The
        // title is the stable hittable accessibility target on both sizes.
        let firstCard = app.buttons.matching(identifier: "home.card.moviesAndTV.0")
            .matching(NSPredicate(format: "label == %@", "Moonbound")).firstMatch
        XCTAssertTrue(firstCard.waitForExistence(timeout: 10), "Demo Home should expose a playable fixture card")
        firstCard.press(forDuration: 0.8)
        let details = app.buttons["quickAction.option.go-details"]
        XCTAssertTrue(details.waitForExistence(timeout: 10))
        details.tap()

        XCTAssertTrue(
            app.descendants(matching: .any)["media.detail.screen"].firstMatch.waitForExistence(timeout: 20),
            "Demo fixture metadata should open the production detail screen",
        )

        let playButton = app.buttons["media.detail.play"].firstMatch
        XCTAssertTrue(playButton.waitForExistence(timeout: 20), "Demo detail should expose the production play action")
        let detail = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        detail.name = "demo-media-detail"
        detail.lifetime = .keepAlways
        add(detail)
        playButton.tap()

        let playPause = app.buttons["player.playPause"]
        XCTAssertTrue(playPause.waitForExistence(timeout: 20), "Demo must use the production player")
        // Interact as soon as controls appear: extra accessibility waits can
        // consume the three-second auto-hide interval on a larger simulator.
        let originalLabel = playPause.label
        // Tap the button's center. On iPad XCUITest's own hit point for it falls in the rounded corner, outside the
        // button's shape, so the tap reached the video and hid the controls instead of pausing.
        playPause.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        // The button must still be on screen with the other state: a hidden button's empty label would pass too.
        let changed = NSPredicate(format: "exists == true AND label != %@", originalLabel)
        expectation(for: changed, evaluatedWith: playPause)
        waitForExpectations(timeout: 5)

        // The controls hide three seconds after the last touch, which a slow screenshot on a large simulator can
        // outlast. Let them hide, reveal them with one tap on the video, and check the production controls at once.
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: playPause)
        waitForExpectations(timeout: 10)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let timeline = app.descendants(matching: .any)["player.timeline"].firstMatch
        XCTAssertTrue(timeline.waitForExistence(timeout: 2), "A tap on the video must reveal the production timeline")
        XCTAssertTrue(playPause.exists, "The revealed controls must include play and pause")
        XCTAssertNotEqual(playPause.label, originalLabel, "Revealing the controls must not undo the play/pause tap")
        XCTAssertFalse(app.buttons["demo.player.close"].exists)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "demo-production-player"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Hard-fork plan P6: kid mode never offers the server Manage menu, neither in a card's quick actions nor on the
    /// detail page, whose More menu only appears for a grown-up's tools. The sample account administers nothing, so
    /// this is the screen-level check; `SafeMediaServicesTests/test_manageMenuIsEmptyAndRefusedWhileLocked` covers an
    /// administrator account.
    func test_kidModeOffersNoManageMenu() {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_MODE"] = "demo"
        app.launch()

        XCTAssertTrue(
            app.descendants(matching: .any)["home.hub.moviesAndTV"].waitForExistence(timeout: 30),
            "The sample library should open on Home in kid mode",
        )
        let card = app.buttons.matching(identifier: "home.card.moviesAndTV.0")
            .matching(NSPredicate(format: "label == %@", "Moonbound")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10), "Home should show the sample movie card")
        card.press(forDuration: 0.8)
        let details = app.buttons["quickAction.option.go-details"]
        XCTAssertTrue(details.waitForExistence(timeout: 10), "The card's quick actions should open")
        assertNoManageEntry(in: app, surface: "The card's quick actions")
        details.tap()

        XCTAssertTrue(
            app.descendants(matching: .any)["media.detail.screen"].firstMatch.waitForExistence(timeout: 20),
            "The sample movie should open its detail page",
        )
        let fileInfo = app.buttons["media.detail.fileInfo"]
        XCTAssertTrue(fileInfo.waitForExistence(timeout: 20), "File Info is its own button on the detail page")
        XCTAssertTrue(app.buttons["media.detail.watch"].exists, "The detail page offers Watched")
        XCTAssertFalse(app.buttons["media.detail.more"].exists, "Kids see no More menu on the detail page")
        assertNoManageEntry(in: app, surface: "The detail page")

        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "kid-mode-detail-actions"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// The Manage entry, every action it holds, and the library Manage actions, by their English titles.
    private func assertNoManageEntry(in app: XCUIApplication, surface: String) {
        let titles = [
            "Manage", "Refresh Metadata", "Analyze", "Edit Artwork", "Edit Metadata", "Advanced Settings",
            "Fix Match", "Identify", "Unmatch", "Delete from Server",
            "Scan Library Files", "Refresh All Metadata", "Analyze Library", "Empty Trash",
        ]
        for title in titles {
            XCTAssertFalse(app.buttons[title].exists, "\(surface) must not offer \(title) in kid mode")
        }
    }

    func test_playerFitFillSurvivesHiddenControls() {
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations", "--app-store-landscape"]
        app.launchEnvironment["PLINX_UI_TEST_SCREEN"] = "demoPlayer"
        app.launch()
        let videoFit = app.buttons["player.videoFit"]
        XCTAssertTrue(videoFit.waitForExistence(timeout: 20))
        XCTAssertEqual(videoFit.value as? String, "Fit")
        videoFit.tap()
        XCTAssertEqual(videoFit.value as? String, "Fill")
        let filled = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        filled.name = "demo-player-fill"
        filled.lifetime = .keepAlways
        add(filled)

        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: videoFit)
        waitForExpectations(timeout: 10)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(videoFit.waitForExistence(timeout: 5))
        XCTAssertEqual(videoFit.value as? String, "Fill", "Auto-hiding controls must preserve the session choice")
        videoFit.tap()
        XCTAssertEqual(videoFit.value as? String, "Fit")
        let timeline = app.descendants(matching: .any)["player.timeline"].firstMatch
        XCTAssertEqual(timeline.frame.midX, app.frame.midX, accuracy: 3,
                       "The landscape timeline should span and center on the display rather than the side-status safe region")
        let fitted = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        fitted.name = "demo-player-fit"
        fitted.lifetime = .keepAlways
        add(fitted)
        app.buttons["player.settings"].tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 5),
                      "Settings must remain tappable in the reclaimed side area")
        XCTAssertTrue(app.buttons["player.settings.audio"].waitForExistence(timeout: 5),
                      "The Settings panel opens with Audio")
        XCTAssertTrue(app.buttons["player.settings.subtitles"].exists, "The Settings panel offers Subtitles")
        let settingsPanel = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        settingsPanel.name = "demo-player-settings-panel"
        settingsPanel.lifetime = .keepAlways
        add(settingsPanel)

        // The panel is a medium sheet, very short on a phone held sideways. Scrolled, it keeps its bar and Done: from
        // iOS 27 the system would minimize the bar on a short window, such as a closed iPhone Duo.
        app.descendants(matching: .any)["player.settings.panel"].swipeUp()
        XCTAssertTrue(app.buttons["Done"].isHittable, "The panel's bar stays while it scrolls")
        app.buttons["Done"].tap()
    }
}
