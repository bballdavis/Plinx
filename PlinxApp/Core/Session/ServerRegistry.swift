import Foundation
import Observation

/// Servers of the active profile: resolves the profile's links into server sessions, connects them in parallel and
/// tracks a status per server. A failing server never affects the others.
@MainActor
@Observable
final class ServerRegistry {
    enum LinkStatus: Equatable {
        case ready
        /// plex.tv or the Jellyfin server refused the token of the link.
        case needsReauthentication
        case unavailable
    }

    private struct Entry {
        var session: ServerSession
        let link: ProfileLink
        /// Plex user (Home uuid) or Jellyfin user that owns the data of this server.
        let userID: String
        var plexResource: PlexCloudResource?
        var plexContext: PlexAPIContext?
        var jellyfinContext: JellyfinAPIContext?
        var connectionFailures = 0
    }

    /// One connection attempt; `id` tells a finished attempt from the one that replaced it.
    private struct ConnectAttempt {
        let id: UUID
        let task: Task<Void, Never>
    }

    private(set) var profile: PlinxProfile?
    private(set) var linkStatuses: [String: LinkStatus] = [:]
    /// Changes on every profile activation, so views drop the state of the previous profile.
    private(set) var generation = 0
    private var entries: [ServerIdentity: Entry] = [:]
    private var order: [ServerIdentity] = []
    private var pendingLinks = 0

    @ObservationIgnored let availability: ServerAvailabilityMonitor
    @ObservationIgnored private let accountStore: AccountStore
    @ObservationIgnored private let profileStore: ProfileStore
    @ObservationIgnored private let favoritesStore: FavoritesStore
    @ObservationIgnored private let trackSelectionCoordinator: TrackSelectionCoordinator
    @ObservationIgnored private let versionSelectionStore: MediaVersionSelectionStore
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var retryTasks: [ServerIdentity: Task<Void, Never>] = [:]
    /// The connection attempt in flight for each server: at most one per server.
    @ObservationIgnored private var connectAttempts: [ServerIdentity: ConnectAttempt] = [:]
    /// Account links that `retryUnavailable` is resolving again after they found no servers, by account.
    @ObservationIgnored private var linkRetries: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var readyWaiters: [CheckedContinuation<Void, Never>] = []
    struct LinkTokenKey: Hashable {
        let accountID: String
        let userUUID: String
    }

    /// Plex tokens of the profile's linked users, by account and user, for this activation.
    @ObservationIgnored private var linksTokens: [LinkTokenKey: String] = [:]
    /// Loads a Plex user's servers from plex.tv; replaced in tests so they never reach plex.tv.
    @ObservationIgnored var fetchPlexServers: (String) async throws -> [PlexCloudResource] = { token in
        try await ServerRegistry.fetchServers(token: token)
    }

    private static let maximumRetryDelay: Duration = .seconds(60)

    init(
        accountStore: AccountStore,
        profileStore: ProfileStore,
        favoritesStore: FavoritesStore,
        trackSelectionCoordinator: TrackSelectionCoordinator,
        versionSelectionStore: MediaVersionSelectionStore,
        availability: ServerAvailabilityMonitor,
    ) {
        self.accountStore = accountStore
        self.profileStore = profileStore
        self.favoritesStore = favoritesStore
        self.trackSelectionCoordinator = trackSelectionCoordinator
        self.versionSelectionStore = versionSelectionStore
        self.availability = availability
        #if os(tvOS)
            availability.onServerBecameReachable = { [weak self] server in
                self?.serverBecameReachable(server)
            }
            availability.onNetworkPathRestored = { [weak self] in
                self?.retryUnavailable()
            }
        #else
            OfflineCoordinator.shared.observeReachability { [weak self] server in
                self?.serverBecameReachable(server)
            }
            OfflineCoordinator.shared.observeNetworkRestored { [weak self] in
                self?.retryUnavailable()
            }
        #endif
    }

    // MARK: - Reading

