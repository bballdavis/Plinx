import XCTest

/// Before-and-after captures of the screens step 8 of the design-system consolidation restyles, one test per area
/// (`docs/product/design-system-consolidation.md`, "Step 8"). Each capture is an XCTest attachment named
/// `<area>-<screen>`; export them with `xcrun xcresulttool export attachments`. The tests only check that each screen
/// opened: a screen the sample library cannot reach is recorded as a note instead of failing the run.
final class DesignAreaCaptureUITests: XCTestCase {
    private let samplePIN = "2468"

    override func setUp() {
        super.setUp()
        continueAfterFailure = true
        XCUIDevice.shared.orientation = .portrait
    }

    // MARK: - Area 3: hub and person

    func test_area3_hubAndPerson() {
        let app = launchDemo()

        // A library row's "see all" page.
        app.buttons["main.tab.library"].tap()
        let library = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Learning Videos")).firstMatch
        if library.waitForExistence(timeout: 15) {
            library.tap()
            let recentlyAdded = app.buttons["library.hub.viewAll.plinx.discovery.recentlyAdded"]
            if recentlyAdded.waitForExistence(timeout: 15) {
                recentlyAdded.tap()
                _ = app.scrollViews["library.hubDetail.scroll"].waitForExistence(timeout: 10)
                settle()
                capture(app, "area3-hub-see-all")
                app.buttons["library.detail.back"].tap()
            } else {
                note("area3-hub-see-all", "The Recently Added row of Learning Videos did not appear")
            }
        } else {
            note("area3-hub-see-all", "The Learning Videos library did not appear")
        }

        // A cast member's page, from the sample movie's details.
        app.buttons["main.tab.home"].tap()
        openSampleMovieDetails(in: app)
        let castMember = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Avery North")).firstMatch
        for _ in 0..<6 where !(castMember.exists && castMember.isHittable) {
            app.swipeUp()
        }
        if castMember.exists, castMember.isHittable {
            castMember.tap()
            let name = app.staticTexts["Avery North"].firstMatch
            _ = name.waitForExistence(timeout: 10)
            settle(2)
            capture(app, "area3-person")
        } else {
            note("area3-person", "The sample movie listed no cast member to open")
        }
        // No kid screen of the sample library links to a playlist, so the playlist page has no capture here.
    }

    // MARK: - Area 5: downloads and offline

