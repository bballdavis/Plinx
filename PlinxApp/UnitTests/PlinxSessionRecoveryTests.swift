@testable import Plinx
import XCTest

/// When the session root repeats work that failed while the device was locked
/// or offline (`PlinxSessionRecovery`). Adapted from pre-fork Plinx's
/// `PlinxSessionRootPolicyTests` launch-recheck and reconnect rules: the
/// session check runs again only from a failed state, never while it is
/// running, usable, or waiting on a choice only a person can make.
@MainActor
final class PlinxSessionRecoveryTests: XCTestCase {
    private func rehydrates(
        _ status: SessionManager.Status,
        player: Bool = false,
        network: Bool = true
    ) -> Bool {
        PlinxSessionRecovery.shouldRehydrate(status: status, isPresentingPlayer: player, hasNetworkPath: network)
    }

    func test_onlyAFailedUpdateWithANetworkPathRunsTheSessionCheckAgain() {
        XCTAssertTrue(rehydrates(.migrationFailed))
    }

    func test_sessionCheckIsNotRepeatedWhileRunningUsableOrWaitingOnAChoice() {
        // Repeating it during account setup or profile selection would
        // replace the screen a parent or child is using.
        for status in [SessionManager.Status.hydrating, .ready, .needsAccount, .needsProfileSelection] {
            for player in [false, true] {
                for network in [false, true] {
                    XCTAssertFalse(rehydrates(status, player: player, network: network), "\(status)")
                }
            }
        }
    }

    func test_failedUpdateWaitsForTheNetwork() {
        // Offline, the update cannot reach plex.tv; the offline Downloads
        // root stays until the network returns.
        XCTAssertFalse(rehydrates(.migrationFailed, network: false))
    }

    func test_failedUpdateIsNeverRetriedUnderThePlayer() {
        // Hydrating swaps the root and the download owners under a video
        // playing from offline Downloads; the retry waits until it closes.
        XCTAssertFalse(rehydrates(.migrationFailed, player: true))
    }

    // MARK: - Apple TV recovery card

    func test_recoveryCardWaitsWhileAnythingIsConnecting() {
        XCTAssertFalse(PlinxSessionRecovery.showsServerRecovery(
            enabledSessionStatuses: [.unreachable],
            hasUnavailableLink: true,
            isConnecting: true
        ))
        XCTAssertFalse(PlinxSessionRecovery.showsServerRecovery(
            enabledSessionStatuses: [],
            hasUnavailableLink: true,
            isConnecting: true
        ))
    }

    func test_recoveryCardShowsWhenEveryServerIsUnreachable() {
        XCTAssertTrue(PlinxSessionRecovery.showsServerRecovery(
            enabledSessionStatuses: [.unreachable, .unreachable],
            hasUnavailableLink: false,
            isConnecting: false
        ))
        XCTAssertFalse(
            PlinxSessionRecovery.showsServerRecovery(
                enabledSessionStatuses: [.unreachable, .ready],
                hasUnavailableLink: true,
                isConnecting: false
            ),
            "One reachable server keeps the content tabs"
        )
    }

    func test_recoveryCardShowsWhenALinkFoundNoServers() {
        // An Apple TV whose Plex link never resolved (plex.tv unreachable and
        // no cached server list) gets a Try Again instead of an empty shell.
        XCTAssertTrue(PlinxSessionRecovery.showsServerRecovery(
            enabledSessionStatuses: [],
            hasUnavailableLink: true,
            isConnecting: false
        ))
        XCTAssertFalse(PlinxSessionRecovery.showsServerRecovery(
            enabledSessionStatuses: [],
            hasUnavailableLink: false,
            isConnecting: false
        ))
    }
}