    /// Sessions in link order, with the reachability reported by the availability monitor.
    var sessions: [ServerSession] {
        order.compactMap { entries[$0]?.session }.map { session in
            var session = session
            if session.status == .ready, availability.isUnreachable(session.identity) {
                session.status = .unreachable
            }
            return session
        }
    }

    var enabledSessions: [ServerSession] {
        sessions.filter(\.isEnabled)
    }

    var activeSessions: [ServerSession] {
        sessions.filter(\.isActive)
    }

    var readyServers: Set<ServerIdentity> {
        Set(activeSessions.map(\.identity))
    }

    /// Enabled servers with services, reachable or not: cached content and downloads still work while unreachable.
    var connectedServices: [MediaServices] {
        order.compactMap { entries[$0] }
            .filter { $0.session.isEnabled && $0.session.status == .ready }
            .compactMap(\.session.services)
    }

    /// Several enabled servers: rows and lists then show which server they come from.
    var hasMultipleServers: Bool {
        order.count(where: { entries[$0]?.session.isEnabled == true }) > 1
    }

    /// Servers or account links still connecting after an activation, a reload or a newly enabled server. The retries
    /// of `retryUnavailable` are not counted: a server it reconnects stays `.unreachable`, and a link it resolves again
    /// stays `.unavailable`, until the attempt ends, so a recovery screen that offered the retry stays on screen
    /// through it.
    var isConnecting: Bool {
        pendingLinks > 0 || entries.values.contains { $0.session.isEnabled && $0.session.status == .connecting }
    }

    /// Any connection attempt still running, retries included.
    private var hasAttemptsInFlight: Bool {
        isConnecting || !connectAttempts.isEmpty || !linkRetries.isEmpty
    }

    func session(for server: ServerIdentity) -> ServerSession? {
        sessions.first { $0.identity == server }
    }

    /// Services of an enabled server of the active profile; `nil` for servers outside the profile.
    func services(for server: ServerIdentity) -> MediaServices? {
        guard let entry = entries[server], entry.session.isEnabled else { return nil }
        return entry.session.services
    }

    func serverName(for server: ServerIdentity) -> String? {
        entries[server]?.session.name
    }

    func sessions(accountID: String) -> [ServerSession] {
        sessions.filter { $0.accountID == accountID }
    }

    func plexConnectionKind(for server: ServerIdentity) -> PlexConnectionKind? {
        entries[server]?.plexContext?.connectionKind
    }

    func plexResource(for server: ServerIdentity) -> PlexCloudResource? {
        entries[server]?.plexResource
    }

    /// The accounts linked to the active profile, whether or not their servers are connected or enabled.
    func accountPreferencesTargets() -> [AccountPreferencesTarget] {
        guard let profile else { return [] }
        return profileStore.links(for: profile).compactMap { link in
            switch (accountStore.account(id: link.accountID), link.user) {
            case let (.plex(account)?, .plexHome(userUUID)):
                plexPreferencesTarget(link: link, account: account, userUUID: userUUID)
            case let (.jellyfin(account)?, .jellyfin):
                jellyfinPreferencesTarget(link: link, account: account)
            default:
                nil
            }
        }
    }

    private func plexPreferencesTarget(
        link: ProfileLink,
        account: PlexAccount,
        userUUID: String,
    ) -> AccountPreferencesTarget {
        let user = profileStore.plexHomeUsers(accountID: link.accountID).first { $0.uuid == userUUID }
        return AccountPreferencesTarget(
            id: link.accountID,
            title: user?.displayName ?? account.displayName,
            subtitle: "Plex",
            service: PlexAccountPreferencesService(token: { [weak self] in
                guard let self else { throw PlexServerAccessRecoveryError.accountUnauthorized }
                return try await plexToken(link: link, account: account, userUUID: userUUID)
            }),
        )
    }

    private func jellyfinPreferencesTarget(link: ProfileLink, account: JellyfinAccount) -> AccountPreferencesTarget {
        AccountPreferencesTarget(
            id: link.accountID,
            title: account.connection.serverName,
            subtitle: account.connection.username,
            service: JellyfinAccountPreferencesService(context: { [weak self] in
                if let context = self?.entries[account.server]?.jellyfinContext {
                    return context
                }
                guard let token = try self?.accountStore.token(forAccountID: link.accountID) else {
                    throw JellyfinAPIError.authenticationRequired
                }
                let context = JellyfinAPIContext()
                context.configure(connection: account.connection, token: token)
                return context
            }),
        )
    }

