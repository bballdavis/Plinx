import XCTest

/// Developer tools for driving the Apple TV app with the Siri Remote alone. Both are skipped unless the host supplies
/// their environment (`TEST_RUNNER_` prefixed, which `xcodebuild` passes to the test runner without the prefix).
///
/// `test_remoteWalk` replays a scripted walk against the credential-free demo library and captures a screenshot plus
/// the focused element after each press, e.g.
///
///     TEST_RUNNER_PLINX_REMOTE_WALK="down,right,select,wait,menu" \
///       xcodebuild test-without-building ... \
///       -only-testing:PlinxTVUITests/AppleTVRemoteWalkUITests/test_remoteWalk
///
/// Steps: up, down, left, right, select, menu, playPause, home, hold (long Select), wait (1.5s). Set
/// TEST_RUNNER_PLINX_REMOTE_WALK_DIR to also write each screenshot to a simulator-host directory as it is taken.
///
/// `test_remoteDriver` takes commands from the host while it runs, so a walk can be steered by what each screen
/// shows. See `RemoteDriver` and docs/development/ui-testing.md, "Apple TV Remote driver".
final class AppleTVRemoteWalkUITests: XCTestCase {
    func test_remoteWalk() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let script = environment["PLINX_REMOTE_WALK"], !script.isEmpty else {
            throw XCTSkip("Set TEST_RUNNER_PLINX_REMOTE_WALK to run a remote walk.")
        }

        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_MODE"] = "demo"
        app.launch()

        XCTAssertTrue(
            app.buttons["main.tab.home"].waitForExistence(timeout: 30),
            "Demo mode should reach the browsing shell"
        )
        sleep(2)
        record(app, step: 0, label: "start")

