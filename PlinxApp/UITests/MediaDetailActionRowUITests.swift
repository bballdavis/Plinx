import XCTest

/// The title page's action row under Play, on the sample library: Restart first (only with progress to restart
/// from), then Watched, Favorite where offered, Download and File Info, each with its state written inside, equal
/// widths spanning the Play button, and no More menu for kids. Screenshots are attached for review.
@MainActor
final class MediaDetailActionRowUITests: XCTestCase {
    private static let actionIDs = [
        "media.detail.play-from-start",
        "media.detail.watch",
        "media.detail.favorite",
        "media.detail.download",
        "media.detail.fileInfo",
        "media.detail.more",
    ]

    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
        super.tearDown()
    }

    func test_movieWithProgress_startsWithRestartAndSpansPlay() {
        let app = launchDemo()
        openDetail(app, title: "Moonbound")
        let actions = assertActionRow(in: app)
        XCTAssertEqual(actions.first, "media.detail.play-from-start", "Restart is the first action")
        XCTAssertTrue(actions.contains("media.detail.fileInfo"), "File Info is its own button")
        XCTAssertFalse(actions.contains("media.detail.more"), "Kids see no More menu")
        XCTAssertEqual(app.buttons["media.detail.play-from-start"].label, "Restart")
        XCTAssertEqual(app.buttons["media.detail.watch"].label, "Mark Watched")
        capture(app, "detail-actions-movie-progress")

        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .landscapeLeft
            settle()
            assertActionRow(in: app)
            capture(app, "detail-actions-movie-progress-landscape")
        }
    }

    func test_movieWithoutProgress_hasNoRestart() {
        let app = launchDemo()
        openDetail(app, title: "The Big Build")
        let actions = assertActionRow(in: app)
        XCTAssertFalse(actions.contains("media.detail.play-from-start"), "Play already starts from the beginning")
        XCTAssertEqual(actions.first, "media.detail.watch")
    }

    func test_episode_showsTheSameRow() {
        let app = launchDemo()
        openDetail(app, title: "Space Camp")
        let episode = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Episode 2")).firstMatch
        scroll(app, to: episode)
        episode.tap()
        let fileInfo = app.buttons["media.detail.fileInfo"]
        XCTAssertTrue(fileInfo.waitForExistence(timeout: 20), "The episode page offers File Info")
        settle()
        assertActionRow(in: app)
        capture(app, "detail-actions-episode")
    }

    func test_watchedAndDownloaded_sayTheirStateInside() {
        let app = launchDemo()
        openDetail(app, title: "Drawing Friendly Dragons", hub: "otherVideos")
        let watch = app.buttons["media.detail.watch"]
        XCTAssertTrue(watch.waitForExistence(timeout: 20))
        XCTAssertEqual(watch.label, "Watched", "A watched title says Watched")
        XCTAssertTrue(watch.isSelected, "Watched reads as selected")

        let download = app.buttons["media.detail.download"]
        XCTAssertEqual(download.label, "Download")
        download.tap()
        let confirm = app.navigationBars.buttons["Download"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 20), "The download options should open")
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: confirm)
        waitForExpectations(timeout: 20)
        confirm.tap()
        expectation(for: NSPredicate(format: "label == %@", "Downloaded"), evaluatedWith: download)
        waitForExpectations(timeout: 90)
        XCTAssertTrue(download.isSelected, "Downloaded reads as selected")
        settle()
        assertActionRow(in: app)
        capture(app, "detail-actions-watched-downloaded")
    }

    func test_largeDynamicType_wrapsIntoTidyRows() {
        let app = launchDemo(contentSize: "UICTContentSizeCategoryAccessibilityL")
        openDetail(app, title: "Moonbound")
        assertActionRow(in: app)
        capture(app, "detail-actions-movie-progress-large-type")
    }

    // MARK: - Helpers

    private func launchDemo(contentSize: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        if let contentSize {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", contentSize]
        }
        app.launchEnvironment["PLINX_UI_TEST_MODE"] = "demo"
        // No sample title starts downloaded, whatever an earlier run on this simulator downloaded.
        app.launchEnvironment["PLINX_UI_TEST_DOWNLOADS"] = "empty"
        app.launch()
        XCTAssertTrue(
            app.descendants(matching: .any)["home.hub.moviesAndTV"].waitForExistence(timeout: 30),
            "The sample library should open on Home"
        )
        return app
    }

    /// Long-presses the title's card in a Home row and opens its details, scrolling Home until the whole row is clear
    /// of the floating tab bar and the row sideways until the card is fully on screen.
    private func openDetail(_ app: XCUIApplication, title: String, hub: String = "moviesAndTV") {
        let row = app.scrollViews["home.hub.\(hub)"].firstMatch
        var attempts = 0
        while attempts < 12 {
            let area = pressableArea(in: app)
            guard row.exists else {
                app.swipeUp()
                attempts += 1
                continue
            }
            // Positive when the row reaches below the area, negative when above it.
            let overshoot = row.frame.maxY > area.maxY ? row.frame.maxY - area.maxY
                : row.frame.minY < area.minY ? row.frame.minY - area.minY : 0
            guard overshoot != 0 else { break }
            // A slow drag inside the area, held at its end, moves Home by its length and no further, where a swipe
            // can carry the row past the top in one go.
            let limit = area.height * 0.6
            let distance = max(-limit, min(limit, overshoot + (overshoot > 0 ? 16 : -16)))
            let origin = app.coordinate(withNormalizedOffset: .zero)
            let center = CGVector(dx: area.midX - app.frame.minX, dy: area.midY - app.frame.minY)
            let start = origin.withOffset(CGVector(dx: center.dx, dy: center.dy + distance / 2))
            let end = origin.withOffset(CGVector(dx: center.dx, dy: center.dy - distance / 2))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.2)
            settle(0.5)
            attempts += 1
        }
        XCTAssertTrue(row.waitForExistence(timeout: 5), "Expected the \(hub) row on Home")
        let area = pressableArea(in: app)
        XCTAssertTrue(
            area.minY <= row.frame.minY && row.frame.maxY <= area.maxY,
            "The \(hub) row should be clear of the tab bar, not \(row.frame) outside \(area)"
        )
        let card = app.buttons.matching(
            NSPredicate(format: "label == %@ AND identifier BEGINSWITH %@", title, "home.card.\(hub).")
        ).firstMatch
        var sideways = 0
        while !(card.exists && app.frame.contains(card.frame)), sideways < 10 {
            let leftward = !(card.exists && card.frame.minX < app.frame.minX)
            let start = row.coordinate(withNormalizedOffset: CGVector(dx: leftward ? 0.8 : 0.2, dy: 0.3))
            let end = row.coordinate(withNormalizedOffset: CGVector(dx: leftward ? 0.35 : 0.65, dy: 0.3))
            start.press(forDuration: 0.05, thenDragTo: end)
            settle(0.5)
            sideways += 1
        }
        XCTAssertTrue(card.exists, "Expected \(title)'s card in the \(hub) row")
        card.press(forDuration: 0.8)
        let details = app.buttons["quickAction.option.go-details"]
        XCTAssertTrue(details.waitForExistence(timeout: 10), "\(title)'s quick actions should open")
        details.tap()
        XCTAssertTrue(app.buttons["media.detail.play"].waitForExistence(timeout: 20), "\(title)'s page should open")
        XCTAssertTrue(app.buttons["media.detail.watch"].waitForExistence(timeout: 20))
        settle()
    }

    /// The part of the window where a press reaches Home's content: all of it above the floating tab bar, which sits
    /// at the bottom on iPhone and iPad and covers the content scrolling under it.
    private func pressableArea(in app: XCUIApplication) -> CGRect {
        var area = app.frame
        let tabBar = app.descendants(matching: .any)["main.navigation.surface"].firstMatch
        guard tabBar.exists, area.intersects(tabBar.frame) else { return area }
        area.size.height = max(0, tabBar.frame.minY - area.minY)
        return area
    }

    private func scroll(_ app: XCUIApplication, to element: XCUIElement) {
        // A full swipe can carry a tall row (an episode with its landscape still) past the screen in one go, so
        // once the row exists it is brought in with short drags, back down if it went past the top.
        var attempts = 0
        while !(element.exists && app.frame.contains(element.frame)), attempts < 16 {
            if element.exists {
                let above = element.frame.minY < app.frame.minY
                let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: above ? 0.4 : 0.6))
                let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: above ? 0.6 : 0.4))
                start.press(forDuration: 0.05, thenDragTo: end)
            } else {
                app.swipeUp()
            }
            attempts += 1
        }
        XCTAssertTrue(element.waitForExistence(timeout: 5), "Expected \(element) on screen")
    }

    /// Checks the row against Play: the first action starts at Play's leading edge, every row ends at its trailing
    /// edge, and the actions of a row share one width and one height. Returns the shown actions in order.
    @discardableResult
    private func assertActionRow(in app: XCUIApplication) -> [String] {
        let play = app.buttons["media.detail.play"].frame
        let shown = Self.actionIDs.filter { app.buttons[$0].exists }
        let frames = shown.map { app.buttons[$0].frame }
        XCTAssertFalse(frames.isEmpty, "The row shows actions")
        guard let first = frames.first else { return shown }
        XCTAssertEqual(first.minX, play.minX, accuracy: 1.5, "The row starts at Play's leading edge")
        XCTAssertGreaterThan(first.minY, play.maxY, "The row sits under Play")
        let rows = Dictionary(grouping: frames) { ($0.midY / 4).rounded() }
        for row in rows.values {
            let sorted = row.sorted { $0.minX < $1.minX }
            XCTAssertEqual(sorted.last?.maxX ?? 0, play.maxX, accuracy: 1.5, "Each row ends at Play's trailing edge")
            for frame in sorted.dropFirst() {
                XCTAssertEqual(frame.width, sorted[0].width, accuracy: 1, "The actions of a row share one width")
                XCTAssertEqual(frame.height, sorted[0].height, accuracy: 1, "The actions of a row share one height")
            }
        }
        for (left, right) in zip(frames, frames.dropFirst()) where abs(left.midY - right.midY) < 4 {
            XCTAssertLessThan(left.maxX, right.minX, "Actions keep their order without overlapping")
        }
        return shown
    }

    private func settle(_ seconds: TimeInterval = 1) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