    // MARK: - Activation

    /// Resolves the links of `profile` and starts connecting its enabled servers in parallel.
    func activate(profile: PlinxProfile, links: [ProfileLink]) {
        deactivate()
        self.profile = profile
        generation += 1
        pendingLinks = links.count
        for link in links {
            linkStatuses[link.accountID] = .ready
            let task = Task { [weak self] in
                await self?.resolve(link)
                self?.linkResolved()
            }
            tasks.append(task)
        }
        if links.isEmpty {
            resumeReadyWaiters()
        }
    }

    /// Returns once a server is ready, every connection attempt (retries included) is over, or `timeout` elapsed.
    func waitForFirstReady(timeout: Duration) async {
        guard readyServers.isEmpty, hasAttemptsInFlight else { return }
        await withCheckedContinuation { continuation in
            readyWaiters.append(continuation)
            Task { [weak self] in
                try? await Task.sleep(for: timeout)
                self?.resumeReadyWaiters()
            }
        }
    }

    func deactivate() {
        for task in tasks {
            task.cancel()
        }
        tasks = []
        for task in retryTasks.values {
            task.cancel()
        }
        retryTasks = [:]
        for attempt in connectAttempts.values {
            attempt.task.cancel()
        }
        connectAttempts = [:]
        for task in linkRetries.values {
            task.cancel()
        }
        linkRetries = [:]
        for server in order {
            availability.untrack(server)
        }
        entries = [:]
        order = []
        linkStatuses = [:]
        linksTokens = [:]
        pendingLinks = 0
        profile = nil
        publishServices()
        resumeReadyWaiters()
    }

    /// Enables or disables a server for the active profile only.
    func setEnabled(_ enabled: Bool, server: ServerIdentity) {
        guard let profile, var entry = entries[server] else { return }
        profileStore.setServer(server.id, enabled: enabled, profileID: profile.id, accountID: entry.link.accountID)
        entry.session.isEnabled = enabled
        if enabled {
            entry.session.status = .connecting
            entries[server] = entry
            connect(server)
        } else {
            stopConnecting(server)
            availability.untrack(server)
            entry.session.services = nil
            entry.plexContext = nil
            entry.jellyfinContext = nil
            entry.session.status = .connecting
            entries[server] = entry
            publishServices()
        }
    }

    /// Saves (after checking it with the server) or removes the custom address of a Plex server, then moves the
    /// server to it: a connected server switches in place, any other one reconnects.
    func setCustomAddress(_ url: URL?, server: ServerIdentity) async throws {
        guard let entry = entries[server], let resource = entry.plexResource else {
            throw PlexServerAccessRecoveryError.serverUnavailable
        }
        let liveContext = entry.session.services == nil ? nil : entry.plexContext
        if let url {
            try await (liveContext ?? PlexAPIContext()).selectServer(resource, customURL: url)
        } else {
            PlexAPIContext().removeCustomServerURL(for: resource)
            if let liveContext {
                do {
                    try await liveContext.refreshServerAccess(using: resource)
                } catch {
                    guard !Task.isCancelled, !error.isCancellation else { throw error }
                    connect(server, restart: true)
                    return
                }
            }
        }
        guard entries[server]?.session.isEnabled == true else { return }
        if liveContext == nil {
            entries[server]?.session.status = .connecting
            connect(server, restart: true)
        } else {
            availability.refresh()
        }
    }

