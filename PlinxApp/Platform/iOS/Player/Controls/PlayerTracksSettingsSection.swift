import PlinxUI
import SwiftUI

/// Audio, subtitles and their sync, as the player's Settings panel shows them at its top.
struct PlayerTracksSettingsModel: Hashable {
    var audioTracks: [PlaybackSettingsTrack]
    var subtitleTracks: [PlaybackSettingsTrack]
    var selectedAudioTrackID: Int?
    var selectedSubtitleTrackID: Int?
    var nightMode: Bool
    var dialogueBoost: DialogueBoost
    var isAudioShapingAvailable: Bool
    var canSearchSubtitles: Bool
    var canResetTrackSelections: Bool
    var syncItems: [PlaybackOffsetMenuItem]
    var subtitleAppearance: SubtitleAppearanceAvailability

    /// A subtitle offset is active: the Settings button and the Subtitles row show a dot.
    var showsIndicator: Bool {
        syncItems.contains { $0.kind == .subtitles && $0.isActive }
    }

    var selectedAudioTitle: String? {
        audioTracks.first { $0.id == selectedAudioTrackID }?.title
    }

    var selectedSubtitleTitle: String? {
        subtitleTracks.first { $0.id == selectedSubtitleTrackID }?.title
    }

    /// Subtitle search downloads from the server, which is a parent-only action: kids never see it.
    func kidSafe(isParentUnlocked: Bool) -> Self {
        var model = self
        model.canSearchSubtitles = canSearchSubtitles && isParentUnlocked
        return model
    }
}

struct PlayerTracksSettingsActions {
    var onSelectAudio: (Int?) -> Void
    var onSelectSubtitle: (Int?) -> Void
    var onSetNightMode: (Bool) -> Void
    var onSelectDialogueBoost: (DialogueBoost) -> Void
    var onSearchSubtitles: () -> Void
    var onResetTrackSelections: () -> Void
    var onSelectSync: (PlaybackOffsetKind) -> Void
    var onShowSubtitleAppearance: () -> Void
}

/// The first section of the player's Settings panel: an Audio and a Subtitles row, each opening its own page
/// with the tracks, sync and the related options. Must sit inside the panel's `NavigationStack`.
struct PlayerTracksSettingsSection: View {
    let model: PlayerTracksSettingsModel
    let actions: PlayerTracksSettingsActions

    var body: some View {
        Section {
            NavigationLink {
                PlayerAudioSettingsPage(model: model, actions: actions)
            } label: {
                PlayerTracksSettingsRow(
                    title: "player.settings.audio",
                    value: model.selectedAudioTitle,
                    systemImage: "waveform",
                    showsIndicator: false
                )
            }
            .accessibilityIdentifier("player.settings.audio")

            NavigationLink {
                PlayerSubtitleSettingsPage(model: model, actions: actions)
            } label: {
                PlayerTracksSettingsRow(
                    title: "player.settings.subtitles",
                    value: model.selectedSubtitleTitle ?? String(localized: "player.settings.subtitles.off"),
                    systemImage: "captions.bubble",
                    showsIndicator: model.showsIndicator
                )
            }
            .accessibilityIdentifier("player.settings.subtitles")

            if model.canResetTrackSelections {
                Button(action: actions.onResetTrackSelections) {
                    Label("player.settings.tracks.reset", systemImage: "arrow.counterclockwise")
                }
            }
        } header: {
            Text("player.tracks.title")
        }
    }
}

private struct PlayerTracksSettingsRow: View {
    let title: LocalizedStringKey
    let value: String?
    let systemImage: String
    let showsIndicator: Bool

    var body: some View {
        LabeledContent {
            HStack(spacing: 6) {
                if showsIndicator {
                    PlaybackOffsetIndicator()
                }
                if let value {
                    Text(value)
                        .lineLimit(1)
                }
            }
        } label: {
            Label(title, systemImage: systemImage)
        }
    }
}

