import XCTest

/// The Settings shells on iPhone and iPad (docs/product/settings-structure.md, "Layouts"): the iPhone section menu
/// lists every section and switches the page, drill-downs stay inside their section, the iPad sidebar selects
/// sections, and closing Settings relocks the parental gate.
final class SettingsNavigationUITests: XCTestCase {
    /// Sections listed on iPhone and iPad, in order.
    private let sectionTitles = [
        "Kids and content", "Playback and audio", "Subtitles", "Appearance", "Downloads and storage",
        "Accounts and servers", "Requests", "Manage", "Parental controls", "About and legal",
    ]

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    func test_sectionMenu_listsEverySectionAndSwitchesThePage() throws {
        let app = launchSettingsRoute()
        let menu = app.buttons["settings.sectionMenu"]
        guard menu.waitForExistence(timeout: 15) else {
            throw XCTSkip("This device shows the sidebar layout")
        }
        XCTAssertTrue(page(.kids, in: app).waitForExistence(timeout: 10), "Settings opens on Kids and content")
        XCTAssertEqual(menu.value as? String, "Kids and content")

        menu.tap()
        for title in sectionTitles {
            XCTAssertTrue(app.buttons[title].waitForExistence(timeout: 5), "The section menu should list \(title)")
        }
        capture(app, "settings-section-menu-open")

        app.buttons["Subtitles"].tap()
        XCTAssertTrue(page(.subtitles, in: app).waitForExistence(timeout: 10), "Choosing Subtitles shows its page")
        XCTAssertEqual(menu.value as? String, "Subtitles")
        XCTAssertFalse(page(.kids, in: app).exists)
    }

    func test_drillDown_staysInsideItsSectionAndHidesTheMenu() throws {
        let app = launchSettingsRoute()
        let menu = app.buttons["settings.sectionMenu"]
        guard menu.waitForExistence(timeout: 15) else {
            throw XCTSkip("This device shows the sidebar layout")
        }
        let home = app.buttons["settings.home"]
        XCTAssertTrue(home.waitForExistence(timeout: 10))
        home.tap()

        XCTAssertTrue(app.navigationBars.buttons.firstMatch.waitForExistence(timeout: 10), "A subpage shows Back")
        XCTAssertFalse(menu.isHittable, "The section menu never jumps sections from a subpage")
        app.navigationBars.buttons.firstMatch.tap()

        XCTAssertTrue(menu.waitForExistence(timeout: 10))
        XCTAssertEqual(menu.value as? String, "Kids and content", "Back returns to the same section")
    }

    func test_iPadSidebar_selectsSections() throws {
        let app = launchSettingsRoute()
        let sidebarRow = app.descendants(matching: .any)["settings.section.appearance"].firstMatch
        guard sidebarRow.waitForExistence(timeout: 15), !app.buttons["settings.sectionMenu"].exists else {
            throw XCTSkip("This device shows the section menu layout")
        }
        XCTAssertTrue(page(.kids, in: app).waitForExistence(timeout: 10), "Settings opens on Kids and content")
        capture(app, "settings-ipad-sidebar")

        sidebarRow.tap()
        XCTAssertTrue(page(.appearance, in: app).waitForExistence(timeout: 10))

        app.descendants(matching: .any)["settings.section.about"].firstMatch.tap()
        XCTAssertTrue(page(.about, in: app).waitForExistence(timeout: 10))
    }