    /// Reloads the servers of an account after the user signed in again.
    func reload(accountID: String) {
        guard let profile else { return }
        let links = profileStore.links(for: profile).filter { $0.accountID == accountID }
        linkRetries.removeValue(forKey: accountID)?.cancel()
        for server in order where entries[server]?.link.accountID == accountID {
            stopConnecting(server)
            availability.untrack(server)
            entries[server] = nil
        }
        order.removeAll { entries[$0] == nil }
        // Every user's token of the account: a sign-in again may have replaced any of them.
        linksTokens = linksTokens.filter { $0.key.accountID != accountID }
        publishServices()
        pendingLinks += links.count
        for link in links {
            linkStatuses[link.accountID] = .ready
            tasks.append(Task { [weak self] in
                await self?.resolve(link)
                self?.linkResolved()
            })
        }
    }

    /// Retries the servers that could not be reached, e.g. when the app returns to the foreground, and resolves again
    /// the account links that found no servers.
    func retryUnavailable() {
        retryUnresolvedLinks()
        for server in order {
            guard let entry = entries[server], entry.session.isEnabled else { continue }
            if entry.session.services == nil, entry.session.status == .unreachable {
                connect(server)
            } else if availability.isUnreachable(server) {
                // The network may have changed under a connected server: its current address can be stale.
                refreshPlexAccess(server)
            }
        }
        availability.refresh()
    }

    /// Resolves again each account link that is `.unavailable` and has no server: its account, token or server list
    /// could not be read. That happens when iOS starts the app in the background on a locked device (for example to
    /// hand over finished downloads): the Keychain, which holds Plex tokens and cached server lists, opens only once
    /// the device is unlocked, and `retryUnavailable` alone only retries servers already listed.
    ///
    /// Unlike `reload`, the link keeps `.unavailable` and is not counted as connecting until the resolve finds its
    /// servers (`markLinkResolved`), so the Apple TV recovery card that offered Try Again stays on screen, with its
    /// focus, while plex.tv answers. A link already being resolved again is left alone, so triggers that arrive
    /// together (scene active, unlock, network restored) start one resolve.
    private func retryUnresolvedLinks() {
        guard let profile else { return }
        let resolvedAccounts = Set(order.compactMap { entries[$0]?.link.accountID })
        let unresolved = linkStatuses
            .filter { $0.value == .unavailable && !resolvedAccounts.contains($0.key) && linkRetries[$0.key] == nil }
            .map(\.key)
            .sorted()
        let links = profileStore.links(for: profile)
        for accountID in unresolved {
            let accountLinks = links.filter { $0.accountID == accountID }
            guard !accountLinks.isEmpty else { continue }
            linkRetries[accountID] = Task { [weak self] in
                for link in accountLinks {
                    guard !Task.isCancelled else { return }
                    await self?.resolve(link)
                }
                self?.linkRetryEnded(accountID)
            }
        }
    }

    private func linkRetryEnded(_ accountID: String) {
        // A cancelled retry was already removed by `reload` or `deactivate`, which may have started another.
        guard !Task.isCancelled else { return }
        linkRetries[accountID] = nil
        if !hasAttemptsInFlight {
            resumeReadyWaiters()
        }
    }

    /// A request found the token of `server` revoked: only this server is affected.
    func markNeedsReauthentication(_ server: ServerIdentity) {
        guard var entry = entries[server] else { return }
        entry.session.status = .needsReauthentication
        entries[server] = entry
        publishServices()
    }

    func handleTerminalAccessFailure(_ error: MediaServerAccessRecoveryError, server: ServerIdentity) {
        switch error {
        case .accountUnauthorized:
            guard let accountID = entries[server]?.link.accountID else { return }
            linkStatuses[accountID] = .needsReauthentication
            for other in order where entries[other]?.link.accountID == accountID {
                markNeedsReauthentication(other)
            }
        case .serverUnavailable:
            markNeedsReauthentication(server)
        case .connectionFailed:
            availability.reportTransportFailure(on: server)
        }
    }

    // MARK: - Links

    private func linkResolved() {
        pendingLinks = max(0, pendingLinks - 1)
        if !hasAttemptsInFlight {
            resumeReadyWaiters()
        }
    }

