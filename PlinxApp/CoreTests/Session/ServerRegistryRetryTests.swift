import Foundation
@testable import Plinx
import Testing

/// Account links that found no servers are resolved again by `retryUnavailable`, and unreachable servers are
/// reconnected, once per attempt however many triggers arrive.
///
/// iOS starts the app in the background on a locked device, for example to hand over a download that finished
/// overnight. Plex tokens and cached server lists are in the Keychain with its strict default protection, so that
/// launch reads neither: the Plex link ends `.unavailable` with no servers. Adapted from pre-fork Plinx's
/// "Launch on a locked device" tests (`OfflineSessionAccessTests`): once the Keychain opens, the next foreground,
/// unlock or network change must bring the cached servers back without plex.tv, instead of leaving the family without
/// servers and downloads until the app is quit.
@MainActor
struct ServerRegistryRetryTests {
    private let defaults = TestDefaults.make()
    private let secureStore = InMemorySecureStore()
    private let account = MediaAccount.plex(PlexAccount(id: "owner", displayName: "Owner"))
    /// A cached server with no connection, so connecting it fails at once and nothing leaves the device.
    private let resource = PlexCloudResource(
        name: "Home",
        clientIdentifier: "plinx-tests-locked-launch-server",
        accessToken: "server-token",
        connections: [],
    )

    @Test func `a plex link the locked keychain hid is resolved again once it opens`() async throws {
        let context = try makeContext()
        var plexTVRequests = 0
        context.registry.fetchPlexServers = { _ in
            plexTVRequests += 1
            throw URLError(.notConnectedToInternet)
        }

        // Locked launch: neither the token nor the cached server list can be read.
        secureStore.failsReads = true
        context.registry.activate(profile: context.profile, links: context.links)
        await context.registry.waitForFirstReady(timeout: .seconds(5))

        #expect(context.registry.linkStatuses[account.id] == .unavailable)
        #expect(context.registry.sessions.isEmpty)

        // Unlocked, offline: the cached server comes back from the Keychain alone.
        secureStore.failsReads = false
        context.registry.retryUnavailable()
        await context.registry.waitForFirstReady(timeout: .seconds(5))

        #expect(context.registry.sessions.map(\.identity.id) == [resource.clientIdentifier])
        #expect(context.registry.linkStatuses[account.id] == .ready)
        #expect(plexTVRequests == 1, "The stub answered the only plex.tv attempt")
    }

    @Test func `repeated triggers resolve an unavailable link once`() async throws {
        let context = try makeContext()
        var plexTVRequests = 0
        context.registry.fetchPlexServers = { _ in
            plexTVRequests += 1
            throw URLError(.notConnectedToInternet)
        }
        secureStore.failsReads = true
        context.registry.activate(profile: context.profile, links: context.links)
        await context.registry.waitForFirstReady(timeout: .seconds(5))
        secureStore.failsReads = false

        // Scene active, unlock and network-restored can arrive together.
        context.registry.retryUnavailable()
        context.registry.retryUnavailable()
        context.registry.retryUnavailable()
        await context.registry.waitForFirstReady(timeout: .seconds(5))

        #expect(plexTVRequests == 1)
        #expect(context.registry.sessions.count == 1)
    }

    @Test func `a link that is still locked stays unavailable and is tried again later`() async throws {
        let context = try makeContext()
        context.registry.fetchPlexServers = { _ in throw URLError(.notConnectedToInternet) }
        secureStore.failsReads = true
        context.registry.activate(profile: context.profile, links: context.links)
        await context.registry.waitForFirstReady(timeout: .seconds(5))

        // The app became active while the device is still locked.
        context.registry.retryUnavailable()
        await context.registry.waitForFirstReady(timeout: .seconds(5))

        #expect(context.registry.linkStatuses[account.id] == .unavailable)
        #expect(context.registry.sessions.isEmpty)
    }

    // MARK: - Apple TV recovery card

