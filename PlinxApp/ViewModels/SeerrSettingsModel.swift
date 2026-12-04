import Foundation
import Observation

/// The profiles parent settings check against Seerr, and where their Seerr data lives. `SessionManager` in the app.
@MainActor
protocol SeerrProfileDirectory: AnyObject {
    var seerrProfiles: [PlinxProfile] { get }
    func seerrIdentity(for profile: PlinxProfile) -> SeerrProfileIdentity
    var seerr: SeerrSessions { get }
}

extension SessionManager: SeerrProfileDirectory {
    var seerrProfiles: [PlinxProfile] {
        profiles
    }
}

/// Settings › Requests › Seerr, behind the parental gate: the family's Seerr address, what Seerr's public settings mean
/// for kids, and each profile's link.
///
/// Each check signs in as the profile in a session of its own (`SeerrSessions.checkSession`), reads the Seerr user,
/// its permissions and quota, and ends the session at once (logging out on Seerr). Profiles are checked one at a time.
@MainActor
@Observable
final class SeerrSettingsModel {
    enum Server: Equatable {
        case notSet
        case checking
        case unreachable
        case checked(SeerrInstance)
    }

    struct ProfileLink: Identifiable, Equatable {
        let id: String
        let name: String
        var status: SeerrProfileLinkStatus
        var quota: SeerrUserQuota?
        /// The email of the Seerr local user a parent linked; never the password.
        var localUserEmail: String?
    }

    enum LocalUserError: Error, Equatable {
        case missingFields
        case notSaved
    }

    /// The address field.
    var address: String
    private(set) var addressIsInvalid = false
    private(set) var server: Server
    private(set) var profiles: [ProfileLink] = []

    @ObservationIgnored private let store: SeerrStore
    @ObservationIgnored private let directory: SeerrProfileDirectory
    @ObservationIgnored private let probe: SeerrServerProbing
    @ObservationIgnored private var generation = 0

    init(store: SeerrStore, directory: SeerrProfileDirectory, probe: SeerrServerProbing = SeerrPublicProbe()) {
        self.store = store
        self.directory = directory
        self.probe = probe
        address = store.baseURL?.absoluteString ?? ""
        server = store.baseURL == nil ? .notSet : .checking
    }

    var baseURL: URL? {
        store.baseURL
    }

    var instance: SeerrInstance? {
        if case let .checked(instance) = server {
            return instance
        }
        return nil
    }

    var notices: [SeerrServerNotice] {
        instance.map(SeerrServerNotice.notices(for:)) ?? []
    }

    /// A check is due: the page has not checked the saved server yet, or a check was interrupted (the page went away
    /// while it ran).
    var needsRefresh: Bool {
        guard baseURL != nil else { return false }
        return server == .checking || profiles.contains { $0.status == .checking }
    }

    /// Seerr's request list, where a parent approves requests: opened only from parent settings.
    var approvalsURL: URL? {
        baseURL?.appendingPathComponent("requests")
    }

    // MARK: - Checks

    /// Reads the server, then checks every profile. A newer refresh, a new address or leaving the page supersedes it.
    func refresh() async {
        generation &+= 1
        let current = generation
        guard let baseURL else {
            server = .notSet
            profiles = []
            return
        }
        server = .checking
        profiles = directory.seerrProfiles.map { profile in
            ProfileLink(
                id: profile.id,
                name: profile.name,
                status: .checking,
                localUserEmail: directory.seerr.localCredentials.credential(forProfile: profile.id)?.email
            )
        }
        let instance: SeerrInstance
        do {
            instance = try await probe.instance(at: baseURL)
        } catch {
            guard current == generation, !Task.isCancelled else { return }
            server = .unreachable
            setEveryStatus(.serverUnreachable)
            return
        }
        guard current == generation else { return }
        server = .checked(instance)
        for profile in directory.seerrProfiles {
            guard current == generation, !Task.isCancelled else { return }
            await check(profile, instance: instance, baseURL: baseURL, generation: current)
        }
    }

    /// Checks one profile again, after a parent changed its local user or allowed its permissions.
    func recheck(profileID: String) async {
        guard let baseURL, let instance,
              let profile = directory.seerrProfiles.first(where: { $0.id == profileID })
        else { return }
        let current = generation
        update(profileID) { $0.status = .checking }
        await check(profile, instance: instance, baseURL: baseURL, generation: current)
    }