        let steps = script.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        for (index, step) in steps.enumerated() {
            switch step {
            case "up": XCUIRemote.shared.press(.up)
            case "down": XCUIRemote.shared.press(.down)
            case "left": XCUIRemote.shared.press(.left)
            case "right": XCUIRemote.shared.press(.right)
            case "select": XCUIRemote.shared.press(.select)
            case "menu": XCUIRemote.shared.press(.menu)
            case "playPause": XCUIRemote.shared.press(.playPause)
            case "home": XCUIRemote.shared.press(.home)
            case "hold": XCUIRemote.shared.press(.select, forDuration: 1.2)
            case "wait": Thread.sleep(forTimeInterval: 1.5)
            default: XCTFail("Unknown remote step \(step)")
            }
            Thread.sleep(forTimeInterval: 0.9)
            record(app, step: index + 1, label: step)
        }
    }

    /// Interactive Siri Remote driver: launches the app as the host asks and presses Remote buttons on command, so a
    /// person or script can walk any screen and capture it. Skipped unless TEST_RUNNER_PLINX_REMOTE_DRIVER_DIR names a
    /// simulator-host directory. It ends on `quit`, or after TEST_RUNNER_PLINX_REMOTE_DRIVER_IDLE seconds (default
    /// 1800) without a command.
    func test_remoteDriver() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let directory = environment["PLINX_REMOTE_DRIVER_DIR"], !directory.isEmpty else {
            throw XCTSkip("Set TEST_RUNNER_PLINX_REMOTE_DRIVER_DIR to drive the app from the host.")
        }
        continueAfterFailure = true
        let idleLimit = TimeInterval(environment["PLINX_REMOTE_DRIVER_IDLE"] ?? "") ?? 1800
        RemoteDriver(directory: URL(fileURLWithPath: directory), idleLimit: idleLimit).run()
    }

    private func record(_ app: XCUIApplication, step: Int, label: String) {
        let focused = app.descendants(matching: .any)
            .matching(NSPredicate(format: "hasFocus == true"))
            .firstMatch
        let focusDescription = focused.exists
            ? "\(focused.elementType.rawValue) id=\(focused.identifier) label=\(focused.label)"
            : "none"
        print("PLINX_WALK step=\(step) action=\(label) focus=\(focusDescription)")

        let screenshot = XCUIScreen.main.screenshot()
        let name = String(format: "walk-%02d-%@", step, label)
        if let directory = ProcessInfo.processInfo.environment["PLINX_REMOTE_WALK_DIR"] {
            try? screenshot.pngRepresentation.write(to: URL(fileURLWithPath: directory).appendingPathComponent("\(name).png"))
        }
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

/// The host writes a batch of commands, one per line, to `<dir>/command` (write a temporary file and rename it, so
/// the driver never reads half a batch). The driver deletes it, runs the batch, and answers in `<dir>/response`,
/// which the host reads and deletes before sending the next batch. Every response ends with the focused element.
///
///     launch [KEY=VALUE ...] [-argument value ...]   relaunch with --ui-testing --disable-animations, plus these
///     press up|down|left|right|select|menu|playPause|home [count]
///     hold [seconds]                                 long Select (default 1.2s)
///     wait <seconds>
///     shot <relative/name>                           screenshot to <dir>/shots/<relative/name>.png
///     tree [name]                                    accessibility hierarchy to <dir>/<name>.txt (default tree)
///     find <identifier>                              exists, focus, frame, label and value of that element
///     focus                                          the focused element
///     quit
///
/// Only Remote presses reach the app; nothing taps, types or changes the app's state another way.
private final class RemoteDriver {
    private let directory: URL
    private let idleLimit: TimeInterval
    private var app = XCUIApplication()
    private let fileManager = FileManager.default

    init(directory: URL, idleLimit: TimeInterval) {
        self.directory = directory
        self.idleLimit = idleLimit
    }

    func run() {
        let commandURL = directory.appendingPathComponent("command")
        var lastCommand = Date()
        print("PLINX_DRIVER ready dir=\(directory.path)")
        while true {
            guard let batch = try? String(contentsOf: commandURL, encoding: .utf8) else {
                if Date().timeIntervalSince(lastCommand) > idleLimit {
                    print("PLINX_DRIVER idle limit reached")
                    return
                }
                Thread.sleep(forTimeInterval: 0.2)
                continue
            }
            try? fileManager.removeItem(at: commandURL)
            lastCommand = Date()
            var lines: [String] = []
            var quit = false
            for line in batch.split(separator: "\n") {
                let words = line.split(separator: " ").map(String.init)
                guard let verb = words.first else { continue }
                if verb == "quit" {
                    quit = true
                    break
                }
                lines.append("> \(line)")
                lines.append(contentsOf: perform(verb, Array(words.dropFirst())))
            }
            lines.append("focus: \(focusDescription())")
            respond(lines.joined(separator: "\n"))
            if quit {
                return
            }
        }
    }

    private func perform(_ verb: String, _ arguments: [String]) -> [String] {
        switch verb {
        case "launch":
            app.terminate()
            app = XCUIApplication()
            app.launchArguments = ["--ui-testing", "--disable-animations"]
            var index = 0
            while index < arguments.count {
                let argument = arguments[index]
                if argument.hasPrefix("-"), index + 1 < arguments.count {
                    app.launchArguments += [argument, arguments[index + 1]]
                    index += 2
                    continue
                }
                let pair = argument.split(separator: "=", maxSplits: 1).map(String.init)
                if pair.count == 2 {
                    app.launchEnvironment[pair[0]] = pair[1]
                }
                index += 1
            }
            app.launch()
            return ["launched args=\(app.launchArguments) env=\(app.launchEnvironment)"]
        case "press":
            guard let name = arguments.first, let button = Self.button(named: name) else {
                return ["unknown button \(arguments)"]
            }
            let count = arguments.count > 1 ? Int(arguments[1]) ?? 1 : 1
            for _ in 0..<max(count, 1) {
                XCUIRemote.shared.press(button)
                Thread.sleep(forTimeInterval: 0.35)
            }
            return []
        case "hold":
            let seconds = TimeInterval(arguments.first ?? "") ?? 1.2
            XCUIRemote.shared.press(.select, forDuration: seconds)
            return []
        case "wait":
            Thread.sleep(forTimeInterval: TimeInterval(arguments.first ?? "") ?? 1)
            return []
        case "shot":
            let name = arguments.first ?? "shot-\(Int(Date().timeIntervalSince1970))"
            let url = directory.appendingPathComponent("shots").appendingPathComponent("\(name).png")
            try? fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            do {
                try XCUIScreen.main.screenshot().pngRepresentation.write(to: url)
                return ["saved \(url.path)"]
            } catch {
                return ["could not save \(url.path): \(error)"]
            }
        case "tree":
            let url = directory.appendingPathComponent("\(arguments.first ?? "tree").txt")
            try? app.debugDescription.write(to: url, atomically: true, encoding: .utf8)
            return ["tree \(url.path)"]
        case "find":
            let identifier = arguments.joined(separator: " ")
            let element = app.descendants(matching: .any)[identifier].firstMatch
            guard element.exists else {
                return ["\(identifier): missing"]
            }
            return ["\(identifier): " + describe(element)]
        case "focus":
            return []
        default:
            return ["unknown command \(verb)"]
        }
    }

    private static func button(named name: String) -> XCUIRemote.Button? {
        switch name {
        case "up": .up
        case "down": .down
        case "left": .left
        case "right": .right
        case "select": .select
        case "menu": .menu
        case "playPause": .playPause
        case "home": .home
        default: nil
        }
    }

    private func focusDescription() -> String {
        guard app.state == .runningForeground else {
            return "app not in the foreground"
        }
        let focused = app.descendants(matching: .any)
            .matching(NSPredicate(format: "hasFocus == true"))
            .firstMatch
        return focused.exists ? describe(focused) : "none"
    }

    private func describe(_ element: XCUIElement) -> String {
        let frame = element.frame
        return "type=\(element.elementType.rawValue) id=\(element.identifier) label=\(element.label) "
            + "value=\(element.value.map { "\($0)" } ?? "nil") focus=\(element.hasFocus) "
            + "frame=(\(Int(frame.minX)),\(Int(frame.minY)),\(Int(frame.width)),\(Int(frame.height)))"
    }

    private func respond(_ text: String) {
        let temporary = directory.appendingPathComponent("response.tmp")
        let response = directory.appendingPathComponent("response")
        try? text.write(to: temporary, atomically: true, encoding: .utf8)
        try? fileManager.removeItem(at: response)
        try? fileManager.moveItem(at: temporary, to: response)
    }
}
