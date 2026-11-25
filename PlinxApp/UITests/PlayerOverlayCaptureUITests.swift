import XCTest

/// Captures every player overlay and panel (docs/product/design-system-consolidation.md, step 8 area 4) on the
/// `playerOverlays` route, in portrait and landscape, so a restyle can be compared screen by screen. The player
/// chrome is guarded separately (`BrandingUITests.test_playerChrome_headerOrderAndSizeUnchanged`,
/// `DesignBaselineUITests`).
///
/// Debug-only: the route exists only under `--ui-testing`.
final class PlayerOverlayCaptureUITests: XCTestCase {
    private let overlays = [
        "pauseScreen", "upNext", "sleepTimerPrompt", "infoPanel", "chapters", "queue", "offsetBar",
        "subtitleAppearance", "feedback",
    ]

    override func setUp() {
        continueAfterFailure = true
    }

    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
    }

    func test_captureOverlaysPortrait() {
        XCUIDevice.shared.orientation = .portrait
        captureAll(suffix: "portrait", landscape: false)
    }

    func test_captureOverlaysLandscape() {
        XCUIDevice.shared.orientation = .landscapeLeft
        captureAll(suffix: "landscape", landscape: true)
    }

    private func captureAll(suffix: String, landscape: Bool) {
        for overlay in overlays {
            let app = XCUIApplication()
            app.launchArguments += ["--ui-testing", "--disable-animations"]
            if landscape { app.launchArguments += ["--app-store-landscape"] }
            app.launchEnvironment["PLINX_UI_TEST_SCREEN"] = "playerOverlays"
            app.launchEnvironment["PLINX_PLAYER_OVERLAY"] = overlay
            app.launch()
            let marker = app.descendants(matching: .any)["playerOverlays.\(overlay)"].firstMatch
            XCTAssertTrue(marker.waitForExistence(timeout: 15), "The \(overlay) overlay should render")
            RunLoop.current.run(until: Date().addingTimeInterval(1))
            let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            attachment.name = "player-overlay-\(overlay)-\(suffix)"
            attachment.lifetime = .keepAlways
            add(attachment)
            app.terminate()
        }
    }
}