private struct PlayerAudioSettingsPage: View {
    let model: PlayerTracksSettingsModel
    let actions: PlayerTracksSettingsActions

    var body: some View {
        List {
            Section {
                if model.audioTracks.isEmpty {
                    Text("player.settings.audio.empty")
                        .foregroundStyle(.textSecondary)
                }
                ForEach(model.audioTracks) { track in
                    TrackSelectionRow(
                        title: track.title,
                        subtitle: track.subtitle,
                        isSelected: model.selectedAudioTrackID == track.id
                    ) {
                        actions.onSelectAudio(track.track.id)
                    }
                }
            }

            PlayerSyncSettingsRow(kind: .audio, model: model, actions: actions)

            Section {
                Toggle(isOn: Binding(get: { model.nightMode }, set: { actions.onSetNightMode($0) })) {
                    Text("settings.playback.nightMode")
                }

                Picker(selection: Binding(get: { model.dialogueBoost }, set: { actions.onSelectDialogueBoost($0) })) {
                    ForEach(DialogueBoost.allCases) { boost in
                        Text(boost.title).tag(boost)
                    }
                } label: {
                    Text("settings.playback.dialogueBoost")
                }
                .pickerStyle(.menu)
            } header: {
                Text("settings.playback.audioEnhancements")
            } footer: {
                if !model.isAudioShapingAvailable {
                    Text("player.settings.audioEnhancements.unavailable")
                }
            }
        }
        .listStyle(.insetGrouped)
        .plinxNavigationBarNeverMinimizes()
        .navigationTitle("player.settings.audio")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct PlayerSubtitleSettingsPage: View {
    let model: PlayerTracksSettingsModel
    let actions: PlayerTracksSettingsActions

    var body: some View {
        List {
            Section {
                TrackSelectionRow(
                    title: String(localized: "player.settings.subtitles.off"),
                    isSelected: model.selectedSubtitleTrackID == nil
                ) {
                    actions.onSelectSubtitle(nil)
                }
                ForEach(model.subtitleTracks) { track in
                    TrackSelectionRow(
                        title: track.title,
                        subtitle: track.subtitle,
                        isSelected: model.selectedSubtitleTrackID == track.id
                    ) {
                        actions.onSelectSubtitle(track.track.id)
                    }
                }
            }

            PlayerSyncSettingsRow(kind: .subtitles, model: model, actions: actions)

            Section {
                Button(action: actions.onShowSubtitleAppearance) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("player.settings.subtitles.appearance")
                        if let message = model.subtitleAppearance.message {
                            Text(message)
                                .font(.footnote)
                                .foregroundStyle(.textSecondary)
                        }
                    }
                }
                .disabled(!model.subtitleAppearance.isAvailable)
                .accessibilityIdentifier("player.settings.subtitles.appearance")

                if model.canSearchSubtitles {
                    Button("subtitles.search.action", action: actions.onSearchSubtitles)
                }
            }
        }
        .listStyle(.insetGrouped)
        .plinxNavigationBarNeverMinimizes()
        .navigationTitle("player.settings.subtitles")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Opens the sync bar over the video; the panel closes so the picture can be watched while adjusting.
private struct PlayerSyncSettingsRow: View {
    let kind: PlaybackOffsetKind
    let model: PlayerTracksSettingsModel
    let actions: PlayerTracksSettingsActions

    var body: some View {
        if let item = model.syncItems.first(where: { $0.kind == kind }) {
            Section {
                Button {
                    actions.onSelectSync(kind)
                } label: {
                    LabeledContent {
                        HStack(spacing: 6) {
                            if item.kind == .subtitles, item.isActive {
                                PlaybackOffsetIndicator()
                            }
                            Text(item.value)
                        }
                    } label: {
                        Text(item.kind.title)
                    }
                }
                .disabled(!item.availability.isAvailable)
                .accessibilityIdentifier("player.settings.sync.\(kind == .audio ? "audio" : "subtitles")")
            } footer: {
                if let message = item.availability.message {
                    Text(message)
                }
            }
        }
    }
}
