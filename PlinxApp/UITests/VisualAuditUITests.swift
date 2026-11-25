import XCTest

/// Deterministic capture checks for the real Plinx surfaces used by the
/// cross-platform visual audit. These routes are available only when the app
/// is launched with `--ui-testing`.
final class VisualAuditUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
    }

    func test_captureSignIn() {
        launch(screen: "signIn")
        XCTAssertTrue(app.staticTexts["Grown-up step"].waitForExistence(timeout: 12))
        XCTAssertTrue(app.staticTexts["Connect your Plex library"].exists)
        XCTAssertTrue(app.buttons["signIn.primaryButton"].waitForExistence(timeout: 12))
        attachScreenshot(name: "sign-in")
    }

    func test_signInPrimaryActionRemainsReachableAfterScrolling() {
        launch(screen: "signIn")
        let primaryButton = app.buttons["signIn.primaryButton"]
        XCTAssertTrue(primaryButton.waitForExistence(timeout: 12))

        if !primaryButton.isHittable {
            app.scrollViews.firstMatch.swipeUp()
        }

        XCTAssertTrue(primaryButton.isHittable)
    }

    func test_captureParentalGate() {
        launch(screen: "parentalGate")
        XCTAssertTrue(app.staticTexts["parentalGate.title"].waitForExistence(timeout: 12))
        attachScreenshot(name: "parental-gate")
    }

    /// iPhone captures the section menu layout; iPad in regular width captures the sidebar layout.
    func test_captureSettings() {
        launch(screen: "settings")
        XCTAssertTrue(app.staticTexts["Settings"].waitForExistence(timeout: 12))
        XCTAssertTrue(
            app.descendants(matching: .any)["settings.section.kids.page"].firstMatch.waitForExistence(timeout: 12)
        )
        let menu = app.buttons["settings.sectionMenu"]
        if menu.exists {
            attachScreenshot(name: "settings-iphone-section-menu")
        } else {
            XCTAssertTrue(app.descendants(matching: .any)["settings.section.kids"].firstMatch.exists)
            attachScreenshot(name: "settings-ipad-sidebar")
        }
    }

    func test_captureProfileSwitcher() {
        launch(screen: "profileSwitcher")
        XCTAssertTrue(
            waitForAny(
                [
                    app.staticTexts["Select Profile"],
                    app.staticTexts["Who's watching?"],
                    app.staticTexts["Choose a Profile"],
                    app.staticTexts["Profiles"],
                    app.staticTexts["Unable to load profiles. Please try again."],
                    app.progressIndicators.firstMatch,
                ],
                timeout: 15
            )
        )
        attachScreenshot(name: "profile-switcher")
    }

    func test_captureServerSelection() {
        launch(screen: "selectServer")
        XCTAssertTrue(
            waitForAny(
                [
                    app.staticTexts["Select your server"],
                    app.staticTexts["No servers found"],
                    app.staticTexts["Choose a Server"],
                    app.staticTexts["Select Server"],
                    app.progressIndicators.firstMatch,
                ],
                timeout: 15
            )
        )
        attachScreenshot(name: "server-selection")
    }

    func test_capturePlayerSettings() {
        launch(screen: "playerTracks")
        let tracks = app.buttons["player.tracks"]
        XCTAssertTrue(tracks.waitForExistence(timeout: 12))
        tracks.tap()
        let audio = app.buttons.matching(
            NSPredicate(format: "label BEGINSWITH %@ AND identifier != %@", "Audio", "player.tracks")
        ).firstMatch
        XCTAssertTrue(audio.waitForExistence(timeout: 5))
        audio.tap()
        XCTAssertTrue(
            app.buttons.matching(
                NSPredicate(format: "label BEGINSWITH %@", "English")
            ).firstMatch.waitForExistence(timeout: 12)
        )
        attachScreenshot(name: "player-settings")
    }

    func test_captureDownloadsGrid() {
        app.launchEnvironment["PLINX_UI_TEST_SEED"] = "17"
        launch(screen: "downloadsGrid")
        XCTAssertTrue(app.otherElements["downloads.thumbnail.movie-0"].waitForExistence(timeout: 12))
        attachScreenshot(name: "downloads-grid")
    }

    func test_captureLoadingGallery() {
        launch(screen: "loadingGallery")
        XCTAssertTrue(
            app.descendants(matching: .any)["loading.indicator.compact"]
                .waitForExistence(timeout: 12)
        )
        XCTAssertTrue(app.descendants(matching: .any)["loading.indicator.hero"].exists)
        attachScreenshot(name: "loading-gallery")
    }

    func test_captureHomeLoading() {
        launch(screen: "homeLoading")
        XCTAssertTrue(
            app.descendants(matching: .any)["plinx.loading.branded"]
                .waitForExistence(timeout: 12)
        )
        attachScreenshot(name: "home-loading")
    }

    func test_captureBrandAlignmentLandscape() {
        XCUIDevice.shared.orientation = .landscapeLeft

        launch(screen: "signIn")
        XCTAssertTrue(app.images["signIn.logo.fullColor"].waitForExistence(timeout: 12))
        XCTAssertTrue(app.buttons["signIn.primaryButton"].waitForExistence(timeout: 12))
        attachScreenshot(name: "brand-sign-in-landscape")

        launch(screen: "appHydrating")
        XCTAssertTrue(
            app.descendants(matching: .any)["plinx.loading.branded"]
                .waitForExistence(timeout: 12)
        )
        attachScreenshot(name: "brand-app-transition-landscape")

        launch(screen: "contentLoading")
        XCTAssertTrue(
            app.descendants(matching: .any)["plinx.loading.content"]
                .waitForExistence(timeout: 12)
        )
        attachScreenshot(name: "brand-content-loading-landscape")

        launch(screen: "homeHeader")
        XCTAssertTrue(app.images["home.header.logo"].waitForExistence(timeout: 12))
        XCTAssertTrue(
            app.staticTexts["home.header.preview.firstSection"]
                .waitForExistence(timeout: 12)
        )
        attachScreenshot(name: "brand-home-header-landscape")
    }

    func test_capturePlayerBuffering() {
        launch(screen: "playerBuffering")
        XCTAssertTrue(
            app.descendants(matching: .any)["player.buffering.plinx"]
                .waitForExistence(timeout: 12)
        )
        attachScreenshot(name: "player-buffering")
    }

    private func launch(screen: String) {
        if app.state != .notRunning {
            app.terminate()
        }
        app.launchEnvironment["PLINX_UI_TEST_SCREEN"] = screen
        app.launch()
    }

    private func waitForAny(_ elements: [XCUIElement], timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if elements.contains(where: \.exists) {
                return true
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        return false
    }

    private func attachScreenshot(name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
