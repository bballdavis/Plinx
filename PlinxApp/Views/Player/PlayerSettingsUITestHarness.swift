#if DEBUG && !os(tvOS)
import PlinxUI
import SwiftUI

/// The iPhone and iPad `playerSettings` UI-test route: the player's real Settings header button and panel
/// (`PlayerSettingsButton`, `PlaybackSettingsView`) with fixture tracks, so the panel's Audio and Subtitles pages
/// are checked without a playback session. English audio starts selected; choosing a track updates the selection
/// as the player does.
struct PlayerSettingsUITestHarness: View {
    @State private var selectedAudioTrackID: Int? = 1
    @State private var selectedSubtitleTrackID: Int?
    @State private var isShowingSettings = false
    @State private var showsPlaybackStatistics = false

    var body: some View {
        VStack(spacing: 24) {
            Text(verbatim: "Player settings")
                .font(.sectionTitle)
                .foregroundStyle(.textPrimary)

            PlayerSettingsButton { isShowingSettings = true }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
        .sheet(isPresented: $isShowingSettings) {
            PlaybackSettingsView(
                tracks: model,
                tracksActions: actions,
                quality: .original,
                showsQualitySelection: true,
                onSelectQuality: { _ in },
                showsPlaybackStatistics: $showsPlaybackStatistics,
                onClose: { isShowingSettings = false }
            )
            .presentationDetents([.medium])
        }
    }

    private var model: PlayerTracksSettingsModel {
        PlayerTracksSettingsModel(
            audioTracks: [
                Self.track(id: 1, type: .audio, title: "English", language: "en", isDefault: true),
                Self.track(id: 2, type: .audio, title: "Spanish", language: "es"),
            ],
            subtitleTracks: [
                Self.track(id: 3, type: .subtitle, title: "English", language: "en"),
            ],
            selectedAudioTrackID: selectedAudioTrackID,
            selectedSubtitleTrackID: selectedSubtitleTrackID,
            nightMode: false,
            dialogueBoost: .off,
            isAudioShapingAvailable: true,
            canSearchSubtitles: false,
            canResetTrackSelections: false,
            syncItems: [
                PlaybackOffsetMenuItem(kind: .audio, milliseconds: 0, availability: .available),
                PlaybackOffsetMenuItem(
                    kind: .subtitles,
                    milliseconds: 0,
                    availability: selectedSubtitleTrackID == nil ? .noSubtitleTrack : .available
                ),
            ],
            subtitleAppearance: .available
        )
    }

    private var actions: PlayerTracksSettingsActions {
        PlayerTracksSettingsActions(
            onSelectAudio: { selectedAudioTrackID = $0 },
            onSelectSubtitle: { selectedSubtitleTrackID = $0 },
            onSetNightMode: { _ in },
            onSelectDialogueBoost: { _ in },
            onSearchSubtitles: {},
            onResetTrackSelections: {},
            onSelectSync: { _ in },
            onShowSubtitleAppearance: {}
        )
    }

    private static func track(
        id: Int,
        type: PlayerTrack.TrackType,
        title: String,
        language: String,
        isDefault: Bool = false
    ) -> PlaybackSettingsTrack {
        PlaybackSettingsTrack(
            track: PlayerTrack(
                id: id,
                ffIndex: id,
                providerStreamID: nil,
                type: type,
                title: title,
                language: language,
                codec: type == .audio ? "aac" : "srt",
                isDefault: isDefault,
                isForced: false,
                isHearingImpaired: false,
                isCommentary: false,
                isExternal: false,
                isSelected: false
            ),
            metadata: nil
        )
    }
}
#endif
