import Foundation
import Observation

/// Adding a Plex account or a Jellyfin server, at first launch, from the settings or from a profile.
@MainActor
@Observable
final class AccountSetupFlow {
    enum Purpose: Equatable {
        /// First launch: the chosen Plex Home user or the Jellyfin profile becomes the active profile.
        case firstLaunch
        /// From the settings: a Jellyfin server joins the active profile, a Plex account brings new Home profiles.
        case settings
        /// From a profile: the new connection is linked to that profile.
        case profile(String)
    }

    enum Step: Hashable {
        /// Plex or Jellyfin, after the first launch's welcome screen.
        case providerChoice
        /// The Apple TV QR code; on iPhone and iPad the plex.tv sign-in runs on the provider choice itself.
        case plexSignIn
        case jellyfin
        case plexHomeUser(accountID: String)
        case plexServers(accountID: String, userUUID: String)
        case addAnotherAccount
    }

    var path: [Step] = [] {
        didSet { discardAbandonedFirstLaunchAccounts() }
    }
    private(set) var isFinished = false

    let purpose: Purpose
    @ObservationIgnored let sessionManager: SessionManager
    /// Accounts added for a profile's new connection; removed again if the user backs out before choosing a user.
    @ObservationIgnored private var temporaryAccountIDs: Set<String> = []
    /// First launch: Plex accounts signed in whose servers are not chosen yet. Going back past their steps signs them
    /// out again, so the setup starts over with no account and the sample library (which starts only while no
    /// account exists) can still open.
    @ObservationIgnored private var unconfirmedAccountIDs: Set<String> = []
    /// After the first account, the first launch continues like the settings.
    private var isAddingAnotherAccount = false

    init(purpose: Purpose, sessionManager: SessionManager) {
        self.purpose = purpose
        self.sessionManager = sessionManager
    }

    private var effectivePurpose: Purpose {
        purpose == .firstLaunch && isAddingAnotherAccount ? .settings : purpose
    }

    // MARK: - Steps

    /// The first launch opens on the welcome screen; adding another account, the settings and a profile start at
    /// the provider choice.
    var startsWithWelcome: Bool {
        purpose == .firstLaunch && !isAddingAnotherAccount
    }

    /// The first launch's welcome screen continues to the provider choice.
    func continueToProviderChoice() {
        path.append(.providerChoice)
    }

    func choose(_ provider: MediaProvider) {
        path.append(provider == .plex ? .plexSignIn : .jellyfin)
    }

    func plexSignedIn(token: String) async throws {
        let addition = try await sessionManager.addPlexAccount(token: token)
        await plexAccountAdded(addition, token: token)
    }

    /// The steps that follow a Plex sign-in, once its account is stored.
    func plexAccountAdded(_ addition: SessionManager.PlexAccountAddition, token: String) async {
        let accountID = addition.account.id
        switch effectivePurpose {
        case .firstLaunch:
            if addition.homeUsers.count > 1 {
                path.append(.plexHomeUser(accountID: accountID))
            } else {
                await plexHomeUserChosen(accountID: accountID, userUUID: addition.ownerUUID, token: token)
            }
            if !addition.wasAlreadyAdded {
                unconfirmedAccountIDs.insert(accountID)
            }
        case .settings:
            completeSettingsAddition()
        case .profile:
            if !addition.wasAlreadyAdded {
                temporaryAccountIDs.insert(accountID)
            }
            path.append(.plexHomeUser(accountID: accountID))
        }
    }

    func plexHomeUserChosen(accountID: String, userUUID: String, token: String) async {
        // A protected user's switch runs on plex.tv; if the user went back meanwhile, the account was signed out
        // again (`discardAbandonedFirstLaunchAccounts`) and the late answer must not bring it back.
        guard sessionManager.accountStore.account(id: accountID) != nil else {
            sessionManager.accountStore.removeHomeToken(accountID: accountID, userUUID: userUUID)
            return
        }
        temporaryAccountIDs.remove(accountID)
        let profileID = PlexHomeProfile.id(userUUID: userUUID)
        switch effectivePurpose {
        case .firstLaunch:
            sessionManager.accountStore.setHomeToken(token, accountID: accountID, userUUID: userUUID)
            sessionManager.profileStore.setActiveProfile(profileID)
            path.append(.plexServers(accountID: accountID, userUUID: userUUID))
        case .settings:
            completeSettingsAddition()
        case let .profile(targetProfileID):
            sessionManager.accountStore.setHomeToken(token, accountID: accountID, userUUID: userUUID)
            sessionManager.addLink(ProfileLink(
                profileID: targetProfileID,
                accountID: accountID,
                user: .plexHome(uuid: userUUID),
            ))
            isFinished = true
        }
    }

