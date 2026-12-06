import PlinxCore
import PlinxUI
import SwiftUI

#if os(tvOS)
private enum PlinxPlaylistFocusTarget: Hashable {
    case back
    case play
    case entry(String)
}
#endif

/// Picks what Play and Shuffle start in a playlist: only playable titles the
/// gate allows now, so an entry the boundary let through under an older policy
/// can never start playback. `PlinxPlaybackLauncher` checks it again.
@MainActor
enum PlinxPlaylistPlaybackSelection {
    static func authorizedItems(
        from items: [MediaDisplayItem],
        gate: ContentSafetyGate
    ) -> [MediaItem] {
        items.compactMap(\.playableItem).filter { gate.isAllowed($0) }
    }

    static func item(
        from items: [MediaDisplayItem],
        gate: ContentSafetyGate,
        shuffled: Bool
    ) -> MediaItem? {
        let playable = authorizedItems(from: items, gate: gate)
        return shuffled ? playable.randomElement() : playable.first
    }
}

/// Plinx playlist page on the shared `PlaylistDetailViewModel`.
///
/// Entries come through `SafeMediaServices`, which drops blocked titles.
/// Renaming, reordering, removing and deleting stay hidden for kids:
/// `canEdit` is false unless a parent has the gate unlocked, and every edit
/// is refused by the boundary while it is locked.
struct PlinxPlaylistDetailView: View {
    @State private var viewModel: PlaylistDetailViewModel
    private let onSelectMedia: (MediaDisplayItem) -> Void
    private let onPlay: (MediaItem) -> Void
    private let onLongPressMedia: (MediaDisplayItem) -> Void
    private let onRequestShellNavigationFocus: () -> Void
    private let contentFocusRequest: Int

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    #if os(tvOS)
    @FocusState private var focusedTarget: PlinxPlaylistFocusTarget?
    @State private var contentFocusGeneration = 0
    /// The card focused last, so returning from a title's page lands on it again.
    @State private var lastFocusedEntryID: String?
    /// When the first entries, arriving while Back holds the focus, may move it to Play.
    @State private var firstFocus = PlinxTVPageFirstFocus()
    #endif

    init(
        viewModel: PlaylistDetailViewModel,
        onSelectMedia: @escaping (MediaDisplayItem) -> Void,
        onPlay: @escaping (MediaItem) -> Void,
        onLongPressMedia: @escaping (MediaDisplayItem) -> Void = { _ in },
        onRequestShellNavigationFocus: @escaping () -> Void = {},
        contentFocusRequest: Int = 0
    ) {
        _viewModel = State(initialValue: viewModel)
        self.onSelectMedia = onSelectMedia
        self.onPlay = onPlay
        self.onLongPressMedia = onLongPressMedia
        self.onRequestShellNavigationFocus = onRequestShellNavigationFocus
        self.contentFocusRequest = contentFocusRequest
    }

    /// Entries the current policy allows, re-checked here in case the policy
    /// changed after the list was loaded.
    private var items: [MediaDisplayItem] {
        let gate = ContentSafetyGate.shared
        _ = gate.revision
        return gate.filter(viewModel.entries.map(\.media))
    }

