import XCTest

/// The offline Downloads root on iPhone and iPad: the compact connection
/// banner sits above the Downloads title and never covers the downloads, there
/// is no Back button (there is no Home to go back to, and Back used to blank
/// the screen), and a retry that cannot reconnect settles back to a usable
/// screen. Adapted from pre-fork Plinx's `OfflineShellUITests`; the
/// `offlineDownloads` route draws the seeded downloads grid as the offline
/// root, so it needs no account and no network change.
final class OfflineDownloadsRootUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_SCREEN"] = "offlineDownloads"
        app.launchEnvironment["PLINX_UI_TEST_SEED"] = "17"
        app.launch()
    }

    func test_offlineRootKeepsDownloadsUsableBelowTheConnectionBanner() throws {
        let banner = app.descendants(matching: .any)["connectionRecovery.banner"].firstMatch
        let retry = app.buttons["connectionRecovery.retry"]
        XCTAssertTrue(banner.waitForExistence(timeout: 15), "The offline root shows the connection banner")
        XCTAssertTrue(retry.exists, "The banner offers Try Again")

        let downloadsTitle = app.staticTexts["Downloads"].firstMatch
        XCTAssertTrue(downloadsTitle.waitForExistence(timeout: 5), "Downloads stays on screen while offline")
        XCTAssertGreaterThanOrEqual(
            downloadsTitle.frame.minY,
            banner.frame.maxY - 1,
            "The banner sits above the Downloads title instead of covering it"
        )
        XCTAssertTrue(
            app.otherElements["downloads.thumbnail.movie-0"].waitForExistence(timeout: 8),
            "The family's downloads are listed under the banner"
        )

        // Offline there is no Home to go back to.
        XCTAssertFalse(app.buttons["downloads.back"].exists)
        attachScreenshot(named: "offline-downloads-root")

        // A retry with nothing to reconnect to returns to the same usable
        // screen instead of staying in progress.
        retry.tap()
        let settled = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == true AND enabled == true"),
            object: retry
        )
        XCTAssertEqual(XCTWaiter().wait(for: [settled], timeout: 20), .completed, "A failed retry offers another attempt")
        XCTAssertTrue(retry.isHittable)
        XCTAssertTrue(downloadsTitle.isHittable)
        attachScreenshot(named: "offline-downloads-root-after-retry")
    }

    private func attachScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
