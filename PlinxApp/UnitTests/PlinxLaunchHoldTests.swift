@testable import Plinx
import XCTest

/// The launch loading screen (`PlinxLaunchHold`): Plinx loading stays up until a server answers, a definitive failure,
/// or the five-second grace period, so a family never sees an offline screen while the app is still starting.
@MainActor
final class PlinxLaunchHoldTests: XCTestCase {
    /// A clock the test advances by hand.
    @MainActor
    private final class ManualClock {
        private(set) var requested: [Duration] = []
        private var waiting: [CheckedContinuation<Void, Never>] = []

        func sleep(_ duration: Duration) async {
            requested.append(duration)
            await withCheckedContinuation { waiting.append($0) }
        }

        /// Lets every pending sleep finish.
        func advance() {
            let continuations = waiting
            waiting = []
            continuations.forEach { $0.resume() }
        }
    }

    private func snapshot(
        _ status: SessionManager.Status,
        network: Bool = true,
        reachable: Bool = false,
        serverToTry: Bool = true,
        startingSession: Bool = false
    ) -> PlinxLaunchHold.Snapshot {
        PlinxLaunchHold.Snapshot(
            status: status,
            hasNetworkPath: network,
            hasReachableServer: reachable,
            hasServerToTry: serverToTry,
            isStartingSession: startingSession
        )
    }

    private func makeHold() async -> (PlinxLaunchHold, ManualClock) {
        let clock = ManualClock()
        let hold = PlinxLaunchHold(gracePeriod: .seconds(5), sleep: { await clock.sleep($0) })
        hold.start()
        for _ in 0 ..< 50 where clock.requested.isEmpty {
            await Task.yield()
        }
        XCTAssertEqual(clock.requested, [.seconds(5)], "The grace period is five seconds")
        return (hold, clock)
    }

    private func settle() async {
        for _ in 0 ..< 20 {
            await Task.yield()
        }
    }

    func test_defaultGracePeriodIsFiveSeconds() {
        XCTAssertEqual(PlinxLaunchHold.defaultGracePeriod, .seconds(5))
    }

    // MARK: - Connects in time

    func test_serverAnsweringInTime_goesStraightToHomeWithoutOfflineUI() async {
        let (hold, clock) = await makeHold()
        XCTAssertTrue(hold.isHolding)

        hold.update(snapshot(.hydrating))
        XCTAssertTrue(hold.isHolding)
        // Ready before any server answered: on iPhone and iPad a server counts as ready from local state, and its
        // first failed probe would show the offline Downloads root. The launch keeps loading instead.
        hold.update(snapshot(.ready))
        XCTAssertTrue(hold.isHolding, "Ready but not answered yet: still loading, no offline screen")

        hold.update(snapshot(.ready, reachable: true))
        XCTAssertEqual(hold.outcome, .connected)

        clock.advance()
        await settle()
        XCTAssertEqual(hold.outcome, .connected, "The grace period no longer changes the outcome")
    }

    // MARK: - Never connects

    func test_serverNeverAnswering_holdsUntilTheGracePeriodThenFallsThrough() async {
        let (hold, clock) = await makeHold()
        hold.update(snapshot(.ready))
        // The first attempt failed while the device has a network: its retry may still connect, so keep waiting.
        hold.update(snapshot(.ready, serverToTry: true))
        await settle()
        XCTAssertTrue(hold.isHolding, "An unreachable server with a network path is not a definitive failure")

        clock.advance()
        await settle()
        XCTAssertEqual(hold.outcome, .gracePeriodEnded, "After five seconds the offline behavior takes over")
    }

    // MARK: - Fails fast

    func test_noNetworkAtAll_fallsThroughWithoutWaitingForTheGracePeriod() async {
        let (hold, clock) = await makeHold()
        hold.update(snapshot(.ready, network: false))
        XCTAssertEqual(hold.outcome, .failed, "No network path is definitive: the downloads show at once")
        XCTAssertEqual(clock.requested.count, 1)
    }

    func test_nothingLeftToTry_fallsThroughAtOnce() async {
        let (hold, _) = await makeHold()
        hold.update(snapshot(.ready, serverToTry: false))
        XCTAssertEqual(hold.outcome, .failed)
    }

    func test_failedUpdate_fallsThroughAtOnce() async {
        let (hold, _) = await makeHold()
        hold.update(snapshot(.migrationFailed, network: false))
        XCTAssertEqual(hold.outcome, .failed)
    }

    func test_signInOrProfileChoice_showsAtOnce() async {
        for status in [SessionManager.Status.needsAccount, .needsProfileSelection] {
            let (hold, _) = await makeHold()
            hold.update(snapshot(status))
            XCTAssertEqual(hold.outcome, .needsPerson, "\(status)")
        }
    }

    // MARK: - After launch

    func test_connectionLostAfterLaunch_neverBringsTheHoldBack() async {
        let (hold, _) = await makeHold()
        hold.update(snapshot(.ready, reachable: true))
        hold.update(snapshot(.ready, network: false))
        hold.update(snapshot(.hydrating))
        XCTAssertEqual(hold.outcome, .connected, "Mid-session changes keep today's immediate behavior")
        XCTAssertFalse(hold.isHolding)
    }

    func test_sessionStartedInTheBackground_holdsUntilItEnds() async {
        let (hold, _) = await makeHold()
        hold.beginSessionStart()
        hold.update(snapshot(.needsAccount))
        XCTAssertTrue(hold.isHolding, "The sample library is starting: sign-in never flashes")
        hold.update(snapshot(.ready, reachable: true))
        XCTAssertTrue(hold.isHolding)
        hold.endSessionStart()
        XCTAssertEqual(hold.outcome, .connected)
    }

    // MARK: - Decision table

    func test_decision() {
        XCTAssertEqual(PlinxLaunchHold.decision(for: snapshot(.hydrating, network: false)), .holding)
        XCTAssertEqual(PlinxLaunchHold.decision(for: snapshot(.ready)), .holding)
        XCTAssertEqual(PlinxLaunchHold.decision(for: snapshot(.ready, reachable: true)), .connected)
        XCTAssertEqual(PlinxLaunchHold.decision(for: snapshot(.ready, network: false, reachable: true)), .connected)
        XCTAssertEqual(PlinxLaunchHold.decision(for: snapshot(.ready, network: false)), .failed)
        XCTAssertEqual(PlinxLaunchHold.decision(for: snapshot(.ready, serverToTry: false)), .failed)
        XCTAssertEqual(PlinxLaunchHold.decision(for: snapshot(.migrationFailed)), .failed)
        XCTAssertEqual(PlinxLaunchHold.decision(for: snapshot(.needsAccount)), .needsPerson)
        XCTAssertEqual(PlinxLaunchHold.decision(for: snapshot(.needsAccount, startingSession: true)), .holding)
    }
}
