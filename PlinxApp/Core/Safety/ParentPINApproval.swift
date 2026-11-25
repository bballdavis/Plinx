import Foundation

// ─────────────────────────────────────────────────────────────────────────────
// The fresh-PIN rule (docs/product/settings-structure.md, "The fresh-PIN rule").
//
// Delete, Unmatch and Empty Trash need a confirmation and the parent PIN every
// time, from every entry point. The rule is enforced here, below the views:
// `MediaQuickActions.delete(_:approval:)`, `unmatch(_:approval:)` and
// `LibraryManageActions.perform(_:on:approval:)` consume a `ParentPINApproval`
// before they touch the server, and only `ParentPINApprover` can mint one, from
// `ParentalAccessCoordinator.unlock(withPIN:)`. The math challenge never
// approves. Without a PIN, an approver, a readable Keychain, or while locked out,
// the actions are refused.
// ─────────────────────────────────────────────────────────────────────────────

/// A destructive server action that needs a fresh parent PIN.
enum DestructiveManageAction: String, Hashable, Sendable {
    case deleteMedia
    case unmatch
    case emptyTrash

    /// The approval target of a title: its server and item, so the same id on another server never matches.
    static func target(for item: MediaItem) -> String {
        "\(item.identity.server.stableKey):\(item.identity.itemID)"
    }

    /// The approval target of a library: its server and library.
    static func target(for library: Library) -> String {
        library.identity.stableKey
    }
}

/// Proof that a parent typed the PIN for one destructive action on one target just now. Only `ParentPINApprover`
/// creates one, and only that approver honors it: once, within `ParentPINApprover.lifetime`, for the same action
/// and target, while the parental gate stays unlocked. Locking the gate voids it for good, even if the gate is
/// unlocked again within the minute.
struct ParentPINApproval: Equatable, Sendable {
    let action: DestructiveManageAction
    let targetID: String
    fileprivate let id: UUID
    fileprivate let issuedAt: Date
    /// The gate's `lockGeneration` when the PIN was typed.
    fileprivate let lockGeneration: Int

    fileprivate init(action: DestructiveManageAction, targetID: String, issuedAt: Date, lockGeneration: Int) {
        self.action = action
        self.targetID = targetID
        id = UUID()
        self.issuedAt = issuedAt
        self.lockGeneration = lockGeneration
    }
}

enum ParentPINApprovalResult: Equatable {
    case approved(ParentPINApproval)
    /// No parent PIN is set. Destructive actions stay unavailable until a parent sets one.
    case noPIN
    case denied(remainingAttempts: Int)
    case lockedOut(until: Date)
    /// The Keychain cannot be read, or the parental gate is locked.
    case unavailable
}

/// Mints and checks the approvals of the fresh-PIN rule. Wrong PINs count toward the parental gate's shared lockout.
@MainActor
final class ParentPINApprover {
    /// How long an approval stays valid after the PIN was typed.
    static let lifetime: TimeInterval = 60

    private let access: ParentalAccessCoordinator
    private let now: () -> Date
    /// Approvals minted and not yet used, by id.
    private var outstanding: [UUID: ParentPINApproval] = [:]

    init(access: ParentalAccessCoordinator, now: @escaping () -> Date = Date.init) {
        self.access = access
        self.now = now
    }

    /// Whether a parent PIN is set. Without one, the destructive actions are listed but disabled. An unreadable
    /// Keychain counts as set, so the PIN prompt explains the failure instead of hiding it.
    var isPINSet: Bool {
        access.hasPIN
    }

    /// Checks `pin` with `ParentalAccessCoordinator.unlock(withPIN:)` and, when it is right, mints an approval for
    /// `action` on `targetID`. Refused while the parental gate is locked, so approving never unlocks the gate.
    func approve(_ action: DestructiveManageAction, targetID: String, pin: String) -> ParentPINApprovalResult {
        discardExpired()
        guard access.isUnlocked else { return .unavailable }
        switch access.unlock(withPIN: pin) {
        case .allowed:
            let approval = ParentPINApproval(
                action: action,
                targetID: targetID,
                issuedAt: now(),
                lockGeneration: access.lockGeneration
            )
            outstanding[approval.id] = approval
            return .approved(approval)
        case let .denied(remainingAttempts):
            return .denied(remainingAttempts: remainingAttempts)
        case let .lockedOut(until):
            return .lockedOut(until: until)
        case .unavailable:
            return access.isPINStorageAvailable ? .noPIN : .unavailable
        }
    }

    /// True once per approval this approver minted, within `lifetime`, for the same action and target, while the
    /// gate is unlocked and has not locked since the approval was minted. Any use spends the approval, even a refused
    /// one.
    func consume(_ approval: ParentPINApproval, for action: DestructiveManageAction, targetID: String) -> Bool {
        discardExpired()
        guard let issued = outstanding.removeValue(forKey: approval.id), issued == approval else { return false }
        guard issued.action == action, issued.targetID == targetID else { return false }
        let age = now().timeIntervalSince(issued.issuedAt)
        guard age >= 0, age <= Self.lifetime else { return false }
        return access.isUnlocked && issued.lockGeneration == access.lockGeneration
    }

    /// Drops approvals past their lifetime and every approval minted before the gate last locked.
    private func discardExpired() {
        let current = now()
        let generation = access.lockGeneration
        outstanding = outstanding.filter { _, approval in
            let age = current.timeIntervalSince(approval.issuedAt)
            return age >= 0 && age <= Self.lifetime && approval.lockGeneration == generation
        }
    }
}
