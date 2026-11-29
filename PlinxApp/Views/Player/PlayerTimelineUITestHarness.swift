#if DEBUG
import SwiftUI

/// Deterministic fixture reached only through the existing --ui-testing route.
/// Uses the production timeline and the same begin/reset/commit binding order
/// as the upstream player, without requiring a Plex session or playback engine.
struct PlayerTimelineUITestHarness: View {
    @State private var position: Double
    @State private var playbackPosition: Double
    @State private var begins = 0
    @State private var commits = 0
    @State private var isScrubbing = false
    @State private var showsTimeline = true
    /// `PLINX_TIMELINE_PAUSED=1` starts paused (flat hump); the full overlay starts paused unless it says `0`.
    @State private var isPaused: Bool
    #if os(tvOS)
    @State private var sleepTimer = SleepTimer()
    #endif
    private let duration: Double?
    private let fullOverlay: Bool

    init() {
        let environment = ProcessInfo.processInfo.environment
        let initial = Double(environment["PLINX_TIMELINE_POSITION"] ?? "50") ?? 50
        _position = State(initialValue: initial)
        _playbackPosition = State(initialValue: initial)
        duration = environment["PLINX_TIMELINE_UNAVAILABLE"] == "1" ? nil : 100
        fullOverlay = environment["PLINX_TIMELINE_OVERLAY"] == "1"
        _isPaused = State(initialValue: environment["PLINX_TIMELINE_PAUSED"].map { $0 == "1" } ?? fullOverlay)
    }

    var body: some View {
        if fullOverlay {
            controls
                .background(Color.black.ignoresSafeArea())
        } else {
            isolatedTimeline
        }
    }

    private var isolatedTimeline: some View {
        VStack(spacing: 24) {
            Text("Player timeline")
                .font(.title)
            HStack(spacing: 20) {
                metric("Position", value: String(format: "%.2f", position), id: "position")
                metric("Begins", value: String(begins), id: "begins")
                metric("Commits", value: String(commits), id: "commits")
                metric("Scrubbing", value: isScrubbing ? "yes" : "no", id: "scrubbing")
                metric("Paused", value: isPaused ? "yes" : "no", id: "paused")
            }
            Spacer()
            if showsTimeline {
                PlayerTimelineView(
                    position: $position,
                    duration: duration,
                    bufferedAhead: 15,
                    playbackPosition: playbackPosition,
                    onEditingChanged: editingChanged,
                    isPaused: isPaused
                )
            }
            Button("Hide timeline") {
                showsTimeline.toggle()
            }
            .accessibilityIdentifier("timeline.fixture.hide")
            Button(isPaused ? "Play" : "Pause") {
                isPaused.toggle()
            }
            .accessibilityIdentifier("timeline.fixture.playPause")
        }
        .padding(40)
        .foregroundStyle(.white)
        .background(Color.black.ignoresSafeArea())
    }

    @ViewBuilder
    private var controls: some View {
        #if os(tvOS)
        PlayerControlsView(
            state: PlayerControlsState(
                media: nil,
                isPaused: isPaused,
                badges: PlayerControlBadge.playback(resolution: "4K", format: nil),
                duration: duration,
                bufferedAhead: 15,
                bufferBasePosition: playbackPosition,
                showsEndsAtTime: false,
                showsClock: false,
                isScrubbing: isScrubbing,
                sleepTimer: sleepTimer,
                chapters: [],
                showsChaptersOnTimeline: false,
                skipSegments: [],
                scrubPreview: nil,
                seekBackwardSeconds: 10,
                seekForwardSeconds: 30,
                skipMarkerTitle: "Skip Intro",
                isSharePlay: false,
                hasInfoPanel: false,
                live: nil,
                settingsControl: nil,
                showsSubtitleOffsetIndicator: false,
                settingsFocusGeneration: 0,
                isShowingPanel: false
            ),
            actions: PlayerControlsActions(
                playPause: {},
                seekBackward: {},
                seekForward: {},
                scrubbingChanged: editingChanged,
                scrubbingCancelled: scrubbingCancelled,
                skipMarker: {},
                showInfoPanel: {},
                userInteraction: {},
                showAudioSettings: {},
                showSubtitleSettings: {},
                showSettings: {},
                goLive: {},
                showLiveChannels: {},
                previousChannel: {},
                nextChannel: {}
            ),
            position: $position
        )
        #else
        PlayerControlsView(
            media: nil,
            isPaused: isPaused,
            isBuffering: false,
            videoResolution: "4K",
            videoFormatBadge: nil,
            position: $position,
            duration: duration,
            bufferedAhead: 15,
            bufferBasePosition: playbackPosition,
            showsEndsAtTime: false,
            isScrubbing: isScrubbing,
            onDismiss: {},
            tracksMenu: PlayerTracksMenuModel(
                audioTracks: [],
                subtitleTracks: [],
                selectedAudioTrackID: nil,
                selectedSubtitleTrackID: nil,
                nightMode: false,
                dialogueBoost: .off,
                isAudioShapingAvailable: false,
                canSearchSubtitles: false,
                canResetTrackSelections: false,
                syncItems: [],
                subtitleAppearance: .available
            ),
            tracksMenuActions: PlayerTracksMenuActions(
                onPresentationChanged: { _ in },
                onSelectAudio: { _ in },
                onSelectSubtitle: { _ in },
                onSetNightMode: { _ in },
                onSelectDialogueBoost: { _ in },
                onSearchSubtitles: {},
                onResetTrackSelections: {},
                onSelectSync: { _ in },
                onShowSubtitleAppearance: {}
            ),
            onShowSettings: {},
            chapters: [],
            showsChaptersOnTimeline: false,
            skipSegments: [],
            scrubPreview: nil,
            onSeekBackward: {},
            onPlayPause: {},
            onSeekForward: {},
            seekBackwardSeconds: 10,
            seekForwardSeconds: 30,
            onScrubbingChanged: editingChanged,
            skipMarkerTitle: "Skip Intro",
            onSkipMarker: {},
            isLocked: false,
            onToggleLock: {},
            isSharePlay: false,
            showsPictureInPicture: false,
            isPictureInPictureEnabled: false,
            onStartPictureInPicture: {},
            hasInfoPanel: false,
            onShowInfoPanel: {},
            isLive: false,
            behindLiveSeconds: 0,
            isAtLiveEdge: true,
            lastLiveChannel: nil,
            onGoLive: {},
            onShowLiveChannels: {},
            onLastLiveChannel: {},
            canSwitchPreviousChannel: false,
            canSwitchNextChannel: false,
            onPreviousChannel: {},
            onNextChannel: {},
            sleepTimer: nil
        )
        #endif
    }

    private func editingChanged(_ editing: Bool) {
        isScrubbing = editing
        if editing {
            begins += 1
            position = playbackPosition
        } else {
            commits += 1
            playbackPosition = position
        }
    }

    /// Back during a scrub: the playhead returns without a commit.
    private func scrubbingCancelled() {
        isScrubbing = false
        position = playbackPosition
    }

    private func metric(_ name: String, value: String, id: String) -> some View {
        Text("\(name): \(value)")
            .font(.caption.monospacedDigit())
            .accessibilityLabel(name)
            .accessibilityValue(value)
            .accessibilityIdentifier("timeline.fixture.\(id)")
    }
}
#endif
