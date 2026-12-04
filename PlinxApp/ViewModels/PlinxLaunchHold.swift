import Foundation
import Observation

/// Keeps the Plinx loading screen up while the app starts, so a family never
/// sees an offline or "not connected" screen just because a server had not
/// answered yet.
///
/// At launch the session restores the saved sign-in and tries the profile's
/// servers. On iPhone and iPad a server can count as ready before it ever
/// answered (Jellyfin starts from local state; Plex falls back to the last
/// connection that worked), so the first failed request or probe would
/// otherwise switch to the offline Downloads root or show an error for a
/// moment before the server connects.
///
/// The hold ends once, for the life of the process, on the first of:
///
/// - **connected**: a server of the profile answered (its availability is
///   reachable). Home shows directly.
/// - **a person decides**: the session needs an account or a profile choice.
/// - **definitive failure**: the one-time update failed (`migrationFailed`),
///   the device has no network path at all, or the profile has no server left
///   to try (none enabled, or every one needs signing in again). A server that
///   failed to answer while the device has a network is not definitive: its
///   retry may still connect, so the hold waits for the grace period.
/// - **grace period**: `gracePeriod` (5 seconds) after launch.
///
/// After that, today's behavior applies: the offline Downloads root (with its
/// banner) when the profile has downloads, otherwise Home, sign-in or the
/// connection recovery screen. A connection lost mid-session is shown at once;
/// the hold never comes back.
@MainActor
@Observable
final class PlinxLaunchHold {
    /// What the launch is waiting on, read from the session and the registry.
    struct Snapshot: Equatable {
        var status: SessionManager.Status
        var hasNetworkPath: Bool
        /// An enabled server of the profile answered.
        var hasReachableServer: Bool
        /// An enabled server could still connect: it is connecting, ready but not yet answered, or unreachable and
        /// retrying; or an account link is still resolving.
        var hasServerToTry: Bool
        /// Debug UI tests start the sample library right after launch; the launch waits for it.
        var isStartingSession = false
    }

    enum Outcome: Equatable {
        case holding
        case connected
        case needsPerson
        case failed
        case gracePeriodEnded
    }

    static let defaultGracePeriod: Duration = .seconds(5)

    private(set) var outcome: Outcome = .holding
    /// Sessions started in the background at launch (Debug UI tests).
    private(set) var pendingSessionStarts = 0

    var isHolding: Bool {
        outcome == .holding
    }

    @ObservationIgnored private let gracePeriod: Duration
    @ObservationIgnored private let sleep: @MainActor (Duration) async -> Void
    @ObservationIgnored private var deadline: Task<Void, Never>?
    @ObservationIgnored private var lastSnapshot: Snapshot?

    /// - Parameters:
    ///   - gracePeriod: the longest the launch waits for a server.
    ///   - sleep: waits for a duration; tests pass a clock they control.
    init(
        gracePeriod: Duration = PlinxLaunchHold.defaultGracePeriod,
        sleep: @escaping @MainActor (Duration) async -> Void = { try? await Task.sleep(for: $0) }
    ) {
        self.gracePeriod = gracePeriod
        self.sleep = sleep
    }

    /// Starts the grace period. Later calls do nothing.
    func start() {
        guard deadline == nil, isHolding else { return }
        let gracePeriod = gracePeriod
        let sleep = sleep
        deadline = Task { [weak self] in
            await sleep(gracePeriod)
            guard !Task.isCancelled else { return }
            self?.end(.gracePeriodEnded)
        }
    }

    /// Ends the hold when `snapshot` decides the launch.
    func update(_ snapshot: Snapshot) {
        lastSnapshot = snapshot
        guard isHolding else { return }
        var snapshot = snapshot
        snapshot.isStartingSession = snapshot.isStartingSession || pendingSessionStarts > 0
        let decision = Self.decision(for: snapshot)
        if decision != .holding {
            end(decision)
        }
    }

    /// A session is being started in the background at launch (the Debug sample library).
    func beginSessionStart() {
        pendingSessionStarts += 1
    }

    func endSessionStart() {
        pendingSessionStarts = max(0, pendingSessionStarts - 1)
        if let lastSnapshot {
            update(lastSnapshot)
        }
    }

    /// The launch outcome for one snapshot, without the grace period.
    static func decision(for snapshot: Snapshot) -> Outcome {
        if snapshot.isStartingSession {
            return .holding
        }
        switch snapshot.status {
        case .hydrating:
            return .holding
        case .needsAccount, .needsProfileSelection:
            return .needsPerson
        case .migrationFailed:
            return .failed
        case .ready:
            if snapshot.hasReachableServer {
                return .connected
            }
            if !snapshot.hasNetworkPath || !snapshot.hasServerToTry {
                return .failed
            }
            return .holding
        }
    }

    private func end(_ outcome: Outcome) {
        guard isHolding else { return }
        self.outcome = outcome
        deadline?.cancel()
        deadline = nil
    }
}

extension PlinxLaunchHold.Snapshot {
    /// The snapshot of the live session and registry.
    @MainActor
    init(sessionManager: SessionManager, registry: ServerRegistry, isStartingSession: Bool = false) {
        let enabled = registry.enabledSessions
        self.init(
            status: sessionManager.status,
            hasNetworkPath: registry.availability.hasNetworkPath,
            hasReachableServer: enabled.contains { session in
                session.status == .ready && registry.availability.availability(for: session.identity) == .reachable
            },
            hasServerToTry: registry.isConnecting || enabled.contains { $0.status != .needsReauthentication },
            isStartingSession: isStartingSession
        )
    }
}
