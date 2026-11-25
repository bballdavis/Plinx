import Foundation
import XCTest
@testable import Plinx

/// The fresh-PIN rule below the views (docs/product/settings-structure.md, "The fresh-PIN rule"): only the right
/// parent PIN, typed while the gate is unlocked, mints an approval, and an approval runs one action on one target,
/// once, within 60 seconds.
@MainActor
final class ParentPINApprovalTests: XCTestCase {
    private let movieTarget = "plex:server:movie"

    func test_rightPINApprovesOnceForThatActionAndTarget() {
        let (approver, _, _) = ParentPINTestSupport.makeApprover()

        guard case let .approved(approval) = approver.approve(.deleteMedia, targetID: movieTarget, pin: "2468") else {
            return XCTFail("The right PIN did not approve")
        }
        XCTAssertEqual(approval.action, .deleteMedia)
        XCTAssertEqual(approval.targetID, movieTarget)
        XCTAssertTrue(approver.consume(approval, for: .deleteMedia, targetID: movieTarget))
        XCTAssertFalse(approver.consume(approval, for: .deleteMedia, targetID: movieTarget), "An approval is single-use")
    }

    func test_approvalIsBoundToItsActionAndTarget() {
        let (approver, _, _) = ParentPINTestSupport.makeApprover()

        let otherAction = ParentPINTestSupport.approval(from: approver, for: .deleteMedia, targetID: movieTarget)
        XCTAssertFalse(approver.consume(otherAction, for: .unmatch, targetID: movieTarget))
        XCTAssertFalse(
            approver.consume(otherAction, for: .deleteMedia, targetID: movieTarget),
            "A refused use spends the approval"
        )

        let otherTarget = ParentPINTestSupport.approval(from: approver, for: .emptyTrash, targetID: "plex:server:1")
        XCTAssertFalse(approver.consume(otherTarget, for: .emptyTrash, targetID: "plex:server:2"))
    }

    func test_approvalExpiresAfterSixtySeconds() {
        var now = Date(timeIntervalSince1970: 1_000)
        let (approver, _, _) = ParentPINTestSupport.makeApprover(now: { now })

        let fresh = ParentPINTestSupport.approval(from: approver, for: .unmatch, targetID: movieTarget)
        now = now.addingTimeInterval(ParentPINApprover.lifetime)
        XCTAssertTrue(approver.consume(fresh, for: .unmatch, targetID: movieTarget), "Valid for the whole minute")

        let stale = ParentPINTestSupport.approval(from: approver, for: .unmatch, targetID: movieTarget)
        now = now.addingTimeInterval(ParentPINApprover.lifetime + 1)
        XCTAssertFalse(approver.consume(stale, for: .unmatch, targetID: movieTarget))
    }

    func test_onlyTheApproverThatMintedAnApprovalHonorsIt() {
        let (first, _, _) = ParentPINTestSupport.makeApprover()
        let (second, _, _) = ParentPINTestSupport.makeApprover()

        let approval = ParentPINTestSupport.approval(from: first, for: .deleteMedia, targetID: movieTarget)
        XCTAssertFalse(second.consume(approval, for: .deleteMedia, targetID: movieTarget))
    }

    func test_wrongPINIsRefusedAndCountsTowardTheGateLockout() {
        let (approver, access, _) = ParentPINTestSupport.makeApprover()

        XCTAssertEqual(approver.approve(.deleteMedia, targetID: movieTarget, pin: "0000"), .denied(remainingAttempts: 4))
        XCTAssertEqual(access.failedAttempts, 1, "Manage shares the gate's attempt count")
        for _ in 0 ..< 3 {
            _ = approver.approve(.deleteMedia, targetID: movieTarget, pin: "0000")
        }
        guard case .lockedOut = approver.approve(.deleteMedia, targetID: movieTarget, pin: "0000") else {
            return XCTFail("The fifth wrong PIN did not lock out")
        }
        guard case .lockedOut = approver.approve(.deleteMedia, targetID: movieTarget, pin: "2468") else {
            return XCTFail("The right PIN approved during the lockout")
        }
        guard case .lockedOut = access.unlock(withPIN: "2468") else {
            return XCTFail("The gate did not share the lockout")
        }
    }