    var body: some View {
        VStack(spacing: 0) {
            #if os(tvOS)
            contextRow
            #endif

            Group {
                if viewModel.isLoading && viewModel.entries.isEmpty {
                    PlinxBrandedLoadingView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if viewModel.errorMessage != nil, viewModel.entries.isEmpty {
                    PlinxStateView(.error, onRetry: { Task { await viewModel.reload() } })
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if items.isEmpty {
                    // Never hints that the content controls hid entries.
                    PlinxStateView(.empty)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    playlistContent
                }
            }
        }
        .task {
            await viewModel.load()
        }
        .onChange(of: ContentSafetyGate.shared.revision) { _, _ in
            Task { await viewModel.reload() }
        }
        .onChange(of: scenePhase) { _, newValue in
            guard newValue == .active else { return }
            Task { await viewModel.refreshIfNeeded() }
        }
        #if os(tvOS)
        // When the system places the focus itself (as the page is pushed), it takes the page's target, not Back.
        .defaultFocus($focusedTarget, contentFocusTarget)
        .onAppear {
            // Play (or the card left last), or Back while the entries load.
            firstFocus.pageAppeared()
            restoreContentFocus()
            Task { await viewModel.refreshIfNeeded() }
        }
        .onChange(of: contentFocusRequest) { _, _ in
            restoreContentFocus()
        }
        .onChange(of: focusedTarget) { _, target in
            switch target {
            case let .entry(id):
                lastFocusedEntryID = id
                firstFocus.contentFocused()
            case .play:
                lastFocusedEntryID = nil
                firstFocus.contentFocused()
            case .back, nil:
                break
            }
        }
        .onChange(of: allowedEntries.isEmpty) { _, isEmpty in
            // The first entries arrived just after the page appeared, while Back held the focus it was given: Play
            // takes it. Later entries leave Back focused (`PlinxTVPageFirstFocus`).
            guard !isEmpty, firstFocus.allowsHandOff(isBackFocused: focusedTarget == .back) else { return }
            restoreContentFocus()
        }
        #endif
    }

    @ViewBuilder
    private var playlistContent: some View {
        #if os(tvOS)
        tvPlaylistContent
        #else
        PlaylistDetailView(
            viewModel: viewModel,
            onSelectMedia: onSelectMedia,
            onPlay: { _ in play(shuffled: false) },
            onShuffle: { _ in play(shuffled: true) },
            onPlayEntry: playEntry
        )
        #endif
    }

    private func play(shuffled: Bool) {
        guard let item = PlinxPlaylistPlaybackSelection.item(
            from: items,
            gate: .shared,
            shuffled: shuffled
        ) else { return }
        onPlay(item)
    }

    private func playEntry(_ entry: PlaylistEntry) {
        guard let item = entry.media.playableItem,
              ContentSafetyGate.shared.isAllowed(item)
        else { return }
        onPlay(item)
    }

    #if os(tvOS)
    /// Entries keep their own IDs, so a title listed twice gets two cards.
    private var allowedEntries: [PlaylistEntry] {
        let gate = ContentSafetyGate.shared
        _ = gate.revision
        return viewModel.entries.filter { gate.isAllowed($0.media) }
    }

    private var tvPlaylistContent: some View {
        PlinxTVPageScrollView {
            HStack(spacing: LayoutMetrics.chipSpacing) {
                Button {
                    play(shuffled: false)
                } label: {
                    Label(String(localized: "common.actions.play"), systemImage: "play.fill")
                }
                .buttonStyle(.plinx(.primary, width: .fit))
                .focused($focusedTarget, equals: .play)
                .accessibilityIdentifier("playlist.play")

                Button {
                    play(shuffled: true)
                } label: {
                    Label(String(localized: "common.actions.shuffle"), systemImage: "shuffle")
                }
                .buttonStyle(.plinx(.secondary, width: .fit))
                .accessibilityIdentifier("playlist.shuffle")
            }
            // Up from any card of the first row reaches Play or Shuffle, not only from the cards under them.
            .frame(maxWidth: .infinity, alignment: .leading)
            .focusSection()

            PlinxTVPageGrid(layout: .portrait) { cardWidth in
                ForEach(allowedEntries) { entry in
                    MediaItemCard(
                        media: entry.media,
                        shape: .poster,
                        width: cardWidth,
                        cardIdentifier: "playlist.item.\(entry.media.id)",
                        // The playlist page has no hero to point at the focused card.
                        reportsFocus: false,
                        onTap: { onSelectMedia(entry.media) },
                        onLongPress: { onLongPressMedia(entry.media) }
                    )
                    .focused($focusedTarget, equals: .entry(entry.id))
                }
            }
        }
    }

    private var contextRow: some View {
        PlinxTVPageContextRow(title: viewModel.playlist.title) {
            Button {
                dismiss()
            } label: {
                PlinxTVBackButtonLabel()
            }
            .buttonStyle(.plinx(.secondary, width: .fit))
            .focusEffectDisabled()
            .focused($focusedTarget, equals: .back)
            .accessibilityIdentifier("playlist.back")
            .onMoveCommand { direction in
                guard direction == .up else { return }
                contentFocusGeneration &+= 1
                onRequestShellNavigationFocus()
            }
        }
    }

    /// Focuses the card left last, else Play, else Back. It waits a turn so the target is in the view tree (on
    /// appearing, when the entries arrive, or on a Down from the shell).
    private func restoreContentFocus() {
        contentFocusGeneration &+= 1
        let generation = contentFocusGeneration
        Task { @MainActor in
            await Task.yield()
            guard generation == contentFocusGeneration else { return }
            focusedTarget = contentFocusTarget
        }
    }

    private var contentFocusTarget: PlinxPlaylistFocusTarget {
        let ids = allowedEntries.map(\.id)
        if let lastFocusedEntryID, ids.contains(lastFocusedEntryID) {
            return .entry(lastFocusedEntryID)
        }
        return ids.isEmpty ? .back : .play
    }
    #endif
}