    private func resolve(_ link: ProfileLink) async {
        guard let account = accountStore.account(id: link.accountID) else {
            linkStatuses[link.accountID] = .unavailable
            return
        }
        switch (account, link.user) {
        case let (.plex(plexAccount), .plexHome(uuid)):
            await resolvePlex(link: link, account: plexAccount, userUUID: uuid)
        case let (.jellyfin(jellyfinAccount), .jellyfin):
            resolveJellyfin(link: link, account: jellyfinAccount)
        default:
            linkStatuses[link.accountID] = .unavailable
        }
    }

    private func resolveJellyfin(link: ProfileLink, account: JellyfinAccount) {
        let server = account.server
        guard entries[server] == nil, !Task.isCancelled else { return }
        add(Entry(
            session: ServerSession(
                identity: server,
                name: account.connection.serverName,
                accountID: link.accountID,
                services: nil,
                isEnabled: isEnabled(server, link: link),
                status: .connecting,
            ),
            link: link,
            userID: account.connection.userID,
        ))
        markLinkResolved(link)
        connect(server)
    }

    private func resolvePlex(link: ProfileLink, account: PlexAccount, userUUID: String) async {
        let cached = accountStore.cachedResources(userUUID: userUUID)
        if let cached {
            addPlexServers(cached, link: link, userUUID: userUUID, replacing: false)
            markLinkResolved(link)
        }
        do {
            let token = try await plexToken(link: link, account: account, userUUID: userUUID)
            let resources = try await fetchPlexServers(token)
            guard !Task.isCancelled else { return }
            accountStore.setCachedResources(resources, userUUID: userUUID)
            addPlexServers(resources, link: link, userUUID: userUUID, replacing: cached != nil)
            markLinkResolved(link)
        } catch {
            guard !Task.isCancelled, !error.isCancellation else { return }
            if error.isAuthenticationFailure {
                linkStatuses[link.accountID] = .needsReauthentication
                for server in order where entries[server]?.link == link {
                    markNeedsReauthentication(server)
                }
            } else if cached == nil {
                linkStatuses[link.accountID] = .unavailable
                if !error.isTransportFailure {
                    ErrorReporter.capture(error)
                }
            }
        }
    }

    /// A link that `retryUnavailable` resolved again found its servers (or a server list): it is no longer
    /// unavailable. Activation and `reload` set links to `.ready` before resolving, so this changes only a retried
    /// link, and never replaces `.needsReauthentication`.
    private func markLinkResolved(_ link: ProfileLink) {
        guard !Task.isCancelled, linkStatuses[link.accountID] == .unavailable else { return }
        linkStatuses[link.accountID] = .ready
    }

    /// Token of the Plex user of a link: the cached Home token, the account token for the account owner, or a fresh
    /// `/switch` for unprotected Home users.
    private func plexToken(link: ProfileLink, account: PlexAccount, userUUID: String) async throws -> String {
        let key = LinkTokenKey(accountID: link.accountID, userUUID: userUUID)
        if let token = linksTokens[key] {
            return token
        }
        if let token = accountStore.homeToken(accountID: link.accountID, userUUID: userUUID) {
            linksTokens[key] = token
            return token
        }
        guard let accountToken = try accountStore.token(forAccountID: link.accountID) else {
            throw PlexServerAccessRecoveryError.accountUnauthorized
        }
        if userUUID == account.id {
            linksTokens[key] = accountToken
            return accountToken
        }
        let context = PlexAPIContext()
        await context.waitForBootstrap()
        context.setAuthToken(accountToken)
        let user = try await UserRepository(context: context).switchUser(uuid: userUUID, pin: nil)
        accountStore.setHomeToken(user.authToken, accountID: link.accountID, userUUID: userUUID)
        linksTokens[key] = user.authToken
        return user.authToken
    }

    /// Token of the profile's watchlist account: its parent account for a Plex Home profile, otherwise the chosen or
    /// first linked Plex account. There is no merge between Plex accounts.
    private func watchlistToken() async -> String? {
        guard let profile,
              let accountID = profileStore.watchlistAccountID(for: profile, accounts: accountStore.accounts),
              let link = profileStore.links(for: profile).first(where: { $0.accountID == accountID }),
              case let .plexHome(userUUID) = link.user,
              case let .plex(account)? = accountStore.account(id: accountID)
        else { return nil }
        return try? await plexToken(link: link, account: account, userUUID: userUUID)
    }