    /// Apple TV, plex.tv unreachable and no cached server list: the link found no servers, so the content tabs show
    /// the recovery card. Its Try Again (and every scene activation) resolves the link again; the card must stay, with
    /// focus on Try Again, instead of giving way to an empty shell while plex.tv answers.
    @Test func `a link being resolved again keeps the recovery card on screen`() async throws {
        let context = try makeContext(cachesServers: false)
        let (asked, askedContinuation) = AsyncStream<Void>.makeStream()
        let (answer, answerContinuation) = AsyncStream<Void>.makeStream()
        var plexTVRequests = 0
        context.registry.fetchPlexServers = { _ in
            plexTVRequests += 1
            if plexTVRequests > 1 {
                // The retry waits here until the test lets plex.tv answer.
                askedContinuation.yield()
                for await _ in answer {
                    break
                }
            }
            throw URLError(.notConnectedToInternet)
        }
        context.registry.activate(profile: context.profile, links: context.links)
        await context.registry.waitForFirstReady(timeout: .seconds(5))
        #expect(context.registry.linkStatuses[account.id] == .unavailable)
        #expect(PlinxSessionRecovery.showsServerRecovery(for: context.registry))

        context.registry.retryUnavailable()
        #expect(PlinxSessionRecovery.showsServerRecovery(for: context.registry), "The card stays as the retry starts")
        var requests = asked.makeAsyncIterator()
        _ = await requests.next()

        #expect(context.registry.linkStatuses[account.id] == .unavailable)
        #expect(!context.registry.isConnecting, "A retry is not the initial connection")
        #expect(PlinxSessionRecovery.showsServerRecovery(for: context.registry), "The card stays while plex.tv answers")

        answerContinuation.yield()
        await context.registry.waitForFirstReady(timeout: .seconds(5))

        #expect(plexTVRequests == 2)
        #expect(context.registry.linkStatuses[account.id] == .unavailable)
        #expect(PlinxSessionRecovery.showsServerRecovery(for: context.registry))
    }

    // MARK: - Servers

    /// The locked launch again: the scene becoming active and the device unlocking arrive together, and each retries
    /// the unreachable servers. Only one connection may start, so a server's services are published once and a
    /// failure counts once toward the retry backoff.
    @Test func `repeated triggers connect an unreachable server once`() async throws {
        let context = try makeContext()
        context.registry.fetchPlexServers = { _ in throw URLError(.notConnectedToInternet) }
        context.registry.activate(profile: context.profile, links: context.links)
        await context.registry.waitForFirstReady(timeout: .seconds(5))
        let server = ServerIdentity(provider: .plex, id: resource.clientIdentifier)
        #expect(context.registry.session(for: server)?.status == .unreachable)
        let failures = context.registry.connectionFailures(for: server)

        context.registry.retryUnavailable()
        context.registry.retryUnavailable()
        context.registry.retryUnavailable()
        await context.registry.waitForFirstReady(timeout: .seconds(5))

        #expect(context.registry.connectionFailures(for: server) == failures + 1, "One connection attempt ran")
        #expect(context.registry.session(for: server)?.status == .unreachable)
    }

    // MARK: - Signing in again

    /// The family signed in again, so the account's tokens changed: `reload` must resolve the account's servers with
    /// the new token, not a user's token cached earlier in this activation (the cache is keyed by account and user).
    @Test func `reloading an account forgets every user's cached token`() async throws {
        let context = try makeContext()
        var tokens: [String] = []
        context.registry.fetchPlexServers = { token in
            tokens.append(token)
            throw URLError(.notConnectedToInternet)
        }
        context.registry.activate(profile: context.profile, links: context.links)
        await waitUntil { tokens.count == 1 }
        #expect(tokens == ["account-token"])

        try context.accounts.save(account, token: "fresh-token")
        context.registry.reload(accountID: account.id)
        await waitUntil { tokens.count == 2 }
        #expect(tokens == ["account-token", "fresh-token"])
    }

    // MARK: - Fixtures

    private struct Context {
        let registry: ServerRegistry
        let accounts: AccountStore
        let profile: PlinxProfile
        let links: [ProfileLink]
    }

    private func waitUntil(timeout: Duration = .seconds(5), _ condition: () -> Bool) async {
        let deadline = ContinuousClock.now + timeout
        while !condition(), ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(20))
        }
    }

    private func makeContext(cachesServers: Bool = true) throws -> Context {
        let accounts = AccountStore(userDefaults: defaults, secureStore: secureStore)
        try accounts.save(account, token: "account-token")
        if cachesServers {
            accounts.setCachedResources([resource], userUUID: "owner")
        }
        let profiles = ProfileStore(userDefaults: defaults)
        profiles.updatePlexHomeUsers([homeUser("owner")], accountID: account.id)
        let profile = try #require(profiles.profile(id: "plex.owner", accounts: accounts.accounts))
        let settings = SettingsManager(userDefaults: defaults)
        let registry = ServerRegistry(
            accountStore: accounts,
            profileStore: profiles,
            favoritesStore: FavoritesStore(userDefaults: defaults),
            trackSelectionCoordinator: TrackSelectionCoordinator(
                store: TrackSelectionStore(userDefaults: defaults),
                settingsManager: settings,
            ),
            versionSelectionStore: MediaVersionSelectionStore(userDefaults: defaults),
            availability: ServerAvailabilityMonitor(),
        )
        return Context(registry: registry, accounts: accounts, profile: profile, links: profiles.links(for: profile))
    }

    private func homeUser(_ uuid: String) -> PlexHomeUser {
        PlexHomeUser(
            id: nil,
            uuid: uuid,
            title: uuid,
            username: nil,
            email: nil,
            friendlyName: nil,
            thumb: nil,
            protected: nil,
            pin: nil,
        )
    }
}
