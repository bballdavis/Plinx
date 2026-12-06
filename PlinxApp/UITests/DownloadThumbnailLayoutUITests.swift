import XCTest

final class DownloadThumbnailLayoutUITests: XCTestCase {
    private let app = XCUIApplication()

    /// The seed-17 fixture (ten items, in grid order) plus the wide-poster movie appended after them. Each thumbnail
    /// identifier pairs with the title its card shows under the artwork.
    private let fixtureCards: [(thumbnail: String, title: String)] = [
        ("movie-0", "Movie 1"),
        ("tv-1", "Episode 2"),
        ("clip-2", "Other Video 3"),
        ("movie-3", "Movie 4"),
        ("tv-4", "Episode 5"),
        ("clip-5", "Other Video 6"),
        ("movie-6", "Movie 7"),
        ("tv-7", "Episode 8"),
        ("clip-8", "Other Video 9"),
        ("movie-9", "Movie 10"),
        ("movie-wide", "Movie 11"),
    ]

    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_SCREEN"] = "downloadsGrid"
        app.launchEnvironment["PLINX_UI_TEST_SEED"] = "17"
        app.launch()
    }

    func test_downloadGridRendersPortraitAndLandscapeTypesCorrectly() throws {
        let movieThumb = app.otherElements["downloads.thumbnail.movie-0"]
        let tvThumb = app.otherElements["downloads.thumbnail.tv-1"]
        let clipThumb = app.otherElements["downloads.thumbnail.clip-2"]

        XCTAssertTrue(movieThumb.waitForExistence(timeout: 8))
        XCTAssertTrue(tvThumb.waitForExistence(timeout: 8))
        XCTAssertTrue(clipThumb.waitForExistence(timeout: 8))

        XCTAssertGreaterThan(movieThumb.frame.height, movieThumb.frame.width,
                             "Movie downloads should render as portrait cards")
        XCTAssertGreaterThan(tvThumb.frame.height, tvThumb.frame.width,
                             "TV downloads should render as portrait cards")
        XCTAssertGreaterThan(clipThumb.frame.width, clipThumb.frame.height,
                             "Other-video downloads should render as landscape cards even with bad cached poster art")

        // A movie whose downloaded poster is wide draws landscape, at its own ratio, across two columns.
        let wideThumb = app.otherElements["downloads.thumbnail.movie-wide"]
        XCTAssertTrue(wideThumb.waitForExistence(timeout: 8))
        XCTAssertGreaterThan(wideThumb.frame.width, wideThumb.frame.height,
                             "A movie with a wide downloaded poster should render as a landscape card")

        // The ordinary Downloads tab keeps its Back button and shows no
        // connection banner; only the offline Downloads root drops them.
        XCTAssertTrue(app.buttons["downloads.back"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["connectionRecovery.banner"].exists)
        attachScreenshot(named: "downloads-grid-portrait")
    }

    func test_downloadGridScreenshotInLandscape() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(app.otherElements["downloads.thumbnail.movie-wide"].waitForExistence(timeout: 8))
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        attachScreenshot(named: "downloads-grid-landscape")
        XCUIDevice.shared.orientation = .portrait
    }

    private func attachScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func test_downloadGridShowsTwoRenderedRowsAndProgressWithinClipCard() throws {
        let thumbnails = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH %@", "downloads.thumbnail.")
        )
        XCTAssertGreaterThanOrEqual(thumbnails.count, 8)

        var distinctRows: [CGFloat] = []
        for index in 0..<min(thumbnails.count, 8) {
            let frame = thumbnails.element(boundBy: index).frame
            guard frame.width > 0, frame.height > 0 else { continue }
            if distinctRows.allSatisfy({ abs($0 - frame.minY) > 20 }) {
                distinctRows.append(frame.minY)
            }
        }
        XCTAssertGreaterThanOrEqual(distinctRows.count, 2, "Fixture set should fill at least two visible rows")

        let clipThumb = app.otherElements["downloads.thumbnail.clip-2"]
        let clipProgress = app.descendants(matching: .any)["downloads.progress.clip-2"]
        XCTAssertTrue(clipProgress.waitForExistence(timeout: 8))

        XCTAssertLessThanOrEqual(clipProgress.frame.width, clipThumb.frame.width,
                                 "Download progress bar should stay within the clip thumbnail width")
        XCTAssertGreaterThan(clipProgress.frame.width, clipThumb.frame.width * 0.4,
                             "Download progress bar should span a meaningful width inside the clip card")
    }

    func test_downloadGridAlignsCardsOnSharedColumnsInsideTheWindow() throws {
        let frames = try fixtureCards.map { card -> CGRect in
            let thumb = app.otherElements["downloads.thumbnail.\(card.thumbnail)"]
            XCTAssertTrue(thumb.waitForExistence(timeout: 8), "\(card.thumbnail) should be in the grid")
            return thumb.frame
        }

        // Every left edge sits on a column line. Lines within 1pt are one column; the lines must be evenly spaced,
        // as the library's columns are.
        var lines: [CGFloat] = []
        for frame in frames where lines.allSatisfy({ abs($0 - frame.minX) > 1 }) {
            lines.append(frame.minX)
        }
        lines.sort()
        XCTAssertLessThanOrEqual(lines.count, 8, "Cards should share a handful of column lines, not drift")
        if lines.count >= 3 {
            let gaps = zip(lines, lines.dropFirst()).map { $1 - $0 }
            XCTAssertLessThanOrEqual((gaps.max() ?? 0) - (gaps.min() ?? 0), 1,
                                     "Column lines should be evenly spaced")
        }

        // Cards stay within the window, with the page margin on the trailing side.
        let windowWidth = app.windows.firstMatch.frame.width
        for (card, frame) in zip(fixtureCards, frames) {
            XCTAssertLessThanOrEqual(frame.maxX, windowWidth - 16 + 1,
                                     "\(card.thumbnail) should stay inside the page margin")
        }
    }

    func test_downloadGridBottomAlignsArtworkAboveItsTitleOnOneLine() throws {
        // Every card's artwork sits on the bottom edge of its row's shared poster slot, and its title starts a fixed
        // gap below that edge. So the gap is the same for every card, and every title in a row starts on one line.
        var gaps: [CGFloat] = []
        for card in fixtureCards {
            let thumb = app.otherElements["downloads.thumbnail.\(card.thumbnail)"]
            let title = app.staticTexts[card.title].firstMatch
            XCTAssertTrue(thumb.waitForExistence(timeout: 8), "\(card.thumbnail) should be in the grid")
            XCTAssertTrue(title.waitForExistence(timeout: 8), "\(card.title) should be under its artwork")
            gaps.append(title.frame.minY - thumb.frame.maxY)
        }

        let smallest = gaps.min() ?? 0
        let largest = gaps.max() ?? 0
        XCTAssertLessThanOrEqual(largest - smallest, 1,
                                 "Every artwork should sit the same distance above its title: \(gaps)")
        XCTAssertGreaterThanOrEqual(smallest, 0, "A title should never overlap its artwork")
    }
}
