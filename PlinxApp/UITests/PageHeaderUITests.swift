import XCTest

/// Every iPhone and iPad page header sits in one place (`PlinxPageHeader`, docs/product/branding.md, "Page header"):
/// the same top inset, row height, Back button place and size, so switching a library's tabs or pushing a page never
/// moves the header. The test walks the sample library and compares each page's header row with Home's: the row's
/// vertical centre (the Back button's, else the title's or a trailing button's) and, on pushed pages, the Back
/// button's frame. Each page is also saved as a screenshot attachment named `header-<page>`.
final class PageHeaderUITests: XCTestCase {
    private let samplePIN = "2468"

    /// One page's header, as measured.
    private struct Measurement {
        let page: String
        let rowMidY: CGFloat
        let back: CGRect?
        /// False for a sheet, whose edges may sit inside a page's: only its Back button's size counts.
        var isPage = true
    }

    private var measurements: [Measurement] = []

    override func setUp() {
        super.setUp()
        // Measure every page even when one is off, so a run lists all of them.
        continueAfterFailure = true
        XCUIDevice.shared.orientation = .portrait
        measurements = []
    }

    func test_everyPageHeaderSitsInOnePlace() {
        let app = launchDemo()

        // Home: the logo and the Settings button.
        let settingsButton = app.buttons["home.header.settings"]
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 10))
        settle()
        record(app, "home", rowMidY: settingsButton.frame.midY)

        // Library root.
        app.buttons["main.tab.library"].tap()
        let familyMovies = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Family Movies")).firstMatch
        XCTAssertTrue(familyMovies.waitForExistence(timeout: 15))
        settle()
        recordTitle(app, "library", title: "Library")

        // A library's three tabs, then a collection from its Collections tab.
        familyMovies.tap()
        let back = app.buttons["library.detail.back"]
        XCTAssertTrue(back.waitForExistence(timeout: 10))
        settle(2)
        recordBack(app, "library-recommended", back: back)
        for tab in ["browse", "collections"] {
            let button = app.buttons["library.detail.tab.\(tab)"]
            XCTAssertTrue(button.waitForExistence(timeout: 5))
            button.tap()
            settle(2)
            recordBack(app, "library-\(tab)", back: back)
            XCTAssertEqual(button.frame.midY, back.frame.midY, accuracy: 1, "\(tab) tab shares the Back row")
        }
        let collection = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Mixed Ratings Sample"))
            .firstMatch
        if collection.waitForExistence(timeout: 10) {
            collection.tap()
            settle(2)
            let collectionBack = backButton(app, identifier: "collection.back")
            recordBack(app, "collection", back: collectionBack)
            collectionBack.tap()
            settle()
        } else {
            note("collection", "The sample collection did not appear")
        }
        back.tap()
        settle()

        // A recommendation row's "see all" page.
        let learning = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Learning Videos")).firstMatch
        XCTAssertTrue(learning.waitForExistence(timeout: 10))
        learning.tap()
        let recentlyAdded = app.buttons["library.hub.viewAll.plinx.discovery.recentlyAdded"]
        if recentlyAdded.waitForExistence(timeout: 15) {
            recentlyAdded.tap()
            XCTAssertTrue(app.scrollViews["library.hubDetail.scroll"].waitForExistence(timeout: 10))
            settle(2)
            recordBack(app, "hub-detail", back: app.buttons["library.detail.back"])
            app.buttons["library.detail.back"].tap()
            settle()
        } else {
            note("hub-detail", "The Recently Added row did not appear")
        }
        app.buttons["library.detail.back"].tap()
        settle()

        // Search, from Home's search button.
        app.buttons["main.tab.home"].tap()
        let searchButton = app.buttons["home.header.search"]
        if searchButton.waitForExistence(timeout: 5) {
            searchButton.tap()
            settle(2)
            recordTitle(app, "search", title: "Search")
        } else {
            note("search", "Home showed no search button")
        }

        // A title page, from the sample movie's quick actions.
        app.buttons["main.tab.home"].tap()
        settle()
        openSampleMovieDetails(in: app)
        recordBack(app, "title-page", back: backButton(app, identifier: "media.detail.back"))
        backButton(app, identifier: "media.detail.back").tap()
        settle()

        // Discover, My asks, a Seerr title and a Seerr row's page.
        let discover = app.buttons["main.tab.discover"]
        if discover.waitForExistence(timeout: 10) {
            discover.tap()
            let myAsks = app.buttons["discover.myAsks"]
            XCTAssertTrue(myAsks.waitForExistence(timeout: 15))
            settle(2)
            record(app, "discover", rowMidY: myAsks.frame.midY)
            myAsks.tap()
            let asksBack = app.buttons["asks.back"]
            XCTAssertTrue(asksBack.waitForExistence(timeout: 10))
            settle(2)
            recordBack(app, "my-asks", back: asksBack)
            asksBack.tap()
            settle()

            let seerrTitle = app.buttons["discover.seerr.movie.101"].firstMatch
            if seerrTitle.waitForExistence(timeout: 10) {
                seerrTitle.tap()
                let titleBack = app.buttons["seerr.title.back"]
                XCTAssertTrue(titleBack.waitForExistence(timeout: 10))
                settle(2)
                recordBack(app, "seerr-title", back: titleBack)
                titleBack.tap()
                settle()
            } else {
                note("seerr-title", "The Seerr movie card did not appear")
            }
            // A Seerr row's "see all" sits below the Youtarr rows.
            let seeAll = app.buttons.matching(
                NSPredicate(format: "identifier BEGINSWITH 'discover.seerr.row.' AND identifier ENDSWITH '.seeAll'")
            ).firstMatch
            for _ in 0..<6 where !(seeAll.exists && seeAll.isHittable) {
                app.swipeUp()
            }
            if seeAll.exists, seeAll.isHittable {
                seeAll.tap()
                let rowBack = app.buttons["seerr.row.back"]
                XCTAssertTrue(rowBack.waitForExistence(timeout: 10))
                settle(2)
                recordBack(app, "seerr-row", back: rowBack)
                rowBack.tap()
                settle()
            } else {
                note("seerr-row", "No Seerr row offered see all")
            }
        } else {
            note("discover", "The sample library showed no Discover tab")
        }

        // Settings, behind the parent PIN, and one of its pushed pages.
        app.buttons["main.tab.home"].tap()
        settle()
        app.buttons["home.header.settings"].tap()
        let pinField = app.secureTextFields["parentalGate.numberEntry"]
        if pinField.waitForExistence(timeout: 10) {
            pinField.tap()
            pinField.typeText(samplePIN)
            let unlock = app.buttons["parentalGate.unlock"]
            if unlock.exists, unlock.isHittable {
                unlock.tap()
            } else {
                app.buttons["Done"].firstMatch.tap()
            }
            let close = app.buttons["settings.close"]
            XCTAssertTrue(close.waitForExistence(timeout: 10))
            settle(2)
            // A sheet on iPhone; a full-screen cover on iPad in regular width.
            recordBack(app, "settings", back: close, isPage: app.frame.width > 700)
            let libraries = app.buttons["settings.libraries"]
            for _ in 0..<4 where !(libraries.exists && libraries.isHittable) {
                app.swipeUp()
            }
            if libraries.exists, libraries.isHittable {
                libraries.tap()
                settle(2)
                // A system-navigation page: captured for review, not measured.
                capture(app, "settings-libraries")
            }
        } else {
            note("settings", "The parental gate did not appear")
        }
        app.terminate()

        // Downloads, with the seeded fixtures.
        let downloads = launch(screen: "downloadsGrid", seed: "17")
        let downloadsBack = downloads.buttons["downloads.back"]
        if downloadsBack.waitForExistence(timeout: 15) {
            settle(2)
            recordBack(downloads, "downloads", back: downloadsBack)
        } else {
            note("downloads", "The Downloads grid did not appear")
        }

        assertOneHeaderPlacement()
    }

    // MARK: - Measuring

    private func assertOneHeaderPlacement() {
        let report = measurements.map { measurement in
            let back = measurement.back.map { "back=\(NSCoder.string(for: $0))" } ?? "back=-"
            return "\(measurement.page): rowMidY=\(measurement.rowMidY) \(back)\(measurement.isPage ? "" : " (sheet)")"
        }.joined(separator: "\n")
        let attachment = XCTAttachment(string: report)
        attachment.name = "header-measurements"
        attachment.lifetime = .keepAlways
        add(attachment)

        guard let home = measurements.first else {
            XCTFail("No page was measured")
            return
        }
        for measurement in measurements.dropFirst() where measurement.isPage {
            XCTAssertEqual(
                measurement.rowMidY, home.rowMidY, accuracy: 1,
                "\(measurement.page)'s header row should sit where Home's does"
            )
        }
        let backs = measurements.filter { $0.back != nil }
        guard let reference = backs.first, let referenceFrame = reference.back else { return }
        for measurement in backs.dropFirst() {
            guard let frame = measurement.back else { continue }
            let page = measurement.page
            XCTAssertEqual(frame.width, referenceFrame.width, accuracy: 1, "\(page)'s Back button matches \(reference.page)'s size")
            // A sheet may be inset from the display's edges (an open iPhone Duo), so only a page's Back is placed.
            if measurement.isPage {
                XCTAssertEqual(frame.minX, referenceFrame.minX, accuracy: 1, "\(page)'s Back button lines up with \(reference.page)'s")
                XCTAssertEqual(frame.minY, referenceFrame.minY, accuracy: 1, "\(page)'s Back button sits as high as \(reference.page)'s")
            }
        }
    }

    private func record(
        _ app: XCUIApplication, _ page: String, rowMidY: CGFloat, back: CGRect? = nil, isPage: Bool = true
    ) {
        measurements.append(Measurement(page: page, rowMidY: rowMidY, back: back, isPage: isPage))
        capture(app, page)
    }

    private func recordBack(_ app: XCUIApplication, _ page: String, back: XCUIElement, isPage: Bool = true) {
        guard back.waitForExistence(timeout: 5) else {
            XCTFail("\(page) shows no Back button")
            capture(app, page)
            return
        }
        record(app, page, rowMidY: back.frame.midY, back: back.frame, isPage: isPage)
    }

    /// A root page's header title, found by its label near the top of the screen (the tab bar repeats some names).
    private func recordTitle(_ app: XCUIApplication, _ page: String, title: String) {
        let candidates = app.staticTexts.matching(NSPredicate(format: "label == %@", title)).allElementsBoundByIndex
        guard let header = candidates.filter({ $0.frame.maxY < app.frame.height / 3 }).min(by: { $0.frame.minY < $1.frame.minY })
        else {
            XCTFail("\(page) shows no \(title) header title")
            capture(app, page)
            return
        }
        record(app, page, rowMidY: header.frame.midY)
    }

    /// A Back button by its identifier, else the one labeled Back (pages that had no identifier), else the system
    /// navigation bar's.
    private func backButton(_ app: XCUIApplication, identifier: String) -> XCUIElement {
        let identified = app.buttons[identifier]
        if identified.waitForExistence(timeout: 3) { return identified }
        let labeled = app.buttons.matching(NSPredicate(format: "label == %@", "Back")).firstMatch
        if labeled.exists { return labeled }
        return app.navigationBars.buttons.firstMatch
    }

    // MARK: - Launching

    private func launchDemo() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchArguments += ["-plinx.debug.seerrKidRequestsPreview", "NO"]
        app.launchEnvironment["PLINX_UI_TEST_MODE"] = "demo"
        app.launchEnvironment["PLINX_UI_TEST_SEERR"] = "fixture"
        app.launchEnvironment["PLINX_SEERR_KID_REQUESTS"] = "1"
        app.launch()
        XCTAssertTrue(
            app.descendants(matching: .any)["home.hub.moviesAndTV"].waitForExistence(timeout: 30),
            "Demo mode should open Home"
        )
        return app
    }

    private func launch(screen: String, seed: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_SCREEN"] = screen
        app.launchEnvironment["PLINX_UI_TEST_SEED"] = seed
        app.launch()
        return app
    }

    private func openSampleMovieDetails(in app: XCUIApplication) {
        let card = app.buttons.matching(identifier: "home.card.moviesAndTV.0")
            .matching(NSPredicate(format: "label == %@", "Moonbound")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15), "Demo Home should expose the sample movie card")
        card.press(forDuration: 0.8)
        let details = app.buttons["quickAction.option.go-details"]
        XCTAssertTrue(details.waitForExistence(timeout: 10), "The card's quick actions should open")
        details.tap()
        XCTAssertTrue(app.descendants(matching: .any)["media.detail.screen"].firstMatch.waitForExistence(timeout: 20))
        settle(2)
    }

    // MARK: - Attachments

    private func settle(_ seconds: TimeInterval = 1) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    private func capture(_ app: XCUIApplication, _ page: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "header-\(page)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func note(_ page: String, _ text: String) {
        let attachment = XCTAttachment(string: text)
        attachment.name = "header-\(page)-note"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
