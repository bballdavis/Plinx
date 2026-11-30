import SwiftUI
import PlinxUI

/// Play buttons and the row of secondary actions under the title.
struct DetailActionsRow: View {
    @Environment(DownloadManager.self) private var downloadManager
    @Environment(OfflineCoordinator.self) private var offlineCoordinator
    @EnvironmentObject private var coordinator: MainCoordinator
    @Environment(MediaServices.self) private var mediaServices
    /// Starting SharePlay reaches people outside the app: offered only where a parent-facing surface enables it.
    @Environment(\.sharePlayPresentationPolicy) private var sharePlayPresentationPolicy
    /// Scales with the text, so large Dynamic Type sizes wrap the actions into balanced rows.
    @ScaledMetric(relativeTo: .caption) private var minimumActionWidth: CGFloat = 60
    @Bindable var viewModel: MediaDetailViewModel
    let isStartingSharePlay: Bool
    let onPlay: (String, MediaKind) -> Void
    let onPlayFromStart: (String, MediaKind) -> Void
    let onShuffle: (String, MediaKind) -> Void
    let onShowDownloadOptions: () -> Void
    let onShowShowDownloadSheet: () -> Void
    let onShowFileInfo: () -> Void
    let onStartSharePlay: () -> Void
    @State private var mediaToAddToPlaylist: MediaItem?
    @State private var manageController = MediaManageController()

    var body: some View {
        playButton
        if isServerUnreachable, downloadedPlayback == nil {
            if viewModel.reachableCopyReplacingUnavailableServer != nil {
                ReachableCopyPlayButton(viewModel: viewModel, presenter: coordinator)
            } else {
                Label("offline.detail.notAvailable", systemImage: "wifi.slash")
                    .font(.facts)
                    .foregroundStyle(.textSecondary)
            }
        }
        if [.show, .season].contains(viewModel.media.type) {
            DownloadedEpisodesLabel(media: viewModel.media.mediaItem)
        }
        secondaryButtonsRow
            .addToPlaylistPresentation(media: $mediaToAddToPlaylist, services: mediaServices)
            .mediaManagePresentation(manageController, quickActions: viewModel.quickActions)
    }

