import UIKit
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

    func test_downloadGridKeepsItsColumnsInLandscape() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        XCTAssertTrue(app.otherElements["downloads.thumbnail.movie-wide"].waitForExistence(timeout: 8))
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        attachScreenshot(named: "downloads-grid-landscape")

        // Some simulators, such as the iPhone Duo's, stay upright when XCUIDevice turns them. They have no landscape
        // layout to check, so the test is skipped there rather than passed.
        let window = app.windows.firstMatch.frame
        try XCTSkipUnless(window.width > window.height, "The device did not turn to landscape")

        assertCardsShareColumnsBetweenTheHeaderMargins()

        // A phone held sideways uses the library's smaller posters, so a whole poster fits between the header and
        // the tab bar. The large posters took about two thirds of the height (255 of 402 points on an iPhone 17
        // Pro); the library's take under 55% even on the 375-point minis.
        if UIDevice.current.userInterfaceIdiom == .phone {
            let poster = app.otherElements["downloads.thumbnail.movie-0"]
            XCTAssertLessThanOrEqual(poster.frame.height, window.height * 0.55,
                                     "A poster should leave room for the header and tab bar on a phone held sideways")
        }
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
            // Artwork sits on its row's shared bottom edge, so maxY, not minY, names the row.
            if distinctRows.allSatisfy({ abs($0 - frame.maxY) > 20 }) {
                distinctRows.append(frame.maxY)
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

    func test_downloadGridAlignsCardsOnSharedColumnsBetweenTheHeaderMargins() {
        assertCardsShareColumnsBetweenTheHeaderMargins()
    }

    /// The cards start on evenly spaced column lines, one portrait poster plus the 12-point gutter apart, beginning at
    /// the header's leading margin (its Back button). They stay inside its trailing margin (the Manage button, which
    /// keeps clear of the open iPhone Duo's side status area), and a full row reaches that margin.
    private func assertCardsShareColumnsBetweenTheHeaderMargins(
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let back = app.buttons["downloads.back"]
        let manage = app.buttons["downloads.manage"]
        XCTAssertTrue(back.waitForExistence(timeout: 8), file: file, line: line)
        XCTAssertTrue(manage.waitForExistence(timeout: 8), file: file, line: line)
        let leading = back.frame.minX
        let trailing = manage.frame.maxX

        let frames = fixtureCards.map { card -> CGRect in
            let thumb = app.otherElements["downloads.thumbnail.\(card.thumbnail)"]
            XCTAssertTrue(thumb.waitForExistence(timeout: 8), "\(card.thumbnail) should be in the grid",
                          file: file, line: line)
            return thumb.frame
        }

        // movie-0 is a portrait poster: one column wide.
        let pitch = frames[0].width + 12
        XCTAssertEqual(frames.map(\.minX).min() ?? 0, leading, accuracy: 1,
                       "The first column should start on the header's leading margin", file: file, line: line)
        for (card, frame) in zip(fixtureCards, frames) {
            let column = ((frame.minX - leading) / pitch).rounded()
            XCTAssertEqual(frame.minX, leading + column * pitch, accuracy: 1,
                           "\(card.thumbnail) should start on a column line", file: file, line: line)
            XCTAssertLessThanOrEqual(frame.maxX, trailing + 1,
                                     "\(card.thumbnail) should stay inside the header's trailing margin",
                                     file: file, line: line)
        }

        // The first row is full in the fixture, so the widest edge marks the grid's width. Each card is rounded
        // down to a whole point, so a full row may fall short by under a point a column.
        let columnCount = ((trailing - leading + 12) / pitch).rounded(.down)
        let widestEdge = frames.map(\.maxX).max() ?? 0
        XCTAssertLessThanOrEqual(trailing - widestEdge, columnCount + 1,
                                 "A full row should reach the header's trailing margin", file: file, line: line)
    }

    func test_downloadGridTextNeverOverlapsArtworkAtAnAccessibilityTextSize() throws {
        // The text under each poster grows with the reader's text size, and its row grows with it, so no line runs
        // over the artwork of the row below.
        app.terminate()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
        app.launch()

        let thumbnails = fixtureCards.map { card -> CGRect in
            let thumb = app.otherElements["downloads.thumbnail.\(card.thumbnail)"]
            XCTAssertTrue(thumb.waitForExistence(timeout: 8), "\(card.thumbnail) should be in the grid")
            return thumb.frame
        }
        let texts = app.scrollViews["downloads.grid.scroll"].staticTexts.allElementsBoundByIndex
            .map { ($0.label, $0.frame) }
            .filter { !$0.1.isEmpty }
        XCTAssertGreaterThanOrEqual(texts.count, fixtureCards.count, "Every card should show its text")

        for (label, textFrame) in texts {
            for (card, thumbnail) in zip(fixtureCards, thumbnails) {
                XCTAssertFalse(textFrame.insetBy(dx: 1, dy: 1).intersects(thumbnail),
                               "\"\(label)\" should not run over \(card.thumbnail)'s artwork")
            }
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