    /// The real shell in demo mode: open Settings through the gate, close it, and the gate asks again.
    func test_closingSettings_relocksTheGate() {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_MODE"] = "demo"
        app.launch()

        XCTAssertTrue(
            app.descendants(matching: .any)["home.hub.moviesAndTV"].waitForExistence(timeout: 30),
            "Demo mode should open Home"
        )
        let settingsButton = app.buttons["home.header.settings"]
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 10), "Demo Home should show the Settings button")
        settingsButton.tap()
        XCTAssertTrue(app.staticTexts["parentalGate.title"].waitForExistence(timeout: 10), "Settings opens behind the gate")
        capture(app, "settings-gate")
        unlockGate(app)

        XCTAssertTrue(page(.kids, in: app).waitForExistence(timeout: 10), "Unlocking shows Settings")
        let close = app.buttons["settings.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        // The way out is a Back button before the Settings title, with a full touch target.
        let title = app.staticTexts["settings.header.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(close.label, "Back")
        XCTAssertLessThanOrEqual(close.frame.maxX, title.frame.minX, "Back sits to the left of the title")
        XCTAssertEqual(close.frame.midY, title.frame.midY, accuracy: 12, "Back shares the title row")
        XCTAssertGreaterThanOrEqual(close.frame.width, 44)
        XCTAssertGreaterThanOrEqual(close.frame.height, 44)
        capture(app, "settings-header-back")
        close.tap()
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 10))

        settingsButton.tap()
        XCTAssertTrue(
            app.staticTexts["parentalGate.title"].waitForExistence(timeout: 10),
            "Reopening Settings must ask the gate again"
        )
        XCTAssertFalse(page(.kids, in: app).exists)
    }

    /// One Libraries page: Show Collections, then each library with its Show toggle and, where the library has a
    /// Recommended tab, its Recommended rows.
    func test_librariesPage_listsEachLibraryWithItsRows() {
        let app = launchDemoSettings()

        let libraries = app.buttons["settings.libraries"]
        XCTAssertTrue(libraries.waitForExistence(timeout: 10))
        libraries.tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["settings.libraries.screen"].firstMatch.waitForExistence(timeout: 10)
        )
        XCTAssertTrue(app.descendants(matching: .any)["settings.libraries.showCollections"].firstMatch.exists)
        let showToggles = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'settings.libraries.show.'"))
        XCTAssertTrue(showToggles.firstMatch.waitForExistence(timeout: 10), "Each demo library gets a Show toggle")
        capture(app, "settings-libraries-page")

        let recommended = app.buttons
            .matching(NSPredicate(format: "identifier BEGINSWITH 'settings.libraries.recommended.'")).firstMatch
        XCTAssertTrue(recommended.waitForExistence(timeout: 5), "A library with a Recommended tab links its rows")
        recommended.tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["settings.libraries.recommended.screen"].firstMatch
                .waitForExistence(timeout: 10)
        )
        RunLoop.current.run(until: Date().addingTimeInterval(2))
        capture(app, "settings-library-recommended-rows")
    }

    /// Opens and captures each section of the demo for review: through the section menu on iPhone and the sidebar on
    /// iPad (`select`), so both layouts check every section page.
    func test_demoSections_render() {
        let app = launchDemoSettings()
        capture(app, "settings-demo-kids")
        for (title, section) in [
            ("Playback and audio", "playback"), ("Subtitles", "subtitles"), ("Appearance", "appearance"),
            ("Downloads and storage", "downloads"), ("Accounts and servers", "accounts"), ("Requests", "requests"),
            ("Manage", "manage"), ("Parental controls", "parental"), ("About and legal", "about"),
            ("Kids and content", "kids"),
        ] {
            select(title, section: section, in: app)
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
            capture(app, "settings-demo-\(section)")
        }
    }

    /// Removing the Youtarr connection asks first; Cancel keeps it (settings structure, destructive actions).
    func test_youtarrRemove_asksForConfirmation() throws {
        let app = launchDemoSettings()
        select("Requests", section: "requests", in: app)
        let youtarr = app.buttons["settings.youtarr"]
        XCTAssertTrue(youtarr.waitForExistence(timeout: 10))
        youtarr.tap()

        let remove = app.buttons["youtarr.settings.remove"]
        for _ in 0..<6 where !(remove.exists && remove.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(remove.waitForExistence(timeout: 10))
        guard remove.isEnabled else {
            throw XCTSkip("The sample library has no Youtarr connection to remove")
        }

        remove.tap()
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "Remove must ask first")
        capture(app, "settings-youtarr-remove-confirmation")
        alert.buttons["Cancel"].firstMatch.tap()
        XCTAssertTrue(remove.waitForExistence(timeout: 5))
        XCTAssertTrue(remove.isEnabled, "Cancel keeps the connection")

        remove.tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Remove"].firstMatch.tap()
        XCTAssertTrue(
            app.staticTexts["Youtarr configuration removed."].waitForExistence(timeout: 5),
            "Confirming removes the connection"
        )
    }

    /// Debug builds list Seerr under Requests with its kid preview switch off (seerr-discover.md, step 4). The Seerr
    /// page refuses an address App Transport Security could not reach, without contacting any server.
    func test_requestsListsSeerrWithThePreviewOff() {
        let app = launchSettingsRoute()
        select("Requests", section: "requests", in: app)

        let seerr = app.buttons["settings.seerr"]
        XCTAssertTrue(seerr.waitForExistence(timeout: 10), "Debug builds list Seerr under Requests")
        let preview = app.switches["settings.seerr.preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5), "Debug builds show the Seerr preview switch")
        XCTAssertEqual(preview.value as? String, "0", "Kid Seerr stays off until a parent turns the preview on")
        capture(app, "settings-requests-seerr")

        seerr.tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["settings.seerr.screen"].firstMatch.waitForExistence(timeout: 10),
            "The Seerr page opens inside Settings"
        )
        let address = app.textFields["seerr.settings.address"]
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        let current = address.value as? String
        guard current == nil || current == "" || current == address.placeholderValue else {
            // A saved address belongs to whoever set up this simulator; leave it alone.
            return
        }
        address.tap()
        address.typeText("http://requests.example.com")
        app.buttons["seerr.settings.save"].tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["seerr.settings.address.invalid"].firstMatch.waitForExistence(timeout: 5),
            "Plain http outside the home network is refused"
        )
        capture(app, "settings-seerr-invalid-address")
    }

    /// The sample library never lists Seerr: its settings would be the family's.
    func test_demoRequestsListNoSeerr() {
        let app = launchDemoSettings()
        select("Requests", section: "requests", in: app)
        XCTAssertTrue(app.buttons["settings.youtarr"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["settings.seerr"].exists)
        XCTAssertFalse(app.switches["settings.seerr.preview"].exists)
    }

    /// Deleting one download from Manage Downloads asks first; Cancel keeps it.
    func test_manageDownloadsDelete_asksForConfirmation() throws {
        let app = launchDemoSettings()
        select("Downloads and storage", section: "downloads", in: app)
        let manage = app.buttons["settings.downloads.manage"]
        for _ in 0..<6 where !(manage.exists && manage.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(manage.waitForExistence(timeout: 10))
        manage.tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["settings.downloads.manage.screen"].firstMatch
                .waitForExistence(timeout: 10),
            "Manage Downloads opens inside Settings"
        )

        let deleteButtons = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'downloads.manage.delete.'"))
        guard deleteButtons.firstMatch.waitForExistence(timeout: 10) else {
            throw XCTSkip("The sample library lists no downloads to delete")
        }
        let delete = deleteButtons.firstMatch
        let identifier = delete.identifier
        let countBefore = deleteButtons.count

        delete.tap()
        let alert = app.alerts.firstMatch
        let confirm = alert.buttons["Delete Download"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Deleting a download must ask first")
        capture(app, "settings-manage-downloads-delete-confirmation")
        alert.buttons["Cancel"].firstMatch.tap()
        XCTAssertTrue(app.buttons[identifier].waitForExistence(timeout: 5), "Cancel keeps the download")
        XCTAssertEqual(deleteButtons.count, countBefore)

        app.buttons[identifier].tap()
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: app.buttons[identifier])
        waitForExpectations(timeout: 10)
    }

    // MARK: - Helpers

    /// Chooses a section through the iPhone section menu, or the iPad sidebar row when there is no menu.
    private func select(_ title: String, section: String, in app: XCUIApplication) {
        let menu = app.buttons["settings.sectionMenu"]
        let sidebarRow = app.descendants(matching: .any)["settings.section.\(section)"].firstMatch
        if menu.exists || (!sidebarRow.exists && menu.waitForExistence(timeout: 5)) {
            menu.tap()
            let item = app.buttons[title]
            XCTAssertTrue(item.waitForExistence(timeout: 5))
            item.tap()
        } else {
            XCTAssertTrue(sidebarRow.waitForExistence(timeout: 5), "The sidebar should list \(title)")
            sidebarRow.tap()
        }
        XCTAssertTrue(
            app.descendants(matching: .any)["settings.section.\(section).page"].firstMatch
                .waitForExistence(timeout: 10)
        )
    }

    private func launchDemoSettings() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_MODE"] = "demo"
        app.launch()
        XCTAssertTrue(
            app.descendants(matching: .any)["home.hub.moviesAndTV"].waitForExistence(timeout: 30),
            "Demo mode should open Home"
        )
        let settingsButton = app.buttons["home.header.settings"]
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 10))
        settingsButton.tap()
        XCTAssertTrue(app.staticTexts["parentalGate.title"].waitForExistence(timeout: 10))
        unlockGate(app)
        XCTAssertTrue(page(.kids, in: app).waitForExistence(timeout: 10), "Unlocking shows Settings")
        return app
    }

    private enum Section: String {
        case kids, subtitles, appearance, about
    }

    private func page(_ section: Section, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["settings.section.\(section.rawValue).page"].firstMatch
    }

    private func launchSettingsRoute() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_SCREEN"] = "settings"
        app.launch()
        return app
    }

    /// The demo library's parent PIN (`DemoPreferences`), or the math challenge when no PIN is set.
    private func unlockGate(_ app: XCUIApplication) {
        let pinField = app.secureTextFields["parentalGate.numberEntry"]
        let challenge = app.staticTexts["parentalGate.challenge"]
        XCTAssertTrue(
            pinField.waitForExistence(timeout: 5) || challenge.exists,
            "Settings opens behind the PIN or the math challenge"
        )
        if pinField.exists {
            pinField.tap()
            pinField.typeText("2468")
        } else {
            let operands = challenge.label
                .split(whereSeparator: { !$0.isNumber })
                .compactMap { Int($0) }
            XCTAssertEqual(operands.count, 2, "Unexpected challenge: \(challenge.label)")
            let field = app.textFields.firstMatch
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            field.tap()
            field.typeText(String(operands.reduce(1, *)))
        }
        let unlock = app.buttons["parentalGate.unlock"]
        if unlock.exists, unlock.isHittable {
            unlock.tap()
        } else {
            app.buttons["Done"].firstMatch.tap()
        }
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
