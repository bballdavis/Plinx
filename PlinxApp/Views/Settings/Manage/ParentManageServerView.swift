import Observation
import PlinxUI
import SwiftUI

/// Manage > a server: Find a Title, then the server's movie and TV libraries with their actions. Libraries hidden
/// for the active profile are listed too (decision 8A): library actions show no titles.
struct ParentManageServerView: View {
    let serverName: String
    let services: MediaServices
    let approver: ParentPINApprover

    @Environment(SettingsManager.self) private var settingsManager
    @Environment(SessionManager.self) private var sessionManager
    @State private var search = ManageTitleSearch()
    @State private var libraries: [Library] = []
    @State private var librariesState = LoadState.loading

    private enum LoadState: Equatable {
        case loading
        case loaded
        case failed
    }

    private var libraryActions: LibraryManageActions {
        LibraryManageActions(services: services, isReachable: true, approver: approver)
    }

    private var hiddenLibraries: Set<LibraryIdentity> {
        PlinxLibraryVisibility.hiddenLibraries(settingsManager: settingsManager, sessionManager: sessionManager)
    }

    var body: some View {
        PlinxSettingsPage(Text(verbatim: serverName), identifier: "manage.server.page") {
            Section {
                #if os(tvOS)
                // The Plinx entry control: SwiftUI's tvOS `TextField` paints a white editing plate.
                PlinxTVTextEntry(
                    text: $search.query,
                    placeholder: String(localized: "manage.search.placeholder", table: "Plinx"),
                    submitKind: .search,
                    showsSurface: true,
                    onSubmit: { search.submit() }
                )
                .plinxSettingsTextEntry()
                .plinxSettingsFocus("manage.search", isDefault: true)
                .accessibilityIdentifier("manage.search")
                #else
                TextField(
                    text: $search.query,
                    prompt: Text("manage.search.placeholder", tableName: "Plinx")
                ) {
                    Text("manage.search.section", tableName: "Plinx")
                }
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
                .onSubmit { search.submit() }
                .accessibilityIdentifier("manage.search")
                #endif

                searchResults
            } header: {
                Text("manage.search.section", tableName: "Plinx")
            } footer: {
                Text("manage.search.footer", tableName: "Plinx")
            }

            Section {
                switch librariesState {
                case .loading:
                    ProgressView()
                        .frame(maxWidth: .infinity)
                case .failed:
                    PlinxStateView(
                        .error,
                        verbatimMessage: String(localized: "manage.libraries.failed", table: "Plinx"),
                        actionIdentifier: "manage.libraries.retry",
                        onRetry: {
                            librariesState = .loading
                            Task { await loadLibraries() }
                        }
                    )
                    .frame(maxWidth: .infinity)
                case .loaded where libraries.isEmpty:
                    Text("manage.libraries.empty", tableName: "Plinx")
                        .foregroundStyle(.textSecondary)
                case .loaded:
                    ForEach(libraries) { library in
                        PlinxSettingsLink(
                            Text(verbatim: library.title),
                            systemImage: library.iconName,
                            value: hiddenLibraries.contains(library.identity)
                                ? Text("manage.libraries.hidden", tableName: "Plinx") : nil,
                            identifier: "manage.library.\(library.id)"
                        ) {
                            ParentManageLibraryView(library: library, actions: libraryActions)
                        }
                    }
                }
            } header: {
                Text("manage.libraries.section", tableName: "Plinx")
            } footer: {
                Text("manage.libraries.footer", tableName: "Plinx")
            }
        }
        .task {
            await loadLibraries()
        }
        .task(id: search.query) {
            await search.run(services: services, hiddenLibraries: hiddenLibraries, debounce: .milliseconds(400))
        }
        .onChange(of: search.submissions) {
            Task { await search.run(services: services, hiddenLibraries: hiddenLibraries, debounce: nil) }
        }
    }

    @ViewBuilder
    private var searchResults: some View {
        switch search.state {
        case .idle:
            EmptyView()
        case .searching:
            ProgressView()
                .frame(maxWidth: .infinity)
        case .failed:
            Text("manage.search.failed", tableName: "Plinx")
                .foregroundStyle(.textSecondary)
        case .done where search.results.isEmpty:
            Text("manage.search.empty", tableName: "Plinx")
                .foregroundStyle(.textSecondary)
                .accessibilityIdentifier("manage.search.empty")
        case .done:
            ForEach(search.results) { item in
                PlinxSettingsCustomLink(
                    Text(verbatim: item.title),
                    identifier: "manage.result.\(item.id)"
                ) {
                    ParentManageTitleView(item: item, services: services, approver: approver)
                } label: {
                    ParentManageTitleRow(item: item, services: services)
                }
            }
        }
    }

