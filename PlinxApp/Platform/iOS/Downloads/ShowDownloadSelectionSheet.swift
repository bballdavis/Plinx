import Observation
import SwiftUI
import PlinxUI

/// What the episode picker offers: a series can switch between its seasons, a season stays on itself.
enum EpisodeDownloadSelectionScope: Equatable {
    case show
    case season(String)

    var allowsSeasonSwitching: Bool {
        self == .show
    }
}

/// Selection rules of the episode picker. Completed downloads stay listed but can never be selected or submitted.
enum EpisodeDownloadSelectionPolicy {
    static func selectableEpisodeIDs(
        _ episodeIDs: [String],
        statusForRatingKey: (String) -> DownloadStatus?,
    ) -> Set<String> {
        Set(episodeIDs.filter { statusForRatingKey($0) != .completed })
    }

    /// De-duplicated, in a stable order, and re-checked against the current status at submission.
    static func orderedSubmissionIDs(
        _ selectedEpisodeIDs: Set<String>,
        statusForRatingKey: (String) -> DownloadStatus?,
    ) -> [String] {
        selectedEpisodeIDs
            .filter { statusForRatingKey($0) != .completed }
            .sorted()
    }
}

@MainActor
struct ShowDownloadSelectionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(SettingsManager.self) private var settingsManager
    @Bindable var viewModel: MediaDetailViewModel
    let scope: EpisodeDownloadSelectionScope
    let services: MediaServices
    let defaultQuality: TranscodeQualityPreset
    let onSubmitSelection: ([String], TranscodeQualityPreset, MediaTrackPreference, MediaVersionRequest) async -> Void
    let statusForIdentity: (MediaIdentity) -> DownloadStatus?

    @State private var selectedSeasonID: String?
    @State private var selectedEpisodeIDs: Set<String> = []
    @State private var isSubmitting = false
    @State private var optionsModel: DownloadOptionsViewModel?

    var body: some View {
        List {
            if let optionsModel {
                DownloadOptionsSections(model: optionsModel)
            }
            seasonSection
            quickActionsSection
            episodesSection
        }
        .accessibilityIdentifier("downloads.episodeSelection")
        .plinxNavigationBarNeverMinimizes()
        .navigationTitle("downloads.sheet.title")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("common.actions.cancel") {
                    dismiss()
                }
                .accessibilityIdentifier("downloads.episodeSelection.cancel")
            }

            ToolbarItem(placement: .topBarTrailing) {
                Button(submitButtonTitle) {
                    submitSelection()
                }
                .accessibilityIdentifier("downloads.episodeSelection.submit")
                .disabled(effectiveSelectionCount == 0 || isSubmitting)
            }
        }
        .task {
            await initializeSheet()
        }
        .onChange(of: selectedSeasonID) { _, newSeasonID in
            guard scope.allowsSeasonSwitching, let newSeasonID else { return }
            Task {
                await viewModel.selectSeason(id: newSeasonID)
                configureOptionsModel()
            }
        }
    }

    @ViewBuilder
    private var seasonSection: some View {
        if case .season = scope {
            Section("downloads.sheet.bySeason") {
                Text(viewModel.media.title)
            }
        } else if let error = viewModel.seasonsErrorMessage {
            Section {
                loadError(error) {
                    await viewModel.loadSeasonsIfNeeded(forceReload: true)
                }
            }
        } else if viewModel.isLoadingSeasons, viewModel.seasons.isEmpty {
            Section {
                ProgressView("media.detail.loadingSeasons")
            }
        } else if viewModel.seasons.isEmpty {
            Section {
                Text("media.detail.noSeasons")
                    .foregroundStyle(.textSecondary)
            }
        } else {
            Section("downloads.sheet.bySeason") {
                Picker(
                    "media.detail.season",
                    selection: Binding(
                        get: {
                            selectedSeasonID ?? viewModel.selectedSeasonId ?? viewModel.seasons.first?.id ?? ""
                        },
                        set: { newValue in
                            selectedSeasonID = newValue
                        },
                    ),
                ) {
                    ForEach(viewModel.seasons, id: \.id) { season in
                        Text(season.title)
                            .tag(season.id)
                    }
                }
                .pickerStyle(.menu)
            }
        }
    }

    private var quickActionsSection: some View {
        Section("downloads.sheet.quickActions") {
            Button("downloads.sheet.selectAll") {
                selectedEpisodeIDs.formUnion(selectableEpisodeIDsInCurrentSeason)
            }
            .accessibilityIdentifier("downloads.episodeSelection.selectAll")
            .disabled(selectableEpisodeIDsInCurrentSeason.isEmpty)

            Button("downloads.sheet.clearSelection") {
                selectedEpisodeIDs = []
            }
            .disabled(selectedEpisodeIDs.isEmpty)

            Text("downloads.sheet.selectedCount \(effectiveSelectionCount)")
                .font(.facts)
                .foregroundStyle(.textSecondary)
        }
    }

    private var episodesSection: some View {
        Section("downloads.sheet.byEpisode") {
            if let error = viewModel.episodesErrorMessage {
                loadError(error) {
                    guard let seasonID = currentSeasonID else { return }
                    await viewModel.selectSeason(id: seasonID)
                }
            } else if viewModel.isLoadingEpisodes, viewModel.episodes.isEmpty {
                ProgressView("media.detail.loadingEpisodes")
            } else if viewModel.episodes.isEmpty {
                Text("media.detail.noEpisodes")
                    .foregroundStyle(.textSecondary)
            } else {
                ForEach(viewModel.episodes, id: \.id) { episode in
                    episodeRow(episode)
                }
            }
        }
    }

    private func episodeRow(_ episode: MediaItem) -> some View {
        let isDownloaded = isAlreadyDownloaded(episodeID: episode.id)
        let isSelected = selectedEpisodeIDs.contains(episode.id) && !isDownloaded
        return Button {
            toggleEpisodeSelection(episode.id)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? .selectionAccent : .textTertiary)

                VStack(alignment: .leading, spacing: 2) {
                    Text(episodeNumberTitle(for: episode))
                        .font(.cardTitle)
                        .foregroundStyle(.textPrimary)

                    if !episode.shouldHideSpoilerSummary(at: settingsManager.interface.spoilerProtection) {
                        Text(episode.title)
                            .font(.cardMetadata)
                            .foregroundStyle(.textSecondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 0)

                statusIndicator(for: episode.identity)
            }
        }
        .buttonStyle(.plain)
        .disabled(isDownloaded)
        .opacity(isDownloaded ? 0.6 : 1)
        .accessibilityIdentifier("downloads.episodeSelection.episode.\(episode.id)")
    }

    @ViewBuilder
    private func statusIndicator(for identity: MediaIdentity) -> some View {
        switch statusForIdentity(identity) {
        case .completed:
            Image(systemName: "arrow.down.circle.fill")
                .foregroundStyle(.success)
        case .preparing, .downloading:
            ProgressView()
                .controlSize(.small)
        case .queued:
            Image(systemName: "clock.arrow.circlepath")
                .foregroundStyle(.textSecondary)
        case .failed:
            Image(systemName: "exclamationmark.circle")
                .foregroundStyle(.warning)
        case nil:
            EmptyView()
        }
    }

    private var submitButtonTitle: String {
        if isSubmitting {
            return String(localized: "downloads.sheet.submitting")
        }
        return String(localized: "downloads.sheet.submit \(effectiveSelectionCount)")
    }

    private func episodeNumberTitle(for episode: MediaItem) -> String {
        guard let index = episode.index else {
            return String(localized: "downloads.sheet.episodeUnknown")
        }
        return String(localized: "downloads.sheet.episodeNumber \(index)")
    }

    private func toggleEpisodeSelection(_ episodeID: String) {
        guard !isAlreadyDownloaded(episodeID: episodeID) else { return }
        if selectedEpisodeIDs.contains(episodeID) {
            selectedEpisodeIDs.remove(episodeID)
        } else {
            selectedEpisodeIDs.insert(episodeID)
        }
    }

    private func initializeSheet() async {
        let initialSeasonID: String
        switch scope {
        case .show:
            await viewModel.loadSeasonsIfNeeded()
            guard !viewModel.seasons.isEmpty,
                  let seasonID = selectedSeasonID ?? viewModel.selectedSeasonId ?? viewModel.seasons.first?.id
            else { return }
            initialSeasonID = seasonID
        case let .season(seasonID):
            initialSeasonID = seasonID
        }

        selectedSeasonID = initialSeasonID
        // Episodes already loaded for this season are kept: the picker also works once the server went away.
        await viewModel.selectSeason(id: initialSeasonID)
        configureOptionsModel()
    }

    private var currentSeasonID: String? {
        switch scope {
        case .show:
            selectedSeasonID ?? viewModel.selectedSeasonId
        case let .season(seasonID):
            seasonID
        }
    }

    private func loadError(_ message: String, retry: @escaping @MainActor () async -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.destructive)
            Button("common.actions.retry") {
                Task { await retry() }
            }
        }
    }

    private func configureOptionsModel() {
        let episodes = viewModel.episodes
        guard let episodeID = (episodes.first(where: { !$0.isFullyWatched }) ?? episodes.first)?.id else { return }
        optionsModel = DownloadOptionsViewModel(
            itemID: episodeID,
            kind: .episode,
            services: services,
            defaultQuality: optionsModel?.quality ?? defaultQuality,
        )
        Task { await optionsModel?.loadIfNeeded() }
    }

    private func submitSelection() {
        let orderedEpisodeIDs = EpisodeDownloadSelectionPolicy.orderedSubmissionIDs(
            selectedEpisodeIDs,
            statusForRatingKey: status(ofEpisodeID:),
        )
        guard !orderedEpisodeIDs.isEmpty else { return }

        isSubmitting = true
        Task {
            await onSubmitSelection(
                orderedEpisodeIDs,
                optionsModel?.quality ?? defaultQuality,
                (optionsModel?.preference ?? .serverDefault).matchingAcrossItems,
                optionsModel?.versionRequest ?? .automatic,
            )
            isSubmitting = false
            dismiss()
        }
    }

    private var effectiveSelectionCount: Int {
        selectedEpisodeIDs.count(where: { !isAlreadyDownloaded(episodeID: $0) })
    }

    private var selectableEpisodeIDsInCurrentSeason: Set<String> {
        EpisodeDownloadSelectionPolicy.selectableEpisodeIDs(
            viewModel.episodes.map(\.id),
            statusForRatingKey: status(ofEpisodeID:),
        )
    }

    private func isAlreadyDownloaded(episodeID: String) -> Bool {
        status(ofEpisodeID: episodeID) == .completed
    }

    /// Selections can span seasons of a series, so an episode is looked up on the sheet's server rather than in the
    /// episodes listed right now.
    private func status(ofEpisodeID episodeID: String) -> DownloadStatus? {
        statusForIdentity(MediaIdentity(server: services.identity, itemID: episodeID))
    }
}
