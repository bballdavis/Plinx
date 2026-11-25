import Foundation
@testable import Plinx
import Testing

/// Account links that found no servers are resolved again by `retryUnavailable`.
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

    // MARK: - Fixtures

    private struct Context {
        let registry: ServerRegistry
        let profile: PlinxProfile
        let links: [ProfileLink]
    }

    private func makeContext() throws -> Context {
        let accounts = AccountStore(userDefaults: defaults, secureStore: secureStore)
        try accounts.save(account, token: "account-token")
        accounts.setCachedResources([resource], userUUID: "owner")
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
        return Context(registry: registry, profile: profile, links: profiles.links(for: profile))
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
