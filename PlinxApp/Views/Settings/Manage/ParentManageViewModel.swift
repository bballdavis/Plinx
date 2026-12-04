import Foundation

// ─────────────────────────────────────────────────────────────────────────────
// What the Manage section of Settings lists (docs/product/settings-structure.md,
// "Manage"): the active profile's servers whose account may manage them, read
// from `services.authorization`, which the safety boundary answers only while
// the parental gate is unlocked. Rights follow the active profile (decision 5A),
// so a kid's Plex Home profile manages nothing; the section then explains why
// and, when the account owns a server, suggests switching profile.
// ─────────────────────────────────────────────────────────────────────────────

/// The Manage section's server list, its empty-state hint and its PIN banner.
struct ParentManageViewModel: Equatable {
    /// One server the active profile may manage.
    struct Server: Identifiable, Equatable {
        enum Status: Equatable {
            case ready
            /// Listed but disabled: the server does not answer, so no action can run.
            case offline
            case connecting
            /// The server's sign-in was revoked.
            case needsSignIn
        }

        let identity: ServerIdentity
        let name: String
        let status: Status

        var id: ServerIdentity {
            identity
        }

        /// Only a reachable server opens its page.
        var isAvailable: Bool {
            status == .ready
        }
    }

    /// One server of the active profile, as Manage reads it.
    struct Candidate: Equatable {
        let identity: ServerIdentity
        let name: String
        let status: Server.Status
        /// The rights the boundary reports: `.denied` while the parental gate is locked or before the server
        /// connected.
        let authorization: MediaAuthorization
        /// The server's rights are known: its services exist.
        let isConnected: Bool
        /// The signed-in account owns the server (Plex `owned`).
        let isOwnedByAccount: Bool
    }

    let servers: [Server]
    /// The account owns a server, but the active profile has no rights on it: it is not the Plex Home admin.
    let suggestsSwitchProfile: Bool
    /// No parent PIN is set, so Delete, Unmatch and Empty Trash stay disabled.
    let needsPIN: Bool

    init(candidates: [Candidate], isPINSet: Bool) {
        servers = candidates
            .filter { Self.canManage($0.authorization) }
            .map { Server(identity: $0.identity, name: $0.name, status: $0.status) }
        suggestsSwitchProfile = servers.isEmpty
            && candidates.contains { $0.isConnected && $0.isOwnedByAccount && !Self.canManage($0.authorization) }
        needsPIN = !isPINSet
    }

    /// Manage lists a server whose account may manage its libraries or delete its media.
    static func canManage(_ authorization: MediaAuthorization) -> Bool {
        authorization.canManageLibrary || authorization.canDeleteMedia
    }

    /// The candidate for an enabled server session of the active profile; nil for a server the profile does not
    /// use. `isReachable` is false when the device cannot reach a server the registry still calls ready.
    @MainActor
    static func candidate(
        for session: ServerSession,
        isOwnedByAccount: Bool,
        isReachable: Bool,
    ) -> Candidate? {
        guard session.isEnabled else { return nil }
        let status: Server.Status = switch session.status {
        case .ready: session.services != nil && isReachable ? .ready : (session.services == nil ? .connecting : .offline)
        case .unreachable: .offline
        case .connecting: .connecting
        case .needsReauthentication: .needsSignIn
        }
        return Candidate(
            identity: session.identity,
            name: session.name,
            status: status,
            authorization: session.services?.authorization ?? .denied,
            isConnected: session.services != nil,
            isOwnedByAccount: isOwnedByAccount,
        )
    }
}
