#if DEBUG && !os(tvOS)
import PlinxUI
import SwiftUI

/// The iPhone and iPad `playerTracks` UI-test route: the player's real Tracks header button and menu
/// (`PlayerTracksMenuButton`) with fixture tracks, so the menu is checked without a playback session.
/// English audio starts selected; choosing a track updates the selection as the player does.
struct PlayerTracksMenuUITestHarness: View {
    @State private var selectedAudioTrackID: Int? = 1
    @State private var selectedSubtitleTrackID: Int?

    var body: some View {
        VStack(spacing: 24) {
            Text(verbatim: "Player tracks")
                .font(.sectionTitle)
                .foregroundStyle(.textPrimary)

            PlayerTracksMenuButton(model: model, actions: actions)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
    }

    private var model: PlayerTracksMenuModel {
        PlayerTracksMenuModel(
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
            syncItems: [],
            subtitleAppearance: .available
        )
    }

    private var actions: PlayerTracksMenuActions {
        PlayerTracksMenuActions(
            onPresentationChanged: { _ in },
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
