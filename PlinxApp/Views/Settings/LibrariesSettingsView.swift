import PlinxCore
import PlinxUI
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// Libraries (Settings > Kids and content)
//
// One page for what used to be Visible Libraries and Library Views:
//   • Show Collections (every profile on this device);
//   • for each library of the active profile, Show (this profile:
//     `LibraryPreferences.hiddenLibraries`, see `PlinxLibraryVisibility`) and,
//     when the library has a Recommended tab, its Recommended rows (every
//     profile: `plinx.libraryViewSettings.v1`, keyed by
//     `LibraryIdentity.stableKey`, see `LibraryViewSettingKeys`).
// A hidden library is left out of the Library tab, Home and search whatever its
// Recommended rows say.
// ─────────────────────────────────────────────────────────────────────────────

struct LibrariesSettingsView: View {
    @Environment(SettingsManager.self) private var settingsManager
    @Environment(LibraryStore.self) private var libraryStore
    @Environment(ServerRegistry.self) private var registry

    private var displayedLibraries: DisplayedLibrariesViewModel {
        DisplayedLibrariesViewModel(settingsManager: settingsManager, libraryStore: libraryStore)
    }

    var body: some View {
        let viewModel = displayedLibraries

        PlinxSettingsPage(
            Text("settings.kids.libraries.section", tableName: "Plinx"),
            identifier: "settings.libraries.screen"
        ) {
            Section {
                PlinxSettingsToggle(
                    Text("settings.libraryViews.collectionButton", tableName: "Plinx"),
                    systemImage: "rectangle.stack.fill",
                    isOn: Binding(
                        get: { settingsManager.interface.displayCollections },
                        set: { settingsManager.setDisplayCollections($0) }
                    )
                )
                .accessibilityIdentifier("settings.libraries.showCollections")
            } footer: {
                Text(.everyProfile)
            }

            if viewModel.libraries.isEmpty {
                Section {
                    if viewModel.isLoading {
                        PlinxLoadingStateView(role: .inline)
                            .frame(maxWidth: .infinity)
                    } else {
                        Text("settings.libraries.noneFound", tableName: "Plinx")
                            .foregroundStyle(.textSecondary)
                    }
                }
            } else {
                ForEach(viewModel.libraries, id: \.identity) { library in
                    Section {
                        PlinxSettingsToggle(
                            Text("settings.libraries.show", tableName: "Plinx"),
                            systemImage: library.iconName,
                            isOn: viewModel.displayedBinding(for: library)
                        )
                        .accessibilityIdentifier("settings.libraries.show.\(library.identity.stableKey)")

                        if hasRecommendedTab(library) {
                            PlinxSettingsLink(
                                Text("settings.libraries.recommendedRows", tableName: "Plinx"),
                                systemImage: "rectangle.3.group.fill",
                                identifier: "settings.libraries.recommended.\(library.identity.stableKey)"
                            ) {
                                LibraryRecommendedRowsSettingsView(library: library)
                            }
                        }
                    } header: {
                        LibrarySettingsLabel(title: library.title, subtitle: viewModel.subtitle(for: library))
                    }
                }

                Section {
                    EmptyView()
                } footer: {
                    Text("settings.libraries.scope.footer", tableName: "Plinx")
                }
            }
        }
        .task {
            await viewModel.loadLibraries()
            LibraryViewSettingKeys.migrateStoredKeys(
                settingsManager: settingsManager,
                libraryStore: libraryStore,
                registry: registry
            )
        }
    }

    /// Libraries whose detail screen has a Recommended tab to configure.
    private func hasRecommendedTab(_ library: Library) -> Bool {
        !PlinxLibraryVisibility.browsableLibraries([library]).isEmpty
            && LibraryDetailTab.available(
                for: library,
                provider: library.server.provider,
                displaysCollections: settingsManager.interface.displayCollections,
                displaysPlaylists: false
            ).contains(.recommended)
    }
}

