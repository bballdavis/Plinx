import XCTest

/// The Discover tab (docs/product/seerr-discover.md, step 1) in the sample library, whose Youtarr catalog is served on
/// the device: the tab is named Discover, a channel opens as a typed Discover page on the tab's own stack, and leaving
/// the tab closes its pages, since Discover is mounted only while it is on screen.
final class DiscoverTabUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    func test_demoDiscover_opensAChannelOnItsOwnStackAndClosesItWhenLeft() throws {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_MODE"] = "demo"
        app.launch()
        XCTAssertTrue(
            app.descendants(matching: .any)["home.hub.moviesAndTV"].waitForExistence(timeout: 30),
            "Demo mode should open Home"
        )

        let discover = app.buttons["main.tab.discover"]
        XCTAssertTrue(discover.waitForExistence(timeout: 15), "The sample library shows Discover")
        XCTAssertEqual(discover.label, "Discover")
        XCTAssertFalse(app.buttons["main.tab.explore"].exists, "The tab is no longer called Explore")
        discover.tap()

        let screen = app.descendants(matching: .any)["youtarr.explore.screen"].firstMatch
        XCTAssertTrue(screen.waitForExistence(timeout: 15), "Discover shows the family's videos")
        let channel = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "youtarr.explore.channel."))
            .firstMatch
        guard channel.waitForExistence(timeout: 15) else {
            throw XCTSkip("The sample catalog lists no channel")
        }
        let channelIdentifier = channel.identifier
        channel.tap()

        // Discover's own page hides the navigation bar; the channel page has one.
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 10), "The channel opens as a page")
        attach(app, "discover-channel")

        let home = app.buttons["main.tab.home"]
        XCTAssertTrue(home.waitForExistence(timeout: 5))
        home.tap()
        XCTAssertTrue(app.descendants(matching: .any)["home.hub.moviesAndTV"].waitForExistence(timeout: 10))

        discover.tap()
        XCTAssertTrue(screen.waitForExistence(timeout: 15))
        XCTAssertTrue(
            app.descendants(matching: .any)[channelIdentifier].waitForExistence(timeout: 15),
            "Coming back to Discover shows its first page, not the channel left behind"
        )
        XCTAssertFalse(app.navigationBars.firstMatch.exists)
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
