import XCTest

/// Drives the credential-free demo library to verify the single-row library
/// header, the Plinx recommendation rows for an Other Videos library, and
/// their "see all" page (`PlinxHubDetailView`).
final class LibraryDetailHeaderUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launch()
    }

    func test_headerKeepsBackButtonTitleAndTabsOnOneRow() throws {
        try openDemoLibrary(named: "Learning Videos")

        let back = app.buttons["library.detail.back"]
        let recommended = app.buttons["library.detail.tab.recommended"]
        let browse = app.buttons["library.detail.tab.browse"]
        XCTAssertTrue(back.waitForExistence(timeout: 10))
        XCTAssertTrue(recommended.exists)
        XCTAssertTrue(browse.exists)
        XCTAssertFalse(app.buttons["library.detail.tab.playlists"].exists)

        // One row: every control shares the back button's vertical centre.
        XCTAssertEqual(recommended.frame.midY, back.frame.midY, accuracy: 1)
        XCTAssertEqual(browse.frame.midY, back.frame.midY, accuracy: 1)
        // Tabs match the back button unless the whole title would not fit
        // beside them (`LibraryHeaderLayoutPolicy`); they are never larger,
        // and every tab has the same size.
        XCTAssertLessThanOrEqual(recommended.frame.width, back.frame.width + 1)
        XCTAssertEqual(recommended.frame.width, recommended.frame.height, accuracy: 1)
        XCTAssertEqual(browse.frame.width, recommended.frame.width, accuracy: 1)
        // Tabs sit to the right of the title and stay on screen.
        XCTAssertGreaterThan(recommended.frame.minX, back.frame.maxX)
        XCTAssertGreaterThan(browse.frame.minX, recommended.frame.maxX)
        XCTAssertLessThanOrEqual(browse.frame.maxX, app.frame.maxX)

        // Home keeps a row with the same name in its own stack, so match
        // the title by its place in the header rather than by label alone.
        let titles = app.staticTexts.matching(identifier: "Learning Videos").allElementsBoundByIndex
        let headerTitle = titles.first { abs($0.frame.midY - back.frame.midY) <= 4 }
        XCTAssertNotNil(headerTitle, "Library title should stay visible beside the tabs")
        if let headerTitle {
            XCTAssertGreaterThan(headerTitle.frame.minX, back.frame.maxX)
            XCTAssertLessThan(headerTitle.frame.maxX, recommended.frame.minX)
        }
        attachScreenshot(named: "library-header-recommended")

        XCTAssertTrue(recommended.isSelected)
        browse.tap()
        XCTAssertTrue(browse.isSelected)
        XCTAssertFalse(app.buttons["library.detail.tab.recommended"].isSelected)
        attachScreenshot(named: "library-header-browse")
    }

    func test_otherVideosLibraryShowsPlinxRowsAndSeeAllListsItems() throws {
        try openDemoLibrary(named: "Learning Videos")

        let recentlyAdded = app.buttons["library.hub.viewAll.plinx.discovery.recentlyAdded"]
        XCTAssertTrue(
            recentlyAdded.waitForExistence(timeout: 15),
            "An agentless video library should still get a Recently Added row"
        )
        XCTAssertTrue(app.buttons["library.hub.viewAll.plinx.discovery.newest"].exists)
        XCTAssertTrue(app.buttons["library.hub.viewAll.plinx.discovery.unwatched"].exists)
        attachScreenshot(named: "other-videos-recommended")

        recentlyAdded.tap()
        let scroll = app.scrollViews["library.hubDetail.scroll"]
        XCTAssertTrue(scroll.waitForExistence(timeout: 10))
        XCTAssertTrue(
            scroll.buttons["How Bridges Work"].waitForExistence(timeout: 10),
            "See all must list the row's videos instead of an empty page"
        )
        XCTAssertFalse(app.staticTexts["No items"].exists)
        attachScreenshot(named: "other-videos-see-all")

        // The first card sits directly under the header. Its artwork must
        // not swallow a tap meant for the back button.
        app.buttons["library.detail.back"].tap()
        XCTAssertTrue(
            recentlyAdded.waitForExistence(timeout: 10),
            "Back should return to the library's recommendations"
        )
        XCTAssertFalse(scroll.exists)

        // A row Plinx builds from the videos themselves lists what it holds.
        let channel = app.buttons["library.hub.viewAll.plinx.discovery.channel.curious%20builders"]
        XCTAssertTrue(channel.waitForExistence(timeout: 10), "A library with several channels gets channel rows")
        XCTAssertEqual(channel.label, "More from Curious Builders", "VoiceOver reads the row's name")
        channel.tap()
        XCTAssertTrue(scroll.waitForExistence(timeout: 10))
        XCTAssertTrue(
            scroll.buttons["The Science of Bread"].waitForExistence(timeout: 10),
            "A channel row's page lists that channel's videos"
        )
        XCTAssertFalse(app.staticTexts["No items"].exists)
        attachScreenshot(named: "other-videos-channel-see-all")
        app.buttons["library.detail.back"].tap()
        XCTAssertTrue(channel.waitForExistence(timeout: 10))
    }

    // MARK: - Helpers

    private func openDemoLibrary(named name: String) throws {
        let information = app.buttons["signIn.infoButton"]
        guard information.waitForExistence(timeout: 15) else {
            throw XCTSkip("Sign-in screen not shown; the demo library needs a signed-out launch.")
        }
        information.tap()
        let demoButton = app.buttons["signIn.demoButton"]
        XCTAssertTrue(demoButton.waitForExistence(timeout: 10))
        demoButton.tap()

        let libraryTab = app.buttons["main.tab.library"]
        XCTAssertTrue(libraryTab.waitForExistence(timeout: 20))
        libraryTab.tap()

        let tile = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
        XCTAssertTrue(tile.waitForExistence(timeout: 15), "Demo library '\(name)' should be listed")
        tile.tap()
    }

    private func attachScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