    static func fetchServers(token: String) async throws -> [PlexCloudResource] {
        let context = PlexAPIContext()
        await context.waitForBootstrap()
        context.setAuthToken(token)
        do {
            return try await ResourceRepository(context: context).getAvailableResources().filter(\.isServer)
        } catch let error as PlexAPIError where error.isUnauthorized {
            throw PlexServerAccessRecoveryError.accountUnauthorized
        }
    }

    /// Adds the servers of a Plex link. A server reachable through several links keeps the link of its owner when
    /// that link belongs to the profile, otherwise the first one. With `replacing`, servers no longer returned by
    /// this link are dropped; that only happens after a successful load.
    private func addPlexServers(
        _ resources: [PlexCloudResource],
        link: ProfileLink,
        userUUID: String,
        replacing: Bool,
    ) {
        guard !Task.isCancelled else { return }
        let identities = Set(resources.map { ServerIdentity(provider: .plex, id: $0.clientIdentifier) })
        if replacing {
            for server in order where entries[server]?.link == link && !identities.contains(server) {
                stopConnecting(server)
                availability.untrack(server)
                entries[server] = nil
            }
            order.removeAll { entries[$0] == nil }
        }
        for resource in resources {
            let server = ServerIdentity(provider: .plex, id: resource.clientIdentifier)
            if var existing = entries[server] {
                if existing.link == link {
                    existing.plexResource = resource
                    entries[server] = existing
                    refreshPlexAccess(server)
                    continue
                }
                let existingIsOwned = existing.plexResource?.owned == true
                guard resource.owned == true, !existingIsOwned else { continue }
                stopConnecting(server)
                availability.untrack(server)
                entries[server] = nil
                order.removeAll { $0 == server }
            }
            add(Entry(
                session: ServerSession(
                    identity: server,
                    name: resource.name,
                    accountID: link.accountID,
                    services: nil,
                    isEnabled: isEnabled(server, link: link),
                    status: .connecting,
                ),
                link: link,
                userID: userUUID,
                plexResource: resource,
            ))
            connect(server)
        }
        publishServices()
    }

    private func isEnabled(_ server: ServerIdentity, link: ProfileLink) -> Bool {
        profileStore.isServerEnabled(server.id, profileID: link.profileID, accountID: link.accountID)
    }

    private func add(_ entry: Entry) {
        entries[entry.session.identity] = entry
        if !order.contains(entry.session.identity) {
            order.append(entry.session.identity)
        }
    }

    // MARK: - Connection

    /// Starts connecting `server` unless an attempt is already in flight, so triggers that arrive together (the scene
    /// becoming active and the device unlocking) start one connection and publish its services once, and a failure
    /// counts once toward the retry backoff. `restart` replaces the attempt in flight, for a server whose address
    /// changed.
    private func connect(_ server: ServerIdentity, restart: Bool = false) {
        guard let entry = entries[server], entry.session.isEnabled else { return }
        if let attempt = connectAttempts[server] {
            guard restart else { return }
            attempt.task.cancel()
        }
        retryTasks.removeValue(forKey: server)?.cancel()
        let id = UUID()
        let task = Task { [weak self] in
            guard let self else { return }
            switch server.provider {
            case .plex:
                await connectPlex(server)
            case .jellyfin:
                await connectJellyfin(server)
            }
            connectAttemptEnded(server, id: id)
        }
        connectAttempts[server] = ConnectAttempt(id: id, task: task)
    }

    private func connectAttemptEnded(_ server: ServerIdentity, id: UUID) {
        guard connectAttempts[server]?.id == id else { return }
        connectAttempts[server] = nil
        if !hasAttemptsInFlight {
            resumeReadyWaiters()
        }
    }

    /// Cancels the connection attempt and the scheduled retry of a server that leaves the registry or is disabled.
    private func stopConnecting(_ server: ServerIdentity) {
        retryTasks.removeValue(forKey: server)?.cancel()
        connectAttempts.removeValue(forKey: server)?.task.cancel()
    }

