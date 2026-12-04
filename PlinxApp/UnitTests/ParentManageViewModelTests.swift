import XCTest
@testable import Plinx

/// What Settings > Manage lists (docs/product/settings-structure.md, "Manage"): only servers whose account may manage
/// them, unreachable ones disabled, a Switch profile hint only when the account owns a server the active profile
/// cannot manage, and the PIN banner when no parent PIN is set. The gate side, that a locked gate lists nothing, is
/// `SafeMediaServicesTests.test_manageListsNoServerWhileLocked`.
@MainActor
final class ParentManageViewModelTests: XCTestCase {
    private let admin = MediaAuthorization.plex(isAdministrator: true, allowsMediaDeletion: true)

    private func candidate(
        _ id: String,
        authorization: MediaAuthorization,
        status: ParentManageViewModel.Server.Status = .ready,
        isConnected: Bool = true,
        owned: Bool = false
    ) -> ParentManageViewModel.Candidate {
        ParentManageViewModel.Candidate(
            identity: ServerIdentity(provider: .plex, id: id),
            name: id,
            status: status,
            authorization: authorization,
            isConnected: isConnected,
            isOwnedByAccount: owned
        )
    }

    func test_listsOnlyServersWhoseAccountMayManageThem() {
        let deleteOnly = MediaAuthorization(
            isAdministrator: false,
            canManageSubtitles: false,
            canManageServer: false,
            canManageLibrary: false,
            canDeleteMedia: true
        )
        let model = ParentManageViewModel(
            candidates: [
                candidate("owned", authorization: admin, owned: true),
                candidate("shared", authorization: .plex(isAdministrator: false, allowsMediaDeletion: true)),
                candidate("jellyfin-deleter", authorization: deleteOnly),
                candidate("denied", authorization: .denied),
            ],
            isPINSet: true
        )

        XCTAssertEqual(model.servers.map(\.identity.id), ["owned", "jellyfin-deleter"])
        XCTAssertFalse(model.suggestsSwitchProfile)
        XCTAssertFalse(model.needsPIN)
    }

    func test_unreachableServerIsListedButDisabled() {
        let model = ParentManageViewModel(
            candidates: [
                candidate("ready", authorization: admin),
                candidate("offline", authorization: admin, status: .offline),
            ],
            isPINSet: true
        )

        XCTAssertEqual(model.servers.map(\.status), [.ready, .offline])
        XCTAssertEqual(model.servers.map(\.isAvailable), [true, false])
    }

    func test_switchProfileHintNeedsAnOwnedServerTheProfileCannotManage() {
        let kidProfileOnOwnedServer = ParentManageViewModel(
            candidates: [candidate("owned", authorization: .plex(isAdministrator: false, allowsMediaDeletion: true), owned: true)],
            isPINSet: true
        )
        XCTAssertTrue(kidProfileOnOwnedServer.servers.isEmpty)
        XCTAssertTrue(kidProfileOnOwnedServer.suggestsSwitchProfile)

        let sharedServerOnly = ParentManageViewModel(
            candidates: [candidate("shared", authorization: .plex(isAdministrator: false, allowsMediaDeletion: false))],
            isPINSet: true
        )
        XCTAssertFalse(sharedServerOnly.suggestsSwitchProfile, "Switching profile cannot help on a server the account does not own")

        let stillConnecting = ParentManageViewModel(
            candidates: [candidate("owned", authorization: .denied, status: .connecting, isConnected: false, owned: true)],
            isPINSet: true
        )
        XCTAssertFalse(stillConnecting.suggestsSwitchProfile, "Rights are unknown until the server connects")

        let adminProfile = ParentManageViewModel(
            candidates: [candidate("owned", authorization: admin, owned: true)],
            isPINSet: true
        )
        XCTAssertFalse(adminProfile.suggestsSwitchProfile)
    }

    func test_noPINShowsTheBanner() {
        XCTAssertTrue(ParentManageViewModel(candidates: [], isPINSet: false).needsPIN)
        XCTAssertFalse(ParentManageViewModel(candidates: [], isPINSet: true).needsPIN)
    }

    func test_candidateFollowsTheSession() {
        let server = ServerIdentity(provider: .plex, id: "living-room")
        func session(_ status: ServerSessionStatus, enabled: Bool = true) -> ServerSession {
            ServerSession(identity: server, name: "Living Room", accountID: "plex:1", services: nil, isEnabled: enabled, status: status)
        }

        XCTAssertNil(ParentManageViewModel.candidate(for: session(.ready, enabled: false), isOwnedByAccount: true, isReachable: true))
        let connecting = ParentManageViewModel.candidate(for: session(.connecting), isOwnedByAccount: true, isReachable: true)
        XCTAssertEqual(connecting?.status, .connecting)
        XCTAssertEqual(connecting?.authorization, .denied, "No services, no rights")
        XCTAssertEqual(connecting?.isConnected, false)
        XCTAssertEqual(
            ParentManageViewModel.candidate(for: session(.unreachable), isOwnedByAccount: false, isReachable: true)?.status,
            .offline
        )
        XCTAssertEqual(
            ParentManageViewModel.candidate(for: session(.needsReauthentication), isOwnedByAccount: false, isReachable: true)?.status,
            .needsSignIn
        )
    }
}
