import XCTest

/// Settings > Manage on iPhone and iPad (docs/product/settings-structure.md, "Manage"), on the sample library. The
/// App Review sample does not own its server, so Manage explains itself; the Debug-only admin fixture
/// (`PLINX_UI_TEST_MANAGE=admin`) owns it, so Manage lists it with administrator rights and the sample server accepts
/// the management calls without changing anything. Delete, Unmatch and Empty Trash confirm first, then ask for the
/// parent PIN (the sample PIN is 2468).
final class ManageUITests: XCTestCase {
    private let samplePIN = "2468"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    func test_sampleLibraryExplainsThatNothingCanBeManaged() {
        let app = launchManage(admin: false)

        XCTAssertTrue(element("manage.empty", in: app).waitForExistence(timeout: 10), "Manage explains why it is empty")
        XCTAssertFalse(element("manage.server.plinx-demo-library", in: app).exists)
        capture(app, "manage-empty")
    }

    func test_adminFixture_listsTheServerAndItsLibraryActions() {
        let app = launchManage(admin: true)

        let server = app.buttons["manage.server.plinx-demo-library"]
        XCTAssertTrue(server.waitForExistence(timeout: 20), "Manage lists the server the account administers")
        capture(app, "manage-servers")
        server.tap()
        XCTAssertTrue(element("manage.server.page", in: app).waitForExistence(timeout: 10))

        let library = app.buttons["manage.library.1"]
        XCTAssertTrue(library.waitForExistence(timeout: 15), "The server page lists its movie library")
        capture(app, "manage-server-page")
        library.tap()
        XCTAssertTrue(element("manage.library.page", in: app).waitForExistence(timeout: 10))
        for action in ["scan", "refreshMetadata", "analyze", "emptyTrash"] {
            XCTAssertTrue(app.buttons["manage.library.action.\(action)"].exists, "The library offers \(action)")
        }
        capture(app, "manage-library-page")

        // Scan asks first, then runs without a PIN.
        app.buttons["manage.library.action.scan"].tap()
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "Scan asks first")
        alert.buttons["Scan Library Files"].firstMatch.tap()
        XCTAssertFalse(element("managePIN.screen", in: app).waitForExistence(timeout: 2), "Scan needs no PIN")

