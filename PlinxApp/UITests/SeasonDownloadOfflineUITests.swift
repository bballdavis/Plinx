import XCTest

final class SeasonDownloadOfflineUITests: XCTestCase {
    func test_seasonPickerListsOnlyCurrentSeasonAndSupportsSelectAll() {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_SCREEN"] = "seasonDownloadOffline"
        app.launch()

        let moreInfo = app.buttons["season.fixture.moreInfo"]
        XCTAssertTrue(moreInfo.waitForExistence(timeout: 10))
        moreInfo.tap()
        XCTAssertTrue(app.descendants(matching: .any)["media.detail.screen"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Season 1"].exists)

        let download = app.buttons["media.detail.download"]
        XCTAssertTrue(download.waitForExistence(timeout: 10))
        download.tap()

        let picker = app.descendants(matching: .any)["downloads.episodeSelection"]
        XCTAssertTrue(picker.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Season 1"].exists)
        XCTAssertFalse(app.staticTexts["No seasons available."].exists)
        // On iPad the picker is a form sheet, and its lazy list builds the episode rows only once they scroll in.
        let lastEpisode = app.buttons["downloads.episodeSelection.episode.episode-3"]
        var scrolls = 0
        while !lastEpisode.exists && scrolls < 4 {
            picker.swipeUp()
            scrolls += 1
        }
        XCTAssertTrue(app.buttons["downloads.episodeSelection.episode.episode-1"].exists)
        XCTAssertTrue(app.buttons["downloads.episodeSelection.episode.episode-1"].isEnabled)
        XCTAssertTrue(app.buttons["downloads.episodeSelection.episode.episode-2"].isEnabled)

        app.buttons["downloads.episodeSelection.selectAll"].tap()

        // Scrolled down to the episodes, the bar keeps its buttons. From iOS 27 the system would minimize the bar on a
        // short window, such as a closed iPhone Duo, and take Cancel and Download with it.
        picker.swipeUp()
        let submit = app.buttons["downloads.episodeSelection.submit"]
        XCTAssertTrue(submit.waitForExistence(timeout: 2))
        XCTAssertTrue(submit.isHittable)
        XCTAssertEqual(submit.label, "Download (3)")
        XCTAssertTrue(app.buttons["downloads.episodeSelection.cancel"].isHittable)
    }
}