    private func loadLibraries() async {
        do {
            let all = try await services.library.libraries()
            let actions = libraryActions
            libraries = all.filter { !actions.actions(for: $0).isEmpty }
            librariesState = .loaded
        } catch {
            guard !Task.isCancelled, !error.isCancellation else { return }
            librariesState = .failed
        }
    }
}

/// A title in Find a Title results or a season and episode list: poster, title, then year and kind. Not a playable
/// card: selecting it opens the title's Manage page.
struct ParentManageTitleRow: View {
    let item: MediaItem
    let services: MediaServices

    var body: some View {
        HStack(spacing: PlinxSettingsMetrics.rowSpacing) {
            ItemArtworkView(services: services, kind: .thumb, media: .playable(item))
                .frame(width: posterSize.width, height: posterSize.height)
                .clipShape(RoundedRectangle(cornerRadius: Radius.badge, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: item.title)
                    .foregroundStyle(.textPrimary)
                    .lineLimit(2)
                Text(verbatim: ParentManageTitleRow.facts(for: item))
                    .font(.cardMetadata)
                    .foregroundStyle(.textSecondary)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var posterSize: CGSize {
        #if os(tvOS)
        CGSize(width: 60, height: 90)
        #else
        CGSize(width: 36, height: 54)
        #endif
    }

    /// "Movie · 2024 · PG", with the parts the title has.
    static func facts(for item: MediaItem) -> String {
        var parts = [kindTitle(item.type)]
        if item.type == .episode, let season = item.parentIndex, let episode = item.index {
            parts.append(String(localized: "manage.title.episodeNumber \(season) \(episode)", table: "Plinx"))
        } else if let year = item.year {
            parts.append(String(year))
        }
        if let rating = item.contentRating, !rating.isEmpty {
            parts.append(rating)
        }
        return parts.joined(separator: " · ")
    }

    static func kindTitle(_ kind: MediaKind) -> String {
        switch kind {
        case .movie: String(localized: "manage.kind.movie", table: "Plinx")
        case .series: String(localized: "manage.kind.series", table: "Plinx")
        case .season: String(localized: "manage.kind.season", table: "Plinx")
        case .episode: String(localized: "manage.kind.episode", table: "Plinx")
        default: String(localized: "manage.kind.other", table: "Plinx")
        }
    }
}

/// Find a Title on one server. Search runs through the server's `MediaServices`, so it stays behind the safety
/// boundary and returns only titles the family's policy allows; results from libraries the active profile hides are
/// dropped too, and only movies and shows are listed (seasons and episodes are reached from their show).
@MainActor
@Observable
final class ManageTitleSearch {
    enum State: Equatable {
        case idle
        case searching
        case done
        case failed
    }

    var query = ""
    private(set) var results: [MediaItem] = []
    private(set) var state = State.idle
    /// Bumped when the parent submits the field, to search without waiting.
    private(set) var submissions = 0

    func submit() {
        submissions += 1
    }

    func run(services: MediaServices, hiddenLibraries: Set<LibraryIdentity>, debounce: Duration?) async {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            results = []
            state = .idle
            return
        }
        if let debounce {
            try? await Task.sleep(for: debounce)
            guard !Task.isCancelled else { return }
        }
        state = .searching
        do {
            let found = try await services.search.search(query: query, kinds: [.movie, .series])
            guard !Task.isCancelled, query == self.query.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
            results = Self.manageableResults(found, on: services, hiddenLibraries: hiddenLibraries)
            state = .done
        } catch {
            guard !Task.isCancelled, !error.isCancellation else { return }
            results = []
            state = .failed
        }
    }

    /// Movies and shows that the family's policy allows, from libraries the active profile shows.
    static func manageableResults(
        _ found: [MediaDisplayItem],
        on services: MediaServices,
        hiddenLibraries: Set<LibraryIdentity>,
    ) -> [MediaItem] {
        var seen = Set<String>()
        return found
            .filter { PlinxLibraryVisibility.isVisible($0, on: services.identity, hiddenLibraries: hiddenLibraries) }
            .filter { services.contentGate.isAllowed($0) }
            .compactMap(\.playableItem)
            .filter { [.movie, .series].contains($0.type) && seen.insert($0.id).inserted }
    }
}

/// Manage > a server > a library: its actions, each confirmed first. Empty Trash also asks for the parent PIN.
struct ParentManageLibraryView: View {
    let library: Library
    let actions: LibraryManageActions
    @State private var controller = LibraryManageController()

    var body: some View {
        PlinxSettingsPage(Text(verbatim: library.title), identifier: "manage.library.page") {
            Section {
                LibraryManageMenuItems(library: library, actions: actions, controller: controller)
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text("manage.library.footer", tableName: "Plinx")
                    if actions.actions(for: library).contains(.emptyTrash), actions.pinApprover?.isPINSet != true {
                        Text("manage.pin.needed", tableName: "Plinx")
                    }
                }
            }
        }
        .libraryManagePresentation(controller, actions: actions)
    }
}