    /// Consecutive failed connection attempts of `server`, which set its retry backoff.
    func connectionFailures(for server: ServerIdentity) -> Int {
        entries[server]?.connectionFailures ?? 0
    }

    private func connectPlex(_ server: ServerIdentity) async {
        guard let entry = entries[server], let resource = entry.plexResource,
              case let .plexHome(userUUID) = entry.link.user,
              case let .plex(account)? = accountStore.account(id: entry.link.accountID)
        else { return }
        let context = PlexAPIContext()
        await context.waitForBootstrap()
        do {
            let token = try await plexToken(link: entry.link, account: account, userUUID: userUUID)
            context.setAuthToken(token)
            context.watchlistAuthToken = await watchlistToken()
            context.configureServerAccessRecovery { [weak self] _ in
                guard let self else { throw PlexServerAccessRecoveryError.connectionFailed }
                try await recoverPlexAccess(server)
            }
            #if os(tvOS)
                try await context.selectServer(resource)
            #else
                // The last connection that worked can be stale (the LAN address after leaving Wi-Fi), so it is only
                // restored when no connection answers, which keeps the app usable offline.
                do {
                    try await context.selectServer(resource)
                } catch {
                    guard !Task.isCancelled, !error.isCancellation, context.restoreServerAccess(using: resource) else {
                        throw error
                    }
                }
            #endif
            guard !Task.isCancelled, entries[server]?.session.isEnabled == true else { return }
            let services = PlexMediaServicesFactory.make(
                context: context,
                serverName: resource.name,
                userID: entry.userID,
                isServerAdministrator: PlexServerRights.isAdministrator(
                    resourceOwned: resource.owned,
                    homeUsers: profileStore.plexHomeUsers(accountID: entry.link.accountID),
                    userUUID: userUUID,
                    accountID: account.id,
                ),
                favoritesProfileID: entry.link.profileID,
                favoritesStore: favoritesStore,
                trackSelectionCoordinator: trackSelectionCoordinator,
                versionSelectionStore: versionSelectionStore,
            )
            services?.accountPreferences = plexPreferencesTarget(
                link: entry.link,
                account: account,
                userUUID: userUUID,
            ).service
            markReady(server, services: services) { $0.plexContext = context }
        } catch {
            guard !Task.isCancelled, !error.isCancellation else { return }
            if error.isAuthenticationFailure {
                linkStatuses[entry.link.accountID] = .needsReauthentication
                markNeedsReauthentication(server)
            } else {
                markUnreachable(server)
            }
        }
    }

    private func connectJellyfin(_ server: ServerIdentity) async {
        guard let entry = entries[server],
              case let .jellyfin(account)? = accountStore.account(id: entry.link.accountID)
        else { return }
        let token: String
        do {
            guard let stored = try accountStore.token(forAccountID: entry.link.accountID) else {
                linkStatuses[entry.link.accountID] = .needsReauthentication
                markNeedsReauthentication(server)
                return
            }
            token = stored
        } catch {
            ErrorReporter.capture(error)
            markUnreachable(server)
            return
        }
        let context = JellyfinAPIContext()
        context.configure(connection: account.connection, token: token)
        context.configureAuthenticationRequiredHandler { [weak self] in
            self?.linkStatuses[entry.link.accountID] = .needsReauthentication
            self?.markNeedsReauthentication(server)
        }
        #if os(tvOS)
            do {
                _ = try await context.validateAuthenticatedSession()
            } catch {
                guard !Task.isCancelled, !error.isCancellation else { return }
                if error.isAuthenticationFailure {
                    markNeedsReauthentication(server)
                } else {
                    if !error.isTransportFailure {
                        ErrorReporter.capture(error)
                    }
                    markUnreachable(server)
                }
                return
            }
        #else
            // Start from local state right away; the token is confirmed in the background so the app stays usable
            // when the server is unreachable.
            Task {
                do {
                    _ = try await context.validateAuthenticatedSession()
                } catch {
                    guard !error.isCancellation, !error.isTransportFailure, !error.isAuthenticationFailure else {
                        return
                    }
                    ErrorReporter.capture(error)
                }
            }
        #endif
        guard !Task.isCancelled, entries[server]?.session.isEnabled == true else { return }
        let services = JellyfinMediaServicesFactory.make(
            context: context,
            capabilities: .jellyfin,
            trackSelectionCoordinator: trackSelectionCoordinator,
            versionSelectionStore: versionSelectionStore,
        )
        services?.accountPreferences = jellyfinPreferencesTarget(link: entry.link, account: account).service
        markReady(server, services: services) { $0.jellyfinContext = context }
    }

