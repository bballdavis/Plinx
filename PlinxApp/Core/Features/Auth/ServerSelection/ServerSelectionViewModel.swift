import Foundation
import Observation

/// Servers of a Plex account to enable for the profile. Every server is checked by default: many users only reach
/// servers shared with them.
@MainActor
@Observable
final class ServerSelectionViewModel {
    enum ProbeState: Equatable {
        case testing
        case reachable(PlexConnectionKind?)
        case unreachable
    }

    /// Why the list is empty once loading ends.
    enum EmptyReason: Equatable {
        /// Plex answered: the account reaches no Plex Media Server (a new account, or one nothing is shared with).
        case noServers
        /// Plex could not be asked (no network, or plex.tv failed).
        case loadFailed
    }

    var servers: [PlexCloudResource] = []
    var selectedServerIDs: Set<String> = []
    var isLoading = false
    var loadFailed = false
    var customAddressModel: CustomServerAddressModel?
    private(set) var probes: [String: ProbeState] = [:]
    private(set) var hasLoaded = false
    /// The sample library is starting in place of the account.
    private(set) var isStartingSampleLibrary = false
    private(set) var sampleLibraryFailed = false

    @ObservationIgnored private let loadServers: () async throws -> [PlexCloudResource]
    @ObservationIgnored private let onContinue: (Set<String>) -> Void
    @ObservationIgnored private let exploreSampleLibrary: (() async -> Bool)?
    @ObservationIgnored private var hasChosenDefaultSelection = false

    /// - Parameters:
    ///   - onContinue: receives the ids of the unchecked servers.
    ///   - exploreSampleLibrary: first launch only. Replaces an account that reaches no server with the sample
    ///     library and returns whether it started; `nil` when the sample library cannot be offered.
    init(
        loadServers: @escaping () async throws -> [PlexCloudResource],
        onContinue: @escaping (Set<String>) -> Void,
        exploreSampleLibrary: (() async -> Bool)? = nil,
    ) {
        self.loadServers = loadServers
        self.onContinue = onContinue
        self.exploreSampleLibrary = exploreSampleLibrary
    }

    /// `nil` while servers are listed or the first answer is pending.
    var emptyReason: EmptyReason? {
        guard servers.isEmpty, !isLoading else { return nil }
        if loadFailed { return .loadFailed }
        return hasLoaded ? .noServers : nil
    }

    /// An account without a server leads nowhere, so at first launch the sample library is offered in its place.
    var offersSampleLibrary: Bool {
        exploreSampleLibrary != nil && emptyReason == .noServers
    }

    func startSampleLibrary() async {
        guard let exploreSampleLibrary, !isStartingSampleLibrary else { return }
        isStartingSampleLibrary = true
        sampleLibraryFailed = false
        let started = await exploreSampleLibrary()
        isStartingSampleLibrary = false
        sampleLibraryFailed = !started
    }

    /// Loads the servers, then tests each one so an unreachable or relayed server can get a custom address.
    func load() async {
        isLoading = true
        loadFailed = false
        let loaded: [PlexCloudResource]
        do {
            loaded = try await loadServers()
            isLoading = false
        } catch {
            isLoading = false
            guard !Task.isCancelled else { return }
            // A request cancelled underneath (not by leaving the step) still leaves nothing to list: offer a retry.
            if !error.isTransportFailure, !error.isCancellation {
                ErrorReporter.capture(error)
            }
            loadFailed = true
            return
        }
        guard !Task.isCancelled else { return }
        servers = loaded
        hasLoaded = true
        // Every server starts checked: the first list that has any, so a server linked after an empty answer is too.
        if !hasChosenDefaultSelection, !loaded.isEmpty {
            selectedServerIDs = Set(loaded.map(\.clientIdentifier))
            hasChosenDefaultSelection = true
        }
        await probe(loaded)
    }

    func probeState(of server: PlexCloudResource) -> ProbeState? {
        probes[server.clientIdentifier]
    }

    func suggestsCustomAddress(for server: PlexCloudResource) -> Bool {
        switch probes[server.clientIdentifier] {
        case .unreachable, .reachable(.relay):
            true
        default:
            false
        }
    }

    private func probe(_ servers: [PlexCloudResource]) async {
        for server in servers {
            probes[server.clientIdentifier] = .testing
        }
        await withTaskGroup(of: (String, ProbeState?).self) { group in
            for server in servers {
                group.addTask { @MainActor in
                    // Also saves the connection found, so the server connects faster once the profile starts.
                    let context = PlexAPIContext()
                    do {
                        try await context.selectServer(server)
                        return (server.clientIdentifier, .reachable(context.connectionKind))
                    } catch {
                        guard !Task.isCancelled, !error.isCancellation else { return (server.clientIdentifier, nil) }
                        return (server.clientIdentifier, .unreachable)
                    }
                }
            }
            for await (id, state) in group {
                guard let state, probes[id] == .testing else { continue }
                probes[id] = state
            }
        }
    }

    func isSelected(_ server: PlexCloudResource) -> Bool {
        selectedServerIDs.contains(server.clientIdentifier)
    }

    func toggle(_ server: PlexCloudResource) {
        if selectedServerIDs.contains(server.clientIdentifier) {
            selectedServerIDs.remove(server.clientIdentifier)
        } else {
            selectedServerIDs.insert(server.clientIdentifier)
        }
    }

    func continueWithSelection() {
        let disabled = Set(servers.map(\.clientIdentifier)).subtracting(selectedServerIDs)
        onContinue(disabled)
    }

    // MARK: - Custom address

    func showCustomAddress(for server: PlexCloudResource) {
        let context = PlexAPIContext()
        let existing = context.customServerURL(for: server)
        customAddressModel = CustomServerAddressModel(
            address: existing,
            save: { [weak self] url in
                try await context.selectServer(server, customURL: url)
                self?.selectedServerIDs.insert(server.clientIdentifier)
                self?.probes[server.clientIdentifier] = .reachable(.custom)
            },
            remove: existing == nil ? nil : { context.removeCustomServerURL(for: server) },
            onDone: { [weak self] in self?.customAddressModel = nil },
        )
    }
}