/// How many of the active profile's libraries are shown, for the Libraries
/// row of Kids and content ("4 of 5 shown").
struct LibrariesSettingsSummary {
    let shown: Int
    let total: Int

    @MainActor
    init(settingsManager: SettingsManager, libraryStore: LibraryStore) {
        let preferences = settingsManager.libraryPreferences(profileID: libraryStore.profileID)
        total = libraryStore.libraries.count
        shown = libraryStore.libraries.filter { !preferences.isHidden($0.identity) }.count
    }

    var text: Text? {
        guard total > 0 else { return nil }
        return Text("settings.libraries.summary \(shown) \(total)", tableName: "Plinx")
    }
}

/// Where a Settings value applies, named in section footers.
enum PlinxSettingsScope {
    case everyProfile
    case activeProfile
    case device

    var text: LocalizedStringKey {
        switch self {
        case .everyProfile: "settings.scope.everyProfile"
        case .activeProfile: "settings.scope.activeProfile"
        case .device: "settings.scope.device"
        }
    }
}

extension Text {
    /// A footer line naming where a setting applies.
    init(_ scope: PlinxSettingsScope) {
        self.init(scope.text, tableName: "Plinx")
    }
}

// MARK: - Recommended rows of one library

/// One row of a library's Recommended tab, as the Libraries page lists it.
struct LibraryRecommendSection: Identifiable, Hashable {
    let id: String
    let title: String
}

/// The rows a parent can hide and reorder for one library: every row the
/// Recommended tab can show, the server's and Plinx's own, loaded through the
/// same `PlinxLibraryRecommendedModel` and therefore after the content gate.
@MainActor
enum LibraryRecommendSectionsLoader {
    enum Outcome: Equatable {
        /// Saved order first, then the rest in load order; hidden rows included.
        case sections([LibraryRecommendSection])
        case failed(String)
    }

    /// `nil` when the load was cancelled: nothing is known, so nothing is shown.
    static func load(
        library: Library,
        services: MediaServices,
        settingsManager: SettingsManager,
        gate: ContentSafetyGate? = nil,
        discoveryLoader: (any LibraryDiscoveryLoading)? = nil
    ) async -> Outcome? {
        let gate = gate ?? .shared
        let model = PlinxLibraryRecommendedModel(
            inner: LibraryRecommendedViewModel(library: library, services: services, settingsManager: settingsManager),
            settingsManager: settingsManager,
            discoveryLoader: discoveryLoader ?? LibraryCatalogLoader(services: services, gate: gate),
            gate: gate
        )
        await model.load()
        // The model swallows cancellation and leaves no rows and no error.
        guard !Task.isCancelled else { return nil }

        // When the server's rows failed, the list would hold only Plinx's
        // rows, and saving an order from it would discard the server rows' order.
        if let loadError = model.serverErrorMessage ?? model.errorMessage {
            return .failed(loadError)
        }

        let available = model.allHubs
            .filter(\.hasItems)
            .map { LibraryRecommendSection(id: $0.id, title: $0.title) }
        let orderedIDs = settingsManager.plinxResolvedRecommendSectionIds(
            for: library,
            availableSectionIds: available.map(\.id)
        )
        let byID = Dictionary(available.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let ordered = orderedIDs.compactMap { byID[$0] }
        let orderedSet = Set(ordered.map(\.id))
        return .sections(ordered + available.filter { !orderedSet.contains($0.id) })
    }
}

struct LibraryRecommendedRowsSettingsView: View {
    private typealias RecommendSection = LibraryRecommendSection

    let library: Library

    @Environment(SettingsManager.self) private var settingsManager
    @Environment(ServerRegistry.self) private var registry

    @State private var sections: [RecommendSection] = []
    @State private var isLoading = false
    @State private var errorMessage: String?

    private var hiddenIds: Set<String> {
        Set(settingsManager.plinxLibraryViewSettings(for: library).hiddenRecommendSectionIds)
    }

