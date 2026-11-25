import Foundation
import Observation

/// Plinx-owned state for a library's Recommended tab, on iPhone, iPad and
/// Apple TV, and for the row list in Settings > Library Views.
///
/// The server's own hubs come from `LibraryRecommendedViewModel` over the
/// library's `MediaServices`. Plinx then adds its rows from
/// `LibraryDiscoveryProjection` and applies the parent's per-library row
/// visibility and order. Overlapping load and refresh triggers share one load
/// (`AutomaticRefreshGate`), every load runs through one generation-checked
/// pipeline, so a slow request can never overwrite the result of a newer one,
/// and only the combined result is published: the screen never shows the
/// server's rows alone, or rows the parent hid, between two steps.
///
/// Every hub passes the content gate before the projection and again before
/// it is published, so nothing assigned here bypasses the parent's policy.
@MainActor
@Observable
final class PlinxLibraryRecommendedModel {
    /// Hub identifiers that read better as landscape rows on Recommended.
    static let landscapeHubIdentifiers = ["inprogress", "nextup"]

    let library: Library
    /// Rows shown on the Recommended tab, after parent visibility and order.
    private(set) var hubs: [Hub] = []
    /// Every available row before parent visibility and order are applied.
    private(set) var allHubs: [Hub] = []
    private(set) var isLoading = false
    /// Shown on the tab: set only when there is no row to show at all.
    private(set) var errorMessage: String?
    /// Set when the server's own hubs failed to load, even if Plinx rows did.
    /// Settings must not treat such a partial list as the library's rows.
    private(set) var serverErrorMessage: String?

    @ObservationIgnored private let inner: LibraryRecommendedViewModel
    @ObservationIgnored private let settingsManager: SettingsManager
    @ObservationIgnored private let discoveryLoader: any LibraryDiscoveryLoading
    @ObservationIgnored private let gate: ContentSafetyGate
    @ObservationIgnored private var refreshGate = AutomaticRefreshGate()
    @ObservationIgnored private var generation = 0
    /// Plinx rows from the last load whose lists reached the server.
    @ObservationIgnored private var lastDiscoveryHubs: [Hub] = []

    init(
        inner: LibraryRecommendedViewModel,
        settingsManager: SettingsManager,
        discoveryLoader: any LibraryDiscoveryLoading,
        gate: ContentSafetyGate? = nil
    ) {
        library = inner.library
        self.inner = inner
        self.settingsManager = settingsManager
        self.discoveryLoader = discoveryLoader
        self.gate = gate ?? .shared
    }

    var hasContent: Bool {
        hubs.contains(where: \.hasItems)
    }

    func load() async {
        guard refreshGate.startInitialLoadIfNeeded() else { return }
        await fetch(preservingExistingContent: false)
    }

    func refreshIfNeeded(now: Date = Date()) async {
        guard refreshGate.shouldRefresh(now: now, isLoading: isLoading) else { return }
        await fetch(preservingExistingContent: true)
    }

    /// Loads the rows again now, for Try again after an error.
    func reload() async {
        guard !isLoading else { return }
        await fetch(preservingExistingContent: true)
    }

    private var usesExtendedRows: Bool {
        LibraryDiscoveryProjection.usesExtendedRows(for: library)
    }

    /// One pass of the pipeline. `load` and `refreshIfNeeded` never start a
    /// second pass while one runs; the generation check still drops a pass a
    /// newer one superseded. Internal (not private) so tests can start two
    /// passes that overlap.
    func fetch(preservingExistingContent: Bool) async {
        generation += 1
        let current = generation
        isLoading = true
        errorMessage = nil

        // The Other Videos lists do not depend on the server's hubs, so both
        // load at once.
        async let extendedSnapshot = loadExtendedSnapshotIfNeeded()

        await inner.reload()
        let serverHubs = gate.filter(inner.hubs)
        let serverError = inner.errorMessage

        var snapshot = await extendedSnapshot
        if !usesExtendedRows, LibraryRecommendationFallbackPolicy.needsDiscoveryHub(serverHubs) {
            // Other libraries only need Plinx's row when the server has none.
            snapshot = await discoveryLoader.discoverySnapshot(for: library, scope: .recentOnly)
        }

        guard current == generation else { return }
        defer { isLoading = false }

        if Task.isCancelled {
            // The page went away mid-load. Nothing here is a real result, so
            // do not show it as one, and let a later load start over.
            if !hasContent {
                refreshGate = AutomaticRefreshGate()
            }
            return
        }

        if preservingExistingContent, hasContent, serverError != nil {
            // A failed background refresh keeps the rows already on screen,
            // rather than replacing them with whatever part still loaded.
            return
        }

        var discovery = snapshot.map {
            LibraryDiscoveryProjection.hubs(for: library, snapshot: $0, existing: serverHubs)
        } ?? []
        let discoveryFailed = usesExtendedRows && snapshot?.hasAnyList != true
        if preservingExistingContent, discoveryFailed {
            // The server's hubs refreshed but none of the Plinx lists did.
            // Keep the Plinx rows from the last good load instead of dropping them.
            discovery = lastDiscoveryHubs
        } else {
            lastDiscoveryHubs = discovery
        }
        let combined = gate.filter(Self.uniqued(serverHubs + discovery))

        if preservingExistingContent, hasContent, !combined.contains(where: \.hasItems) {
            return
        }

        serverErrorMessage = serverError
        allHubs = combined
        hubs = Self.visibleOrdered(
            combined,
            configuration: settingsManager.plinxLibraryViewSettings(for: library.id)
        )
        errorMessage = combined.contains(where: \.hasItems) ? nil : serverError
    }

    private func loadExtendedSnapshotIfNeeded() async -> LibraryDiscoverySnapshot? {
        guard usesExtendedRows else { return nil }
        return await discoveryLoader.discoverySnapshot(for: library, scope: .extended)
    }

    private static func uniqued(_ hubs: [Hub]) -> [Hub] {
        var seenIDs = Set<String>()
        return hubs.filter { seenIDs.insert($0.id).inserted }
    }

    /// The parent's ordered rows first, then the rest in load order; hidden rows removed.
    static func visibleOrdered(
        _ hubs: [Hub],
        configuration: PlinxLibraryViewSettings
    ) -> [Hub] {
        let hiddenIDs = Set(configuration.hiddenRecommendSectionIds)
        let visible = hubs.filter { !hiddenIDs.contains($0.id) }
        let byID = Dictionary(visible.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let ordered = configuration.recommendSectionOrder.compactMap { byID[$0] }
        let orderedIDs = Set(ordered.map(\.id))
        return ordered + visible.filter { !orderedIDs.contains($0.id) }
    }
}