        // Empty Trash asks first, then for the PIN; a wrong PIN is refused.
        app.buttons["manage.library.action.emptyTrash"].tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "Empty Trash asks first")
        alert.buttons["Empty Trash"].firstMatch.tap()
        XCTAssertTrue(element("managePIN.screen", in: app).waitForExistence(timeout: 10), "Then asks for the PIN")
        enterPIN("0000", in: app)
        XCTAssertTrue(element("managePIN.message", in: app).waitForExistence(timeout: 5), "A wrong PIN is refused")
        capture(app, "manage-empty-trash-wrong-pin")
        enterPIN(samplePIN, in: app)
        XCTAssertTrue(
            waitForAbsence(of: element("managePIN.screen", in: app), timeout: 10),
            "The right PIN closes the prompt and runs Empty Trash"
        )
    }

    func test_adminFixture_findsATitleAndDeletesItWithConfirmationThenPIN() {
        let app = launchManage(admin: true)
        let title = openTitle("Moonbound", id: "moonbound", in: app)
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        capture(app, "manage-title-page")
        XCTAssertFalse(app.buttons["Play"].exists, "The Manage page never plays")
        // In the page's order, top to bottom: on a short iPhone the last actions are below the fold, and the list
        // only makes a row once it scrolls in.
        for action in ["refreshMetadata", "fixMatch", "unmatch", "delete"] {
            XCTAssertTrue(reveal(app.buttons["manage.title.action.\(action)"], in: app), "The title offers \(action)")
        }

        // Unmatch asks first, then for the PIN; Cancel leaves the title as it was.
        let unmatch = app.buttons["manage.title.action.unmatch"]
        XCTAssertTrue(reveal(unmatch, in: app))
        unmatch.tap()
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "Unmatch asks first")
        alert.buttons["Unmatch"].firstMatch.tap()
        XCTAssertTrue(element("managePIN.screen", in: app).waitForExistence(timeout: 10), "Then asks for the PIN")
        capture(app, "manage-unmatch-pin")
        app.buttons["managePIN.cancel"].tap()
        XCTAssertTrue(waitForAbsence(of: element("managePIN.screen", in: app), timeout: 10))

        // Delete shows its impact first, then asks for the PIN in the same modal.
        let delete = app.buttons["manage.title.action.delete"]
        XCTAssertTrue(reveal(delete, in: app))
        delete.tap()
        let confirm = app.buttons["media.manage.delete.confirm"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 10), "Delete asks first, with its impact")
        XCTAssertTrue(waitForEnabled(confirm, timeout: 10))
        capture(app, "manage-delete-impact")
        confirm.tap()
        XCTAssertTrue(element("managePIN.screen", in: app).waitForExistence(timeout: 10), "Then asks for the PIN")
        enterPIN("1111", in: app)
        XCTAssertTrue(element("managePIN.message", in: app).waitForExistence(timeout: 5), "A wrong PIN is refused")
        enterPIN(samplePIN, in: app)
        XCTAssertTrue(
            element("manage.title.deleted", in: app).waitForExistence(timeout: 15),
            "The right PIN deletes the title"
        )
        capture(app, "manage-title-deleted")
    }

    /// The admin fixture owns its server, yet kid mode still offers no Manage entry on cards.
    func test_adminFixture_kidModeOffersNoManageEntry() {
        let app = launchDemo(admin: true)
        let card = app.buttons.matching(identifier: "home.card.moviesAndTV.0")
            .matching(NSPredicate(format: "label == %@", "Moonbound")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10), "Home should show the sample movie card")
        card.press(forDuration: 0.8)
        XCTAssertTrue(app.buttons["quickAction.option.go-details"].waitForExistence(timeout: 10))
        for title in ["Manage", "Unmatch", "Delete from Server", "Empty Trash", "Refresh Metadata"] {
            XCTAssertFalse(app.buttons[title].exists, "Kid mode must not offer \(title), even on an administered server")
        }
    }

    // MARK: - Helpers

    private func launchDemo(admin: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_MODE"] = "demo"
        if admin {
            app.launchEnvironment["PLINX_UI_TEST_MANAGE"] = "admin"
        }
        app.launch()
        XCTAssertTrue(
            app.descendants(matching: .any)["home.hub.moviesAndTV"].waitForExistence(timeout: 30),
            "Demo mode should open Home"
        )
        return app
    }

    private func launchManage(admin: Bool) -> XCUIApplication {
        let app = launchDemo(admin: admin)
        let settingsButton = app.buttons["home.header.settings"]
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 10))
        settingsButton.tap()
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

        let menu = app.buttons["settings.sectionMenu"]
        if menu.waitForExistence(timeout: 5) {
            menu.tap()
            let item = app.buttons["Manage"]
            XCTAssertTrue(item.waitForExistence(timeout: 5), "The section menu lists Manage")
            item.tap()
        } else {
            element("settings.section.manage", in: app).tap()
        }
        XCTAssertTrue(element("settings.section.manage.page", in: app).waitForExistence(timeout: 10))
        return app
    }

    /// Opens the server, finds `title` and opens its Manage page.
    private func openTitle(_ title: String, id: String, in app: XCUIApplication) -> XCUIElement {
        let server = app.buttons["manage.server.plinx-demo-library"]
        XCTAssertTrue(server.waitForExistence(timeout: 20))
        server.tap()
        let search = app.textFields["manage.search"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()
        search.typeText(title + "\n")
        let result = app.buttons["manage.result.\(id)"]
        XCTAssertTrue(result.waitForExistence(timeout: 15), "Find a Title lists \(title)")
        capture(app, "manage-search-results")
        result.tap()
        return element("manage.title.page", in: app)
    }

    /// Scrolls the page until `element` can be tapped and reports whether it can. A row below the fold does not exist
    /// until the list scrolls it in, so a missing row means scrolling down; one that exists off screen is scrolled
    /// toward.
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) -> Bool {
        for _ in 0..<6 where !(element.exists && element.isHittable) {
            if element.exists, element.frame.midY < app.frame.midY {
                app.swipeDown()
            } else {
                app.swipeUp()
            }
        }
        return element.exists && element.isHittable
    }

    private func enterPIN(_ pin: String, in app: XCUIApplication) {
        let field = app.secureTextFields["managePIN.numberEntry"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(pin)
        app.buttons["managePIN.confirm"].tap()
    }

    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    private func waitForAbsence(of element: XCUIElement, timeout: TimeInterval) -> Bool {
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: element)
        return XCTWaiter().wait(for: [gone], timeout: timeout) == .completed
    }

    private func waitForEnabled(_ element: XCUIElement, timeout: TimeInterval) -> Bool {
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == true"), object: element)
        return XCTWaiter().wait(for: [enabled], timeout: timeout) == .completed
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