    var body: some View {
        PlinxSettingsPage(Text(verbatim: library.title), identifier: "settings.libraries.recommended.screen") {
            if isLoading {
                Section {
                    PlinxLoadingStateView(role: .inline)
                        .frame(maxWidth: .infinity)
                }
            } else if let errorMessage {
                Section {
                    PlinxStateView(.error, verbatimMessage: errorMessage, onRetry: {
                        Task { await loadSections() }
                    })
                }
            } else if sections.isEmpty {
                Section {
                    Text("settings.libraryViews.empty", tableName: "Plinx")
                        .foregroundStyle(.textSecondary)
                }
            } else {
                Section {
                    #if os(tvOS)
                    ForEach(Array(sections.enumerated()), id: \.element.id) { index, section in
                        HStack(spacing: PlinxSettingsMetrics.rowSpacing) {
                            Toggle(isOn: visibilityBinding(for: section)) {
                                Text(section.title)
                            }
                            .plinxSettingsFocus("settings.recommended.\(section.id)")
                            Button { moveSection(at: index, by: -1) } label: {
                                Image(systemName: "arrow.up")
                            }
                            .buttonStyle(PlinxSettingsActionButtonStyle())
                            .focusEffectDisabled()
                            .disabled(index == 0)
                            .accessibilityLabel(Text("settings.actions.moveUp", tableName: "Plinx"))
                            .plinxSettingsFocus("settings.recommended.\(section.id).up", exitsLeft: false)
                            Button { moveSection(at: index, by: 1) } label: {
                                Image(systemName: "arrow.down")
                            }
                            .buttonStyle(PlinxSettingsActionButtonStyle())
                            .focusEffectDisabled()
                            .disabled(index == sections.count - 1)
                            .accessibilityLabel(Text("settings.actions.moveDown", tableName: "Plinx"))
                            .plinxSettingsFocus("settings.recommended.\(section.id).down", exitsLeft: false)
                        }
                    }
                    #else
                    ForEach(sections) { section in
                        Toggle(isOn: visibilityBinding(for: section)) {
                            Text(section.title)
                        }
                    }
                    .onMove(perform: moveSections)
                    #endif
                } header: {
                    Text("settings.libraries.recommendedRows", tableName: "Plinx")
                } footer: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("settings.libraryViews.description", tableName: "Plinx")
                        Text(.everyProfile)
                    }
                }
            }
        }
        #if !os(tvOS)
        .environment(\.editMode, .constant(.active))
        #endif
        .task {
            await loadSections()
        }
    }

    private func visibilityBinding(for section: RecommendSection) -> Binding<Bool> {
        Binding(
            get: { !hiddenIds.contains(section.id) },
            set: { isVisible in
                settingsManager.plinxSetRecommendSectionHidden(!isVisible, library: library, sectionId: section.id)
            }
        )
    }

    private func moveSections(from source: IndexSet, to destination: Int) {
        sections.move(fromOffsets: source, toOffset: destination)
        settingsManager.plinxSetRecommendSectionOrder(sections.map(\.id), library: library)
    }

    private func moveSection(at index: Int, by offset: Int) {
        let destination = index + offset
        guard sections.indices.contains(index), sections.indices.contains(destination) else { return }
        sections.swapAt(index, destination)
        settingsManager.plinxSetRecommendSectionOrder(sections.map(\.id), library: library)
    }

    /// The rows a child can see on this library's Recommended tab, the
    /// server's and Plinx's own, without the rows the content gate emptied.
    private func loadSections() async {
        guard let services = registry.services(for: library.server) else {
            sections = []
            errorMessage = String(localized: "server.unavailable.message")
            return
        }

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        switch await LibraryRecommendSectionsLoader.load(
            library: library,
            services: services,
            settingsManager: settingsManager
        ) {
        case let .sections(loaded)?:
            sections = loaded
        case let .failed(message)?:
            sections = []
            errorMessage = message
        case nil:
            return
        }
    }
}