    /// Servers of the first account; unchecked ones stay disabled for the active profile only.
    func plexServersChosen(accountID: String, userUUID: String, disabledServerIDs: Set<String>) {
        unconfirmedAccountIDs.remove(accountID)
        sessionManager.profileStore.setServerSelection(
            .allExcept(disabledServerIDs),
            profileID: PlexHomeProfile.id(userUUID: userUUID),
            accountID: accountID,
        )
        path.append(.addAnotherAccount)
    }

    /// Whether the server step of `accountID` can offer the sample library: only for the first account of the first
    /// launch, because the sample library starts only while no account exists and never joins a family's session.
    func offersSampleLibrary(replacing accountID: String) -> Bool {
        guard purpose == .firstLaunch, !isAddingAnotherAccount else { return false }
        let accounts = sessionManager.accountStore.accounts.map(\.id)
        // Empty once an earlier attempt removed the account but the sample library could not start.
        return accounts == [accountID] || accounts.isEmpty
    }

    /// The first account reaches no Plex Media Server (a new Plex account, or one nothing is shared with), so it can
    /// show nothing. It is removed again and the sample library starts in its place. Returns whether the sample
    /// library started; otherwise the step stays, with no account, so the sample library can be tried again or the
    /// user can go back and sign in.
    func replaceWithSampleLibrary(accountID: String) async -> Bool {
        guard offersSampleLibrary(replacing: accountID) else { return false }
        unconfirmedAccountIDs.remove(accountID)
        sessionManager.removeAccount(accountID)
        await DemoFixtureBootstrap.start(sessionManager: sessionManager)
        guard DemoFixtureBootstrap.isDemoSession(sessionManager) else { return false }
        // The sample library never shares the session with a family account, including one added while it started.
        guard sessionManager.accountStore.accounts.map(\.id) == [DemoFixtureBootstrap.accountID] else {
            DemoFixtureBootstrap.stop()
            return false
        }
        return true
    }

    func jellyfinSignedIn(session: JellyfinAuthenticatedSession, connection: JellyfinConnection) throws {
        let target: String? = if case let .profile(profileID) = effectivePurpose {
            profileID
        } else {
            nil
        }
        let account = try sessionManager.addJellyfinAccount(
            authenticatedSession: session,
            connection: connection,
            linkingTo: target,
        )
        switch effectivePurpose {
        case .firstLaunch:
            if let profile = sessionManager.profileStore.state.links.first(where: { $0.accountID == account.id }) {
                sessionManager.profileStore.setActiveProfile(profile.profileID)
            }
            path.append(.addAnotherAccount)
        case .settings:
            completeSettingsAddition()
        case .profile:
            isFinished = true
        }
    }

    /// Optional step of the first launch: adding a Plex account or a Jellyfin server, like from the settings.
    func addAnotherAccount() {
        isAddingAnotherAccount = true
        path.removeAll()
    }

    /// The first launch can be completed from the provider choice once a first account exists.
    var canFinishFromProviderChoice: Bool {
        purpose == .firstLaunch && isAddingAnotherAccount
    }

    func finish() async {
        guard purpose == .firstLaunch else {
            isFinished = true
            return
        }
        await sessionManager.finishFirstLaunch()
    }

    /// Leaving a profile's new connection before choosing the Home user removes the account added for it.
    func cancel() {
        for accountID in temporaryAccountIDs {
            sessionManager.removeAccount(accountID)
        }
        temporaryAccountIDs = []
        isFinished = true
    }

    /// Signs out the first-launch accounts whose steps are no longer on the path (the user went back past them).
    private func discardAbandonedFirstLaunchAccounts() {
        guard !unconfirmedAccountIDs.isEmpty else { return }
        let abandoned = unconfirmedAccountIDs.subtracting(path.compactMap(\.accountID))
        guard !abandoned.isEmpty else { return }
        unconfirmedAccountIDs.subtract(abandoned)
        for accountID in abandoned {
            sessionManager.removeAccount(accountID)
        }
    }

    private func completeSettingsAddition() {
        if purpose == .firstLaunch {
            path = [.addAnotherAccount]
        } else {
            isFinished = true
        }
    }
}

extension AccountSetupFlow.Step {
    /// The account a step belongs to.
    var accountID: String? {
        switch self {
        case let .plexHomeUser(accountID), let .plexServers(accountID, _):
            accountID
        case .providerChoice, .plexSignIn, .jellyfin, .addAnotherAccount:
            nil
        }
    }
}
