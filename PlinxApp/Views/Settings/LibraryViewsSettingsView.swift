import SwiftUI
import PlinxCore
import PlinxUI

struct LibraryViewsSettingsView: View {
    @Environment(SettingsManager.self) private var settingsManager
    @Environment(LibraryStore.self) private var libraryStore

    var body: some View {
        List {
            Section {
                Toggle(
                    isOn: Binding(
                        get: { settingsManager.interface.displayCollections },
                        set: { settingsManager.setDisplayCollections($0) }
                    )
                ) {
                    Label {
                        Text("settings.libraryViews.collectionButton", tableName: "Plinx")
                    } icon: {
                        Image(systemName: "rectangle.stack.fill")
                    }
                }
            } header: {
                Text("settings.libraryViews.title", tableName: "Plinx")
            }

            Section("Libraries") {
                ForEach(librariesWithRecommendations, id: \.identity) { library in
                    NavigationLink {
                        LibraryViewSectionsConfigurationView(library: library)
                    } label: {
                        Label {
                            LibrarySettingsLabel(
                                title: library.title,
                                subtitle: libraryStore.showsServerNames ? libraryStore.serverName(for: library) : nil
                            )
                        } icon: {
                            Image(systemName: library.iconName)
                        }
                    }
                    #if os(tvOS)
                    .plinxSettingsListButton()
                    #endif
                }
            }
        }
        .navigationTitle(Text("settings.libraryViews.title", tableName: "Plinx"))
        #if os(tvOS)
        .listStyle(.plain)
        #else
        .navigationBarTitleDisplayMode(.large)
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        #endif
        .background(Color.appBackground.ignoresSafeArea())
        .plinxSettingsChrome()
        .task {
            if libraryStore.libraries.isEmpty {
                try? await libraryStore.loadLibraries()
            }
        }
    }

    /// Libraries whose detail screen has a Recommended tab to configure.
    private var librariesWithRecommendations: [Library] {
        PlinxLibraryVisibility.browsableLibraries(libraryStore.libraries).filter { library in
            LibraryDetailTab.available(
                for: library,
                provider: library.server.provider,
                displaysCollections: settingsManager.interface.displayCollections,
                displaysPlaylists: false
            ).contains(.recommended)
        }
    }
}

/// One row of a library's Recommended tab, as Settings > Library Views lists it.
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
            for: library.id,
            availableSectionIds: available.map(\.id)
        )
        let byID = Dictionary(available.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let ordered = orderedIDs.compactMap { byID[$0] }
        let orderedSet = Set(ordered.map(\.id))
        return .sections(ordered + available.filter { !orderedSet.contains($0.id) })
    }
}

private struct LibraryViewSectionsConfigurationView: View {
    private typealias RecommendSection = LibraryRecommendSection

    let library: Library

    @Environment(SettingsManager.self) private var settingsManager
    @Environment(ServerRegistry.self) private var registry

    @State private var sections: [RecommendSection] = []
    @State private var isLoading = false
    @State private var errorMessage: String?

    private var hiddenIds: Set<String> {
        Set(settingsManager.plinxLibraryViewSettings(for: library.id).hiddenRecommendSectionIds)
    }

    var body: some View {
        List {
            if isLoading {
                Section {
                    HStack {
                        Spacer()
                        ProgressView().tint(.accentColor)
                        Spacer()
                    }
                }
            } else if let errorMessage {
                Section {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                }
            } else if sections.isEmpty {
                Section {
                    Text("settings.libraryViews.empty", tableName: "Plinx")
                        .foregroundStyle(.secondary)
                }
            } else {
                Section {
                    #if os(tvOS)
                    ForEach(Array(sections.enumerated()), id: \.element.id) { index, section in
                        HStack {
                            Toggle(
                                isOn: Binding(
                                    get: { !hiddenIds.contains(section.id) },
                                    set: { isVisible in
                                        settingsManager.plinxSetRecommendSectionHidden(!isVisible, libraryId: library.id, sectionId: section.id)
                                    }
                                )
                            ) {
                                Text(section.title)
                            }
                            Spacer()
                            Button { moveSection(at: index, by: -1) } label: {
                                Label {
                                    Text("settings.actions.moveUp", tableName: "Plinx")
                                } icon: {
                                    Image(systemName: "arrow.up")
                                }
                            }
                            .buttonStyle(PlinxSettingsActionButtonStyle())
                            .focusEffectDisabled()
                            .disabled(index == 0)
                            .accessibilityLabel(Text("settings.actions.moveUp", tableName: "Plinx"))
                            Button { moveSection(at: index, by: 1) } label: {
                                Label {
                                    Text("settings.actions.moveDown", tableName: "Plinx")
                                } icon: {
                                    Image(systemName: "arrow.down")
                                }
                            }
                            .buttonStyle(PlinxSettingsActionButtonStyle())
                            .focusEffectDisabled()
                            .disabled(index == sections.count - 1)
                            .accessibilityLabel(Text("settings.actions.moveDown", tableName: "Plinx"))
                        }
                    }
                    #else
                    ForEach(sections) { section in
                        Toggle(
                            isOn: Binding(
                                get: { !hiddenIds.contains(section.id) },
                                set: { isVisible in
                                    settingsManager.plinxSetRecommendSectionHidden(!isVisible, libraryId: library.id, sectionId: section.id)
                                }
                            )
                        ) {
                            Text(section.title)
                        }
                    }
                    .onMove(perform: moveSections)
                    #endif
                } footer: {
                    Text("settings.libraryViews.description", tableName: "Plinx")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle(library.title)
        #if os(tvOS)
        .listStyle(.plain)
        #else
        .navigationBarTitleDisplayMode(.inline)
        .listStyle(.insetGrouped)
        #endif
        .environment(\.editMode, .constant(.active))
        .plinxSettingsChrome()
        .task {
            await loadSections()
        }
    }

    private func moveSections(from source: IndexSet, to destination: Int) {
        sections.move(fromOffsets: source, toOffset: destination)
        settingsManager.plinxSetRecommendSectionOrder(sections.map(\.id), libraryId: library.id)
    }

    private func moveSection(at index: Int, by offset: Int) {
        let destination = index + offset
        guard sections.indices.contains(index), sections.indices.contains(destination) else { return }
        sections.swapAt(index, destination)
        settingsManager.plinxSetRecommendSectionOrder(sections.map(\.id), libraryId: library.id)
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