    /// `services` already sit behind the content-safety boundary: `MediaServices.init` wraps every provider service in
    /// `SafeMediaServices`, so the Plex and Jellyfin services published here are all filtered.
    private func markReady(_ server: ServerIdentity, services: MediaServices?, update: (inout Entry) -> Void) {
        guard var entry = entries[server] else { return }
        guard let services else {
            markUnreachable(server)
            return
        }
        update(&entry)
        entry.session.services = services
        entry.session.status = .ready
        entry.connectionFailures = 0
        entries[server] = entry
        retryTasks.removeValue(forKey: server)?.cancel()
        let probeURL = services.availabilityProbeURL
        availability.track(server, probe: ServerAvailabilityMonitor.probe { probeURL?() })
        publishServices()
        resumeReadyWaiters()
    }

    private func markUnreachable(_ server: ServerIdentity) {
        guard var entry = entries[server] else { return }
        entry.session.status = .unreachable
        entry.connectionFailures += 1
        entries[server] = entry
        scheduleRetry(server, attempt: entry.connectionFailures)
        if !hasAttemptsInFlight {
            resumeReadyWaiters()
        }
    }

    private func scheduleRetry(_ server: ServerIdentity, attempt: Int) {
        retryTasks[server]?.cancel()
        let delay = min(Duration.seconds(2 << min(attempt, 5)), Self.maximumRetryDelay)
        retryTasks[server] = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled, let self, availability.hasNetworkPath else { return }
            retryTasks[server] = nil
            connect(server)
        }
    }

    private func serverBecameReachable(_ server: ServerIdentity) {
        guard let entry = entries[server], entry.session.isEnabled, entry.session.services == nil else { return }
        connect(server)
    }

    private func refreshPlexAccess(_ server: ServerIdentity) {
        guard let entry = entries[server], let context = entry.plexContext, let resource = entry.plexResource else {
            return
        }
        Task { [weak self] in
            guard await (try? context.refreshServerAccess(using: resource)) != nil else { return }
            self?.availability.refresh()
        }
    }

    private func recoverPlexAccess(_ server: ServerIdentity) async throws {
        guard let entry = entries[server], case let .plexHome(userUUID) = entry.link.user,
              case let .plex(account)? = accountStore.account(id: entry.link.accountID),
              let context = entry.plexContext
        else { throw PlexServerAccessRecoveryError.serverUnavailable }
        let token = try await plexToken(link: entry.link, account: account, userUUID: userUUID)
        let resources: [PlexCloudResource]
        do {
            resources = try await fetchPlexServers(token)
        } catch {
            if error.isAuthenticationFailure {
                throw PlexServerAccessRecoveryError.accountUnauthorized
            }
            if Task.isCancelled || error.isCancellation {
                throw error
            }
            throw PlexServerAccessRecoveryError.connectionFailed
        }
        accountStore.setCachedResources(resources, userUUID: userUUID)
        guard let resource = resources.first(where: { $0.clientIdentifier == server.id }) else {
            throw PlexServerAccessRecoveryError.serverUnavailable
        }
        try await context.refreshServerAccess(using: resource)
        entries[server]?.plexResource = resource
    }

    // MARK: - Publishing

    private func publishServices() {
        #if !os(tvOS)
            OfflineCoordinator.shared.activate(services: connectedServices)
        #endif
    }

    private func resumeReadyWaiters() {
        let waiters = readyWaiters
        readyWaiters = []
        for waiter in waiters {
            waiter.resume()
        }
    }
}