    /// Stops any check in progress: leaving the page.
    func cancel() {
        generation &+= 1
    }

    private func check(_ profile: PlinxProfile, instance: SeerrInstance, baseURL: URL, generation current: Int) async {
        let identity = directory.seerrIdentity(for: profile)
        if let status = SeerrProfileLinkStatus.withoutSigningIn(identity: identity, instance: instance) {
            update(profile.id) {
                $0.status = status
                $0.quota = nil
                $0.localUserEmail = identity.localCredential?.email
            }
            return
        }
        let session = directory.seerr.checkSession(profileID: profile.id, identity: identity, baseURL: baseURL)
        var quota: SeerrUserQuota?
        if let services = try? await session.signIn() {
            quota = try? await services.catalog.quota()
        }
        let status = SeerrProfileLinkStatus(after: session)
        await session.end().value
        // An interrupted check stays "checking", so the page checks again when it comes back.
        guard current == generation, !Task.isCancelled else { return }
        update(profile.id) {
            $0.status = status
            $0.quota = quota
            $0.localUserEmail = identity.localCredential?.email
        }
    }

    private func setEveryStatus(_ status: SeerrProfileLinkStatus) {
        for index in profiles.indices {
            profiles[index].status = status
            profiles[index].quota = nil
        }
    }

    private func update(_ profileID: String, _ change: (inout ProfileLink) -> Void) {
        guard let index = profiles.firstIndex(where: { $0.id == profileID }) else { return }
        change(&profiles[index])
    }

    // MARK: - Server

    /// Saves the address and checks it. A different server than before signs every profile out and forgets the old
    /// server's local users and overrides (`SeerrStore.setBaseURL`).
    @discardableResult
    func saveAddress() async -> Bool {
        guard let url = try? SeerrServerAddress.normalized(address) else {
            addressIsInvalid = true
            return false
        }
        addressIsInvalid = false
        address = url.absoluteString
        store.setBaseURL(url.absoluteString)
        await refresh()
        return true
    }

    /// Removes the server: every profile is signed out and the local users and overrides are forgotten.
    func removeServer() {
        cancel()
        store.removeServer()
        address = ""
        addressIsInvalid = false
        server = .notSet
        profiles = []
    }

    // MARK: - Profiles

    /// The parent's "Allow anyway" for a profile whose Seerr user has risky permissions. Never for an administrator.
    func allowAnyway(profileID: String) async {
        guard let link = profiles.first(where: { $0.id == profileID }),
              case let .blocked(linked) = link.status,
              !linked.review.isAdministrator
        else { return }
        directory.seerr.permissionOverrides.allow(profileID: profileID, user: linked.user)
        endActiveSession(of: profileID)
        await recheck(profileID: profileID)
    }

    /// Withdraws "Allow anyway": the profile's Seerr user is blocked again, and its session (when it is the active
    /// profile's) ends at once, so the kid loses Seerr now rather than at the next profile switch.
    func stopAllowing(profileID: String) async {
        directory.seerr.permissionOverrides.remove(profileIDs: [profileID])
        endActiveSession(of: profileID)
        await recheck(profileID: profileID)
    }

    /// Links a Seerr local user to the profile, kept in the Keychain.
    func saveLocalUser(profileID: String, email: String, password: String) async throws {
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !email.isEmpty, !password.isEmpty else { throw LocalUserError.missingFields }
        do {
            try directory.seerr.localCredentials.setCredential(
                SeerrLocalCredential(email: email, password: password),
                forProfile: profileID
            )
        } catch {
            throw LocalUserError.notSaved
        }
        endActiveSession(of: profileID)
        await recheck(profileID: profileID)
    }

    func removeLocalUser(profileID: String) async {
        directory.seerr.localCredentials.remove(profileIDs: [profileID])
        endActiveSession(of: profileID)
        update(profileID) { $0.localUserEmail = nil }
        await recheck(profileID: profileID)
    }

    /// The profile's identity or its "Allow anyway" changed, so its session (when it is the active profile's) ends;
    /// the next use signs in again and runs the permission review again.
    private func endActiveSession(of profileID: String) {
        if directory.seerr.current?.profileID == profileID {
            directory.seerr.endCurrent()
        }
    }
}
