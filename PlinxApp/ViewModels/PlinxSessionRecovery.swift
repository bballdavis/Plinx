import Foundation

/// When the session root repeats work that failed while the device was locked
/// or offline.
///
/// iOS can start Plinx in the background on a locked device, for example to
/// hand over a download that finished overnight. Saved sign-ins and cached
/// Plex server lists sit in the Keychain with its strict default protection,
/// readable only while the device is unlocked, so that launch's session work
/// can fail: the one-time update to accounts and profiles stops at
/// `migrationFailed`, and a Plex account link finds neither its token nor its
/// cached servers. `PlinxContentView` repeats that work when the window
/// appears, the scene becomes active, the device unlocks, or the network
/// returns. These rules keep every repetition to a failure state, so it never
/// replaces a session that is loading, ready, or waiting on a choice a person
/// is making (account setup or the profile picker).
enum PlinxSessionRecovery {
    /// True when the session check (`SessionManager.hydrate`) should run
    /// again: only after the one-time update failed (`migrationFailed`), when
    /// the device has a network path to finish it, and never while the player
    /// is shown (hydrating swaps the root, and the download owners, under a
    /// video playing from offline Downloads).
    static func shouldRehydrate(
        status: SessionManager.Status,
        isPresentingPlayer: Bool,
        hasNetworkPath: Bool
    ) -> Bool {
        status == .migrationFailed && hasNetworkPath && !isPresentingPlayer
    }

    /// Apple TV (no downloads): whether the content tabs show the connection
    /// recovery card instead of empty rows, for the registry's current state.
    @MainActor
    static func showsServerRecovery(for registry: ServerRegistry) -> Bool {
        showsServerRecovery(
            enabledSessionStatuses: registry.enabledSessions.map(\.status),
            hasUnavailableLink: registry.linkStatuses.values.contains(.unavailable),
            isConnecting: registry.isConnecting
        )
    }

    /// Apple TV (no downloads): whether the content tabs show the connection
    /// recovery card instead of empty rows. Never while servers or account
    /// links are still connecting. With enabled servers, when every one is
    /// unreachable; with none, when an account link found no servers
    /// (`ServerRegistry.LinkStatus.unavailable`, for example plex.tv could
    /// not be reached and no server list was cached), so the family gets a
    /// Try Again instead of an empty shell.
    ///
    /// The card's own Try Again, and the retries on scene activation, keep
    /// it on screen: `ServerRegistry.retryUnavailable` is not counted in
    /// `isConnecting`, and the servers and links it retries keep their
    /// unreachable or unavailable status until the attempt ends. Focus stays
    /// on Try Again while it runs.
    static func showsServerRecovery(
        enabledSessionStatuses: [ServerSessionStatus],
        hasUnavailableLink: Bool,
        isConnecting: Bool
    ) -> Bool {
        guard !isConnecting else { return false }
        if enabledSessionStatuses.isEmpty {
            return hasUnavailableLink
        }
        return enabledSessionStatuses.allSatisfy { $0 == .unreachable }
    }
}
