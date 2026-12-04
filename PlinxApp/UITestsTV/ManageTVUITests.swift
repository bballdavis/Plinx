import XCTest

/// Settings > Manage with the Siri Remote (docs/product/settings-structure.md, "Manage"): the section sits in the
/// sidebar, and on the Debug-only admin fixture (`PLINX_UI_TEST_MANAGE=admin`) the server, a library, its actions and
/// the parent PIN prompt of Empty Trash are each reachable with the Remote alone.
final class ManageTVUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func test_manageSection_isListedAndExplainsWhenNothingCanBeManaged() {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_SCREEN"] = "settingsNavigation"
        app.launch()

        let kids = app.buttons["settings.section.kids"]
        let manage = app.buttons["settings.section.manage"]
        assertFocused(kids, timeout: 8)
        for _ in 0..<8 where !manage.hasFocus {
            XCUIRemote.shared.press(.down)
        }
        assertFocused(manage)
        XCTAssertTrue(element("settings.section.manage.page", in: app).waitForExistence(timeout: 8))
        XCTAssertTrue(element("manage.empty", in: app).exists, "With no session, Manage explains itself")
        capture("tvOS-manage-empty")
    }

    func test_adminFixture_manageIsReachableWithTheRemote() {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_MODE"] = "demo"
        app.launchEnvironment["PLINX_UI_TEST_MANAGE"] = "admin"
        app.launch()
        XCTAssertTrue(app.buttons["main.tab.home"].waitForExistence(timeout: 30), "Demo mode reaches the shell")

        // Settings, behind the sample PIN.
        let settingsTab = app.buttons["main.tab.settings"]
        for _ in 0..<6 where !settingsTab.hasFocus {
            XCUIRemote.shared.press(.up)
            XCUIRemote.shared.press(.right)
        }
        assertFocused(settingsTab)
        XCUIRemote.shared.press(.select)
        enterPIN("2468", prefix: "parentalGate", submit: "parentalGate.unlock", in: app)

        // The sidebar's Manage section, then the server.
        let manage = app.buttons["settings.section.manage"]
        assertFocused(app.buttons["settings.section.kids"], timeout: 10)
        for _ in 0..<8 where !manage.hasFocus {
            XCUIRemote.shared.press(.down)
        }
        assertFocused(manage)
        XCUIRemote.shared.press(.right)
        let server = app.buttons["manage.server.plinx-demo-library"]
        assertFocused(server, timeout: 15)
        capture("tvOS-manage-servers")
        XCUIRemote.shared.press(.select)

        // The server page: Find a Title first, then the libraries.
        XCTAssertTrue(element("manage.server.page", in: app).waitForExistence(timeout: 10))
        let library = app.buttons["manage.library.1"]
        XCTAssertTrue(library.waitForExistence(timeout: 15))
        for _ in 0..<4 where !library.hasFocus {
            XCUIRemote.shared.press(.down)
        }
        assertFocused(library)
        capture("tvOS-manage-server-page")
        XCUIRemote.shared.press(.select)

        // The library page: every action is a focusable row; Empty Trash asks first, then for the PIN.
        let scan = app.buttons["manage.library.action.scan"]
        let emptyTrash = app.buttons["manage.library.action.emptyTrash"]
        assertFocused(scan, timeout: 10)
        for _ in 0..<4 where !emptyTrash.hasFocus {
            XCUIRemote.shared.press(.down)
        }
        assertFocused(emptyTrash)
        capture("tvOS-manage-library-page")
        XCUIRemote.shared.press(.select)
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "Empty Trash asks first")
        let confirm = alert.buttons["Empty Trash"].firstMatch
        moveFocus(to: confirm, in: alert)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(element("managePIN.screen", in: app).waitForExistence(timeout: 10), "Then asks for the PIN")
        capture("tvOS-manage-pin")
        XCTAssertFalse(app.buttons["managePIN.confirm"].exists, "The digit pad's Confirm key is the only Confirm")

        // Menu on the PIN pad closes it and puts the focus back on Empty Trash, not on the Settings sidebar.
        XCUIRemote.shared.press(.menu)
        assertFocused(emptyTrash, timeout: 10)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "Empty Trash asks again")
        moveFocus(to: alert.buttons["Empty Trash"].firstMatch, in: alert)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(element("managePIN.screen", in: app).waitForExistence(timeout: 10))
        enterPIN("2468", prefix: "managePIN", submit: "managePIN.unlock", in: app)
        let gone = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"),
            object: element("managePIN.screen", in: app)
        )
        XCTAssertEqual(XCTWaiter.wait(for: [gone], timeout: 10), .completed, "The right PIN runs Empty Trash")
    }

    /// Menu in the Settings sidebar closes Settings and leaves the focus on the shell's tab for the page underneath,
    /// never on nothing until the next press.
    func test_menuInSettingsSidebar_closesSettingsAndFocusesTheShellTab() {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_MODE"] = "demo"
        app.launch()
        let home = app.buttons["main.tab.home"]
        XCTAssertTrue(home.waitForExistence(timeout: 30), "Demo mode reaches the shell")

        let settingsTab = app.buttons["main.tab.settings"]
        for _ in 0..<6 where !settingsTab.hasFocus {
            XCUIRemote.shared.press(.up)
            XCUIRemote.shared.press(.right)
        }
        assertFocused(settingsTab)
        XCUIRemote.shared.press(.select)
        enterPIN("2468", prefix: "parentalGate", submit: "parentalGate.unlock", in: app)
        assertFocused(app.buttons["settings.section.kids"], timeout: 10)

        XCUIRemote.shared.press(.menu)
        assertFocused(home, timeout: 8)
    }

    // MARK: - Helpers

    /// Types `pin` on the digit pad (1 2 3 / 4 5 6 / 7 8 9 / delete 0 submit), starting from the focused 1 key.
    private func enterPIN(_ pin: String, prefix: String, submit: String, in app: XCUIApplication) {
        let rows: [[String]] = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["delete", "0", "submit"]]
        func position(of key: String) -> (row: Int, column: Int) {
            for (row, keys) in rows.enumerated() {
                if let column = keys.firstIndex(of: key) {
                    return (row, column)
                }
            }
            return (0, 0)
        }
        assertFocused(app.buttons["\(prefix).key.1"], timeout: 10)
        var current = (row: 0, column: 0)
        for key in pin.map(String.init) + ["submit"] {
            let target = position(of: key)
            moveFocus(from: current, to: target)
            current = target
            let identifier = key == "submit" ? submit : "\(prefix).key.\(key)"
            assertFocused(app.buttons[identifier])
            XCUIRemote.shared.press(.select)
        }
    }

    private func moveFocus(from source: (row: Int, column: Int), to destination: (row: Int, column: Int)) {
        let vertical: XCUIRemote.Button = destination.row > source.row ? .down : .up
        for _ in 0..<abs(destination.row - source.row) {
            XCUIRemote.shared.press(vertical)
        }
        let horizontal: XCUIRemote.Button = destination.column > source.column ? .right : .left
        for _ in 0..<abs(destination.column - source.column) {
            XCUIRemote.shared.press(horizontal)
        }
    }

    /// The system alert focuses Cancel first and places its buttons by count: two side by side, more in a column.
    /// Steps from the focused button toward `button` by their frames, then requires that `button` has focus, so
    /// Select never lands on Cancel by accident. Buttons whose frames overlap give no direction: the test fails
    /// there rather than guess one.
    private func moveFocus(to button: XCUIElement, in alert: XCUIElement) {
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        for _ in 0..<4 where !button.hasFocus {
            let focused = alert.buttons.matching(NSPredicate(format: "hasFocus == true")).firstMatch
            guard focused.waitForExistence(timeout: 2) else { break }
            let from = focused.frame
            let to = button.frame
            let direction: XCUIRemote.Button
            if to.minX >= from.maxX {
                direction = .right
            } else if to.maxX <= from.minX {
                direction = .left
            } else if to.minY >= from.maxY {
                direction = .down
            } else if to.maxY <= from.minY {
                direction = .up
            } else {
                XCTFail("\(focused.label) and \(button.label) overlap: no Remote direction leads from one to the other")
                return
            }
            XCUIRemote.shared.press(direction)
        }
        assertFocused(button)
    }

    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    private func assertFocused(
        _ element: XCUIElement,
        timeout: TimeInterval = 5,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), file: file, line: line)
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hasFocus == true"), object: element)
        XCTAssertEqual(
            XCTWaiter.wait(for: [expectation], timeout: timeout),
            .completed,
            "Expected \(element.identifier) to have focus",
            file: file,
            line: line
        )
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