    /// Equal-width rounded actions spanning the Play button's width: Restart (only with progress to restart from),
    /// Watched, Favorite (where the server offers it), Download (where downloads are on), File Info, and a More menu
    /// that only appears when it holds something: a grown-up's tools while the parental gate is open, SharePlay
    /// where a parent surface enables it, or a series' copies on other servers.
    private var secondaryButtonsRow: some View {
        PlinxActionRow(spacing: 10, minimumItemWidth: minimumActionWidth) {
            if canPlayFromStart {
                restartButton
            }

            watchToggleButton

            if viewModel.shouldShowFavoriteButton {
                favoriteButton
            }

            if mediaServices.capabilities.downloads {
                downloadButton
            }

            if viewModel.canShowFileInfo {
                fileInfoButton
            }

            if showsMoreMenu {
                moreButton
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var restartButton: some View {
        Button(action: handlePlayFromStart) {
            PlinxActionLabel(
                String(localized: "media.detail.action.restart", table: "Plinx"),
                systemImage: "arrow.counterclockwise"
            )
        }
        .buttonStyle(.plinx(.action(isActive: false)))
        .accessibilityHint(Text("media.detail.action.restart.hint", tableName: "Plinx"))
        .accessibilityIdentifier("media.detail.play-from-start")
    }

    private var fileInfoButton: some View {
        Button(action: onShowFileInfo) {
            PlinxActionLabel(
                String(localized: "media.detail.action.fileInfo", table: "Plinx"),
                systemImage: "doc.text.magnifyingglass"
            )
        }
        .buttonStyle(.plinx(.action(isActive: false)))
        // File details come from the server.
        .disabled(isServerUnreachable)
        .accessibilityLabel(Text("media.fileInfo.title"))
        .accessibilityIdentifier("media.detail.fileInfo")
    }

    /// Whether the More menu has anything to offer. Kids normally never see it: everything left in it is a grown-up's
    /// (Watchlist, Shuffle, Add to Playlist, Manage), SharePlay where a parent surface enables it, or a series' copies
    /// on other servers.
    private var showsMoreMenu: Bool {
        if !viewModel.listsCopiesWithVersions, !viewModel.copiesByServer.isEmpty {
            return true
        }
        guard !isServerUnreachable else { return false }
        if sharePlayPresentationPolicy == .enabled, viewModel.primaryActionRatingKey != nil {
            return true
        }
        return ContentSafetyGate.shared.isParentUnlocked || viewModel.canManageMedia
    }

    private var moreButton: some View {
        Menu {
            if !isServerUnreachable {
                // Watchlist and Shuffle are parent-only in Plinx: kids get the title's own play actions.
                if ContentSafetyGate.shared.isParentUnlocked, viewModel.shouldShowWatchlistButton {
                    Button {
                        Task { await viewModel.toggleWatchlistStatus() }
                    } label: {
                        Label(viewModel.watchlistActionTitle, systemImage: viewModel.watchlistActionIcon)
                    }
                    .disabled(
                        viewModel.isLoading
                            || viewModel.isLoadingWatchlistStatus
                            || viewModel.isUpdatingWatchlistStatus,
                    )
                    .accessibilityIdentifier("media.detail.watchlist")
                }

                if ContentSafetyGate.shared.isParentUnlocked {
                    Button(action: handleShuffle) {
                        Label("common.actions.shuffle", systemImage: "shuffle")
                    }
                    .accessibilityIdentifier("media.detail.shuffle")
                }

                if sharePlayPresentationPolicy == .enabled, viewModel.primaryActionRatingKey != nil {
                    Button(action: onStartSharePlay) {
                        Label("sharePlay.action", systemImage: "shareplay")
                    }
                    .disabled(isStartingSharePlay)
                    .accessibilityIdentifier("media.detail.shareplay")
                }

                // Playlist edits are parent-only.
                if ContentSafetyGate.shared.isParentUnlocked, AddToPlaylistViewModel.canAdd(viewModel.media.mediaItem) {
                    Button {
                        mediaToAddToPlaylist = viewModel.media.mediaItem
                    } label: {
                        Label("playlist.add.menuTitle", systemImage: "text.badge.plus")
                    }
                }

                if viewModel.canManageMedia {
                    Divider()
                    MediaManageMenu(
                        item: viewModel.media.mediaItem,
                        quickActions: viewModel.quickActions,
                        controller: manageController,
                    )
                }
            }

            if !viewModel.listsCopiesWithVersions {
                MediaCopiesMenuItems(viewModel: viewModel)
            }
        } label: {
            PlinxActionLabel(String(localized: "common.actions.more"), systemImage: "ellipsis")
        }
        .buttonStyle(.plinx(.action(isActive: false)))
        .accessibilityLabel(Text("common.actions.more"))
        .accessibilityIdentifier("media.detail.more")
    }

    private var canPlayFromStart: Bool {
        viewModel.shouldShowPlayFromStartButton && (!isServerUnreachable || downloadedPlayback != nil)
    }

    private var isPlayDisabled: Bool {
        viewModel.primaryActionRatingKey == nil || (isServerUnreachable && downloadedPlayback == nil)
    }

    private var isServerUnreachable: Bool {
        offlineCoordinator.isUnreachable(mediaServices.identity)
    }

    /// The downloaded copy the play actions use: only the active profile's own download that `DownloadAccessPolicy`
    /// allows (stored and pinned metadata both pass the gate), as in the downloads grid.
    private var downloadedPlayback: LocalPlaybackRequest? {
        guard let request = downloadManager.localPlaybackRequest(forDetail: viewModel),
              let download = downloadManager.ownedItems.first(where: {
                  $0.status == .completed && $0.identity == request.media.identity
              }),
              DownloadAccessPolicy(downloadManager: downloadManager).decision(for: download) == .allowed
        else { return nil }
        return request
    }

    /// Plays the downloaded copy through `PlaybackLauncher`, which checks ownership and both metadata sets again
    /// right before the player opens.
    private func playDownloaded(_ request: LocalPlaybackRequest, resumes: Bool) {
        PlaybackLauncher(services: mediaServices, coordinator: coordinator).playDownloaded(
            ratingKey: request.media.id,
            type: request.media.kind,
            shouldResumeFromOffset: resumes,
        )
    }

    private var playButton: some View {
        Button(action: handlePlay) {
            HStack(spacing: 10) {
                PlayProgressIcon(progress: viewModel.primaryActionProgress)
                Text(viewModel.primaryActionCompactTitle)
                    .lineLimit(1)
                    .layoutPriority(1)
                if let remainingTime = viewModel.primaryActionRemainingTime {
                    Text(verbatim: "· \(remainingTime)")
                        .foregroundStyle(Color.textSupporting)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plinx(.primary))
        .disabled(isPlayDisabled)
        .accessibilityIdentifier("media.detail.play")
    }

    private var watchToggleButton: some View {
        Button {
            Task {
                if viewModel.shouldShowBothWatchActions {
                    await viewModel.markWatched()
                } else {
                    await viewModel.toggleWatchStatus()
                }
            }
        } label: {
            PlinxActionLabel(
                String(
                    localized: isWatched ? "media.detail.action.watched" : "media.detail.action.markWatched",
                    table: "Plinx"
                ),
                systemImage: isWatched ? "checkmark.circle.fill" : "checkmark.circle",
                isActive: isWatched,
                isLoading: viewModel.isUpdatingWatchStatus
            )
        }
        .buttonStyle(.plinx(.action(isActive: isWatched)))
        .disabled(viewModel.isLoading || viewModel.isUpdatingWatchStatus || isServerUnreachable)
        .accessibilityHint(Text(
            viewModel.shouldShowBothWatchActions
                ? String(localized: "media.detail.watchAction.markWatched")
                : viewModel.watchActionTitle,
        ))
        .accessibilityIdentifier("media.detail.watch")
    }

    private var isWatched: Bool {
        viewModel.isWatched(viewModel.media.mediaItem)
    }

    private var favoriteButton: some View {
        Button {
            Task { await viewModel.toggleFavoriteStatus() }
        } label: {
            PlinxActionLabel(
                String(localized: "media.detail.action.favorite"),
                systemImage: viewModel.isFavorite ? "star.fill" : "star",
                isActive: viewModel.isFavorite,
                isLoading: viewModel.isLoadingFavoriteStatus || viewModel.isUpdatingFavoriteStatus
            )
        }
        .buttonStyle(.plinx(.action(isActive: viewModel.isFavorite)))
        .disabled(
            viewModel.isLoading
                || viewModel.isLoadingFavoriteStatus
                || viewModel.isUpdatingFavoriteStatus
                || isServerUnreachable,
        )
        .accessibilityHint(Text(viewModel.favoriteActionTitle))
        .accessibilityIdentifier("media.detail.favorite")
    }

    private var downloadButton: some View {
        Button {
            handleDownloadTap()
        } label: {
            PlinxActionLabel(
                downloadTitle,
                systemImage: downloadIconName,
                isActive: downloadStatus == .completed,
                isLoading: downloadStatus == .queued
            )
        }
        .buttonStyle(.plinx(.action(isActive: downloadStatus == .completed)))
        .disabled(viewModel.isLoading || isServerUnreachable)
        .accessibilityIdentifier("media.detail.download")
    }

    private func handlePlay() {
        if isServerUnreachable {
            if let request = downloadedPlayback {
                playDownloaded(request, resumes: !viewModel.shouldPlayPrimaryActionFromStart)
            }
            return
        }
        Task {
            guard
                let ratingKey = await viewModel.playbackRatingKey(),
                let playbackType = viewModel.primaryActionType
            else { return }

            if viewModel.shouldPlayPrimaryActionFromStart {
                onPlayFromStart(ratingKey, playbackType)
            } else {
                onPlay(ratingKey, playbackType)
            }
        }
    }

    private func handlePlayFromStart() {
        if isServerUnreachable {
            if let request = downloadedPlayback {
                playDownloaded(request, resumes: false)
            }
            return
        }
        Task {
            guard
                let ratingKey = await viewModel.playbackRatingKey(),
                let playbackType = viewModel.primaryActionType
            else { return }
            onPlayFromStart(ratingKey, playbackType)
        }
    }

    private func handleShuffle() {
        guard ContentSafetyGate.shared.isParentUnlocked else { return }
        onShuffle(viewModel.media.id, viewModel.media.mediaKind)
    }

    private func handleDownloadTap() {
        switch viewModel.media.mediaKind {
        case .series, .season:
            // A season picks its episodes like a series, limited to that season.
            onShowShowDownloadSheet()
        case .movie, .episode:
            onShowDownloadOptions()
        case .clip:
            break
        case .collection, .playlist, .folder, .unknown:
            break
        }
    }

    private var downloadStatus: DownloadStatus? {
        downloadManager.status(for: viewModel.media.identity)
    }

    /// The download's state, said inside the button: "Download", "Queued", "Preparing 40%", "Downloading 40%",
    /// "Downloaded" or "Download failed".
    private var downloadTitle: String {
        let percent = min(100, max(0, Int(((downloadManager.progress(for: viewModel.media.identity) ?? 0) * 100).rounded())))
        switch downloadStatus {
        case nil:
            return String(localized: "downloads.action")
        case .queued:
            return String(localized: "downloads.status.queued", table: "Plinx")
        case .preparing:
            return String.localizedStringWithFormat(
                NSLocalizedString("downloads.status.preparing %lld", tableName: "Plinx", comment: ""),
                percent
            )
        case .downloading:
            return String.localizedStringWithFormat(
                NSLocalizedString("downloads.status.downloading %lld", tableName: "Plinx", comment: ""),
                percent
            )
        case .completed:
            return String(localized: "media.detail.action.downloaded", table: "Plinx")
        case .failed:
            return String(localized: "downloads.status.failed", table: "Plinx")
        }
    }

    private var downloadIconName: String {
        switch downloadStatus {
        case .completed:
            "checkmark.circle.fill"
        case .failed:
            "exclamationmark.circle"
        case .queued, .preparing, .downloading:
            "arrow.down.circle.fill"
        case nil:
            "arrow.down.circle"
        }
    }
}
