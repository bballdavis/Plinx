import XCTest

/// Home's rows in the sample library (`PLINX_UI_TEST_MODE=demo`), so every run checks them without a server:
///
/// - Movies and TV share one "moviesAndTV" row.
/// - An Other Videos library (the sample's Learning Videos) gets a row of its own, "otherVideos", instead of joining
///   the Movies and TV row.
/// - Each row's cards take its content's shape: portrait posters for Movies and TV, landscape thumbnails for Other
///   Videos.
///
/// A row's title (a static text) and its scroll view both carry `home.hub.<key>`. Every part of a card carries
/// `home.card.<key>.<index>`, and the card's artwork, once drawn, is the largest of them. Which titles each row holds
/// is `HomeRecentlyAddedProjectionTests`' job: a row builds only the cards near the screen.
final class HomeScreenSectionUITests: XCTestCase {
    private enum Sample {
        /// The sample library's Other Videos library, and one of its videos.
        static let otherVideosLibrary = "Learning Videos"
        static let otherVideo = "How Bridges Work"
    }

    private let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_MODE"] = "demo"
        app.launch()
        XCTAssertTrue(row("moviesAndTV").waitForExistence(timeout: 30), "Demo mode should open Home")
    }

    /// Home shows the Movies and TV row and the Other Videos row, each with a title and cards.
    func test_homeScreen_showsTheMoviesAndTVAndOtherVideosRows() {
        for key in ["moviesAndTV", "otherVideos"] {
            XCTAssertTrue(reveal(row(key)), "Home shows the \(key) row")
            XCTAssertFalse(title(key).label.isEmpty, "The \(key) row has a title")
            XCTAssertTrue(app.buttons["home.card.\(key).0"].firstMatch.exists, "The \(key) row has cards")
        }
    }

    /// The Other Videos library is a row of its own below Movies and TV, named after the library, and its first video
    /// is in that row and not among the Movies and TV cards on screen.
    func test_homeScreen_otherVideosAreNotMergedIntoMoviesRow() {
        let movies = row("moviesAndTV")
        let others = row("otherVideos")
        XCTAssertTrue(reveal(others), "Home shows the Other Videos row")
        XCTAssertTrue(movies.exists, "The Movies and TV row is still there")

        XCTAssertFalse(movies.frame.intersects(others.frame), "The rows must not overlap: \(movies.frame), \(others.frame)")
        XCTAssertGreaterThanOrEqual(others.frame.minY, movies.frame.maxY, "Other Videos comes after Movies and TV")
        XCTAssertEqual(title("otherVideos").label, Sample.otherVideosLibrary)
        XCTAssertNotEqual(title("otherVideos").label, title("moviesAndTV").label)

        let video = NSPredicate(format: "label == %@", Sample.otherVideo)
        XCTAssertTrue(others.buttons.matching(video).firstMatch.exists, "\(Sample.otherVideo) is in its library's row")
        XCTAssertFalse(movies.buttons.matching(video).firstMatch.exists, "\(Sample.otherVideo) is not in the Movies and TV row")
    }

    /// Movies and TV cards are portrait (taller than wide); Other Videos cards are landscape (wider than tall).
    func test_homeScreen_thumbnailAspectRatioMatchesContentType() {
        let poster = artwork(of: "moviesAndTV", 0)
        XCTAssertGreaterThan(poster.height, poster.width, "Movies and TV cards should be portrait, not \(poster.size)")

        XCTAssertTrue(reveal(row("otherVideos")), "Home shows the Other Videos row")
        let thumbnail = artwork(of: "otherVideos", 0)
        XCTAssertGreaterThan(thumbnail.width, thumbnail.height, "Other Videos cards should be landscape, not \(thumbnail.size)")
    }

    // MARK: - Helpers

    private func row(_ key: String) -> XCUIElement {
        app.scrollViews["home.hub.\(key)"].firstMatch
    }

    private func title(_ key: String) -> XCUIElement {
        app.staticTexts["home.hub.\(key)"].firstMatch
    }

    /// Scrolls Home down until `element` exists: on a short iPhone a row can start below the fold, and Home makes it
    /// only once it scrolls in.
    private func reveal(_ element: XCUIElement) -> Bool {
        for _ in 0..<5 where !element.exists {
            app.swipeUp()
        }
        return element.waitForExistence(timeout: 5)
    }

    /// The frame of the card's artwork. Until its image is decoded a card shows only its text, a line at most 18 points
    /// tall, so this waits for a part taller than that: the artwork, over 100 points tall in every row.
    private func artwork(of key: String, _ index: Int) -> CGRect {
        let identifier = "home.card.\(key).\(index)"
        let row = row(key)
        var frame = largestPart(identifier, in: row)
        let deadline = Date().addingTimeInterval(10)
        while frame.height <= 40, Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
            frame = largestPart(identifier, in: row)
        }
        XCTAssertGreaterThan(frame.height, 40, "Card \(index) of the \(key) row should draw its artwork, not only \(frame)")
        return frame
    }

    /// The largest frame of the elements carrying `identifier` in `container`, read from one snapshot so the parts
    /// cannot change between reads.
    private func largestPart(_ identifier: String, in container: XCUIElement) -> CGRect {
        guard let snapshot = try? container.snapshot() else { return .zero }
        var largest = CGRect.zero
        var pending = [snapshot]
        while let node = pending.popLast() {
            if node.identifier == identifier, node.frame.width * node.frame.height > largest.width * largest.height {
                largest = node.frame
            }
            pending += node.children
        }
        return largest
    }
}