    func test_noPINRefusesAndTheMathChallengeNeverApproves() {
        let (approver, access, _) = ParentPINTestSupport.makeApprover(pin: nil)

        XCTAssertTrue(access.isUnlocked, "Unlocked with the math challenge")
        XCTAssertFalse(approver.isPINSet)
        XCTAssertEqual(approver.approve(.deleteMedia, targetID: movieTarget, pin: ""), .noPIN)
        XCTAssertEqual(approver.approve(.emptyTrash, targetID: movieTarget, pin: "2468"), .noPIN)
    }

    func test_keychainFailureRefuses() {
        let (approver, _, store) = ParentPINTestSupport.makeApprover()

        store.failsReads = true
        XCTAssertEqual(approver.approve(.unmatch, targetID: movieTarget, pin: "2468"), .unavailable)
    }

    func test_lockedGateRefusesAndApprovingNeverUnlocksIt() {
        let (approver, access, _) = ParentPINTestSupport.makeApprover(unlocked: false)

        XCTAssertEqual(approver.approve(.deleteMedia, targetID: movieTarget, pin: "2468"), .unavailable)
        XCTAssertFalse(access.isUnlocked)
    }

    func test_lockingTheGateVoidsOutstandingApprovals() {
        let (approver, access, _) = ParentPINTestSupport.makeApprover()

        let approval = ParentPINTestSupport.approval(from: approver, for: .deleteMedia, targetID: movieTarget)
        access.lock()
        XCTAssertFalse(approver.consume(approval, for: .deleteMedia, targetID: movieTarget))
    }

    /// The app goes to the background between the PIN and the action, and the gate is unlocked again within the
    /// minute: the approval minted before the lock stays void.
    func test_unlockingAgainDoesNotReviveAnApprovalFromBeforeTheLock() {
        let (approver, access, _) = ParentPINTestSupport.makeApprover()

        let approval = ParentPINTestSupport.approval(from: approver, for: .deleteMedia, targetID: movieTarget)
        access.lock()
        XCTAssertEqual(access.unlock(withPIN: "2468"), .allowed)
        XCTAssertTrue(access.isUnlocked)
        XCTAssertFalse(approver.consume(approval, for: .deleteMedia, targetID: movieTarget))

        let fresh = ParentPINTestSupport.approval(from: approver, for: .deleteMedia, targetID: movieTarget)
        XCTAssertTrue(approver.consume(fresh, for: .deleteMedia, targetID: movieTarget), "A PIN typed after the lock works")
    }

    func test_targetsIncludeTheServer() {
        let library = Library(
            id: "1",
            title: "Movies",
            type: .movie,
            sectionId: 1,
            isShared: false,
            server: ServerIdentity(provider: .plex, id: "living-room")
        )
        XCTAssertEqual(DestructiveManageAction.target(for: library), "plex:living-room:1")
    }
}

/// Approvers over an in-memory parent PIN, for tests of the fresh-PIN rule.
@MainActor
enum ParentPINTestSupport {
    final class Store: ParentalPINStoring {
        private struct ReadFailure: Error {}

        var pin: String?
        var failsReads = false

        init(pin: String?) {
            self.pin = pin
        }

        func readPIN() throws -> String? {
            if failsReads {
                throw ReadFailure()
            }
            return pin
        }

        func writePIN(_ pin: String) throws {
            self.pin = pin
        }

        func deletePIN() throws {
            pin = nil
        }
    }

    /// An approver over a gate with `pin` (the math challenge when nil), unlocked unless `unlocked` is false.
    static func makeApprover(
        pin: String? = "2468",
        unlocked: Bool = true,
        now: @escaping () -> Date = Date.init
    ) -> (approver: ParentPINApprover, access: ParentalAccessCoordinator, store: Store) {
        let suiteName = "ParentPINTestSupport.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        let store = Store(pin: pin)
        let access = ParentalAccessCoordinator(store: store, now: now, legacyDefaults: defaults)
        if unlocked {
            if let pin {
                _ = access.unlock(withPIN: pin)
            } else {
                _ = access.unlockWithMathChallenge()
            }
        }
        return (ParentPINApprover(access: access, now: now), access, store)
    }

    /// An approval of `action` on `targetID` with the right PIN; crashes the test when none is minted.
    static func approval(
        from approver: ParentPINApprover,
        for action: DestructiveManageAction,
        targetID: String,
        pin: String = "2468"
    ) -> ParentPINApproval {
        guard case let .approved(approval) = approver.approve(action, targetID: targetID, pin: pin) else {
            preconditionFailure("The test PIN did not approve \(action)")
        }
        return approval
    }
}
