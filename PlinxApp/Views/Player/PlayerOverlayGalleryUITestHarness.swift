#if DEBUG && !os(tvOS)
import PlinxUI
import SwiftUI

/// The iPhone and iPad `playerOverlays` UI-test route: one production player overlay or panel, chosen by
/// `PLINX_PLAYER_OVERLAY`, drawn with fixture media over a stand-in video frame, so the overlays can be captured
/// and compared without a playback session. The services belong to a server that was never connected, so artwork
/// shows its placeholder and nothing reaches the network.
struct PlayerOverlayGalleryUITestHarness: View {
    enum Overlay: String {
        case pauseScreen
        case upNext
        case sleepTimerPrompt
        case infoPanel
        case chapters
        case queue
        case offsetBar
        case subtitleAppearance
        case feedback
    }

    @State private var services = SeasonDownloadFixture.makeUnreachableServices()
    @State private var nextEpisode = NextEpisodePresentation()
    @State private var sleepTimer = SleepTimer()
    @State private var infoTab: PlayerInfoTab
    private let overlay: Overlay

    init() {
        let name = ProcessInfo.processInfo.environment["PLINX_PLAYER_OVERLAY"] ?? ""
        let overlay = Overlay(rawValue: name) ?? .infoPanel
        self.overlay = overlay
        _infoTab = State(initialValue: overlay == .chapters ? .chapters : (overlay == .queue ? .queue : .info))
    }

    var body: some View {
        ZStack {
            content

            Color.clear
                .frame(width: 1, height: 1)
                .accessibilityElement()
                .accessibilityIdentifier("playerOverlays.\(overlay.rawValue)")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // In the background, so the filled image cannot grow the overlay's frame past the screen.
        .background {
            Image("LaunchGradient")
                .resizable()
                .scaledToFill()
                .ignoresSafeArea()
        }
        .environment(services)
    }

    @ViewBuilder
    private var content: some View {
        switch overlay {
        case .pauseScreen:
            PauseScreenOverlay(
                media: Self.movie,
                position: 1_830,
                duration: 6_120,
                showsEndsAtTime: false,
                isLive: false
            )
        case .upNext:
            NextEpisodeOverlay(
                presentation: nextEpisode,
                services: services,
                onPlay: { _ in },
                onClose: {}
            )
            .onAppear {
                let queue = PlaybackQueue(
                    id: UUID(),
                    items: [PlaybackQueueItem(id: UUID(), media: Self.episode(2), providerQueueItemID: nil)],
                    currentIndex: 0,
                    isShuffled: false
                )
                nextEpisode.present(next: PlayerViewModel(queue: queue, services: services), mode: .after30Seconds)
            }
        case .sleepTimerPrompt:
            SleepTimerPromptOverlay(sleepTimer: sleepTimer)
                .onAppear {
                    sleepTimer.start(.duration(minutes: 30))
                    sleepTimer.expire()
                }
        case .infoPanel, .chapters, .queue:
            GeometryReader { proxy in
                PlayerInfoPanelView(
                    media: Self.episode(2),
                    services: services,
                    queueItems: Self.queue,
                    queueCurrentIndex: 1,
                    showsQueue: true,
                    chapters: Self.chapters,
                    currentPosition: 300,
                    selectedTab: $infoTab,
                    onSelectQueueItem: { _ in },
                    onSelectChapter: { _ in },
                    onRestart: {},
                    onClose: {}
                )
                .frame(maxHeight: proxy.size.height * 0.6, alignment: .bottom)
                .frame(maxHeight: .infinity, alignment: .bottom)
            }
        case .offsetBar:
            PlaybackOffsetBar(
                kind: .subtitles,
                milliseconds: 250,
                isApplying: false,
                availability: .available,
                onStep: { _, _ in },
                onReset: {},
                onDone: {}
            )
            .padding(.horizontal, 16)
            .padding(.top, 64)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        case .subtitleAppearance:
            PlayerSubtitleAppearancePanel(availability: .available, onClose: {})
                .frame(height: PlayerSubtitleAppearancePanel.bottomHeight)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .ignoresSafeArea(edges: .bottom)
        case .feedback:
            VStack(spacing: 24) {
                HStack(spacing: 12) {
                    PlayerBadge("4K", systemImage: "sparkles.tv")
                    PlayerBadge("HDR")
                }
                SeekFeedbackView(feedback: SeekFeedback(forward: true, start: 100, target: 130))
                PlayerFeedbackView(message: "Fill", systemImage: "arrow.up.left.and.arrow.down.right")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private static let server = ServerIdentity(provider: .plex, id: "plinx-ui-test-season-server")

    private static var movie: MediaItem {
        media(
            id: "moonbound",
            title: "Moonbound",
            type: .movie,
            summary: "A family science adventure about a curious kid who builds a rocket in the backyard.",
            grandparentTitle: nil,
            index: nil
        )
    }

    private static func episode(_ index: Int) -> MediaItem {
        media(
            id: "fixture-show-s1-e\(index)",
            title: "The Big Race \(index)",
            type: .episode,
            summary: "The friends get ready for the big race across the park.",
            grandparentTitle: "Fixture Show",
            index: index
        )
    }

    private static var queue: [PlaybackQueueItem] {
        (1 ... 4).map { PlaybackQueueItem(id: UUID(), media: episode($0), providerQueueItemID: nil) }
    }

    private static var chapters: [MediaChapter] {
        ["Opening", "The Park", "The Race", "Home Again"].enumerated().map { offset, title in
            MediaChapter(
                id: "chapter-\(offset + 1)",
                title: title,
                index: offset + 1,
                startTime: TimeInterval(offset * 240),
                endTime: TimeInterval((offset + 1) * 240),
                image: nil,
                thumbPath: nil
            )
        }
    }

    private static func media(
        id: String,
        title: String,
        type: MediaKind,
        summary: String,
        grandparentTitle: String?,
        index: Int?
    ) -> MediaItem {
        MediaItem(
            id: id,
            identity: MediaIdentity(server: server, itemID: id),
            guid: "fixture://\(id)",
            summary: summary,
            title: title,
            type: type,
            parentRatingKey: type == .episode ? "fixture-show-s1" : nil,
            grandparentRatingKey: type == .episode ? "fixture-show" : nil,
            genres: ["Family", "Adventure"],
            year: 2026,
            duration: type == .episode ? 1_200 : 6_120,
            videoResolution: "1080",
            rating: nil,
            ratings: [],
            contentRating: type == .episode ? "TV-Y" : "PG",
            studio: nil,
            tagline: type == .movie ? "Curiosity starts close to home." : nil,
            thumbPath: nil,
            artPath: nil,
            artworkCornerColors: nil,
            viewOffset: nil,
            viewCount: nil,
            childCount: nil,
            leafCount: nil,
            viewedLeafCount: nil,
            grandparentTitle: grandparentTitle,
            parentTitle: type == .episode ? "Season 1" : nil,
            parentIndex: type == .episode ? 1 : nil,
            index: index,
            grandparentThumbPath: nil,
            grandparentArtPath: nil,
            parentThumbPath: nil
        )
    }
}
#endif