    func test_area5_downloadsAndOffline() {
        let grid = launch(screen: "downloadsGrid", seed: "17")
        if grid.otherElements["downloads.thumbnail.movie-0"].waitForExistence(timeout: 15) {
            settle()
            capture(grid, "area5-downloads-grid")
            let toggle = grid.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "list")).firstMatch
            if toggle.exists {
                toggle.tap()
                settle()
                capture(grid, "area5-downloads-list")
            } else {
                note("area5-downloads-list", "The layout button was not found")
            }
        } else {
            capture(grid, "area5-downloads-grid-unloaded")
        }
        grid.terminate()

        let offline = launch(screen: "offlineDownloads", seed: "17")
        _ = offline.descendants(matching: .any)["connectionRecovery.banner"].firstMatch.waitForExistence(timeout: 15)
        settle()
        capture(offline, "area5-offline-root")
        offline.terminate()

        let states = launch(screen: "stateGallery")
        _ = states.descendants(matching: .any)["state.offline"].firstMatch.waitForExistence(timeout: 10)
        settle()
        capture(states, "area5-state-gallery")
        states.swipeUp()
        settle()
        capture(states, "area5-state-gallery-offline")
        states.terminate()

        let season = launch(screen: "seasonDownloadOffline")
        let moreInfo = season.buttons["season.fixture.moreInfo"]
        if moreInfo.waitForExistence(timeout: 10) {
            moreInfo.tap()
            let download = season.buttons["media.detail.download"]
            if download.waitForExistence(timeout: 10) {
                download.tap()
                _ = season.descendants(matching: .any)["downloads.episodeSelection"].waitForExistence(timeout: 10)
                settle()
                capture(season, "area5-season-download-sheet")
            }
        }
    }

    // MARK: - Area 5: onboarding, sign-in and profiles

    func test_area5_onboardingAndProfiles() {
        for (screen, name) in [
            ("signIn", "area5-sign-in"), ("accountSetup", "area5-account-setup"),
            ("selectServer", "area5-select-server"), ("parentalGate", "area5-parental-gate"),
        ] {
            let app = launch(screen: screen)
            settle(3)
            capture(app, name)
            app.terminate()
        }

        let switcher = launch(screen: "profileSwitcher", demo: true)
        settle(5)
        capture(switcher, "area5-profile-switcher")
        switcher.terminate()

        // Sign-in's information sheet, where the sample library starts.
        let signIn = XCUIApplication()
        signIn.launchArguments += ["--ui-testing", "--disable-animations"]
        signIn.launch()
        let information = signIn.buttons["signIn.infoButton"]
        if information.waitForExistence(timeout: 15) {
            information.tap()
            settle()
            capture(signIn, "area5-sign-in-information")
        }
    }

    // MARK: - Area 5: settings subpages

    func test_area5_settingsSubpages() {
        let app = launchDemoSettings()

        open("settings.libraries", in: "Kids and content", section: "kids", app: app, capture: "area5-settings-libraries")
        open("settings.home", in: "Kids and content", section: "kids", app: app, capture: "area5-settings-home")
        select("Appearance", section: "appearance", in: app)
        settle()
        capture(app, "area5-settings-appearance")
        app.swipeUp()
        settle()
        capture(app, "area5-settings-appearance-scrolled")
        open(
            "settings.downloads.manage", in: "Downloads and storage", section: "downloads", app: app,
            capture: "area5-settings-manage-downloads"
        )
        select("Accounts and servers", section: "accounts", in: app)
        settle()
        capture(app, "area5-settings-accounts")
        let server = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'settings.accounts.server.'"))
            .firstMatch
        if server.waitForExistence(timeout: 5) {
            server.tap()
            settle()
            capture(app, "area5-settings-server-detail")
            goBack(app)
        }
        let profiles = app.buttons["settings.profiles.manage"]
        for _ in 0..<4 where !(profiles.exists && profiles.isHittable) {
            app.swipeUp()
        }
        if profiles.exists {
            profiles.tap()
            settle(2)
            capture(app, "area5-settings-profiles")
            let profileRow = app.cells.firstMatch.buttons.firstMatch
            if profileRow.exists, profileRow.isHittable {
                profileRow.tap()
                settle(2)
                capture(app, "area5-settings-profile-detail")
                goBack(app)
            }
            goBack(app)
        }
        open("settings.parentalPIN", in: "Parental controls", section: "parental", app: app, capture: "area5-settings-set-pin")
        open("settings.licenses", in: "About and legal", section: "about", app: app, capture: "area5-settings-licenses")
        open("settings.youtarr", in: "Requests", section: "requests", app: app, capture: "area5-settings-youtarr")
    }

    // MARK: - Helpers

    private func launch(screen: String, seed: String? = nil, demo: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_SCREEN"] = screen
        if let seed {
            app.launchEnvironment["PLINX_UI_TEST_SEED"] = seed
        }
        if demo {
            app.launchEnvironment["PLINX_UI_TEST_MODE"] = "demo"
        }
        app.launch()
        return app
    }

    private func launchDemo() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_MODE"] = "demo"
        app.launch()
        XCTAssertTrue(
            app.descendants(matching: .any)["home.hub.moviesAndTV"].waitForExistence(timeout: 30),
            "Demo mode should open Home"
        )
        return app
    }

    private func launchDemoSettings() -> XCUIApplication {
        let app = launchDemo()
        app.buttons["home.header.settings"].tap()
        let pinField = app.secureTextFields["parentalGate.numberEntry"]
        XCTAssertTrue(pinField.waitForExistence(timeout: 10), "The sample library has a parent PIN")
        pinField.tap()
        pinField.typeText(samplePIN)
        let unlock = app.buttons["parentalGate.unlock"]
        if unlock.exists, unlock.isHittable {
            unlock.tap()
        } else {
            app.buttons["Done"].firstMatch.tap()
        }
        XCTAssertTrue(element("settings.section.kids.page", in: app).waitForExistence(timeout: 10))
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
        XCTAssertTrue(element("media.detail.screen", in: app).waitForExistence(timeout: 20))
        settle()
    }

    /// Chooses a section through the iPhone section menu, or the iPad sidebar row when there is no menu.
    private func select(_ title: String, section: String, in app: XCUIApplication) {
        let menu = app.buttons["settings.sectionMenu"]
        let sidebarRow = element("settings.section.\(section)", in: app)
        if menu.exists || (!sidebarRow.exists && menu.waitForExistence(timeout: 5)) {
            menu.tap()
            let item = app.buttons[title]
            XCTAssertTrue(item.waitForExistence(timeout: 5))
            item.tap()
        } else {
            XCTAssertTrue(sidebarRow.waitForExistence(timeout: 5), "The sidebar should list \(title)")
            sidebarRow.tap()
        }
        XCTAssertTrue(element("settings.section.\(section).page", in: app).waitForExistence(timeout: 10))
    }

    /// Opens a section's drill-down row, captures it and returns to the section.
    private func open(_ identifier: String, in title: String, section: String, app: XCUIApplication, capture name: String) {
        select(title, section: section, in: app)
        let row = app.buttons[identifier]
        for _ in 0..<6 where !(row.exists && row.isHittable) {
            app.swipeUp()
        }
        guard row.exists, row.isHittable else {
            note(name, "\(identifier) was not reachable")
            return
        }
        row.tap()
        settle(2)
        capture(app, name)
        goBack(app)
    }

    private func goBack(_ app: XCUIApplication) {
        let back = app.navigationBars.buttons.firstMatch
        if back.waitForExistence(timeout: 3), back.isHittable {
            back.tap()
            settle(0.5)
        }
    }

    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    private func settle(_ seconds: TimeInterval = 1) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func note(_ name: String, _ text: String) {
        let attachment = XCTAttachment(string: text)
        attachment.name = "\(name)-note"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
