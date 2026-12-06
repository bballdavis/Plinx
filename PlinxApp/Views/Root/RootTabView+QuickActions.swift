import PlinxCore
import PlinxUI
import SwiftUI
import UIKit

extension RootTabView {
    func quickActionSheet(for item: MediaDisplayItem) -> some View {
        PlinxQuickActionMenu(
            title: item.title,
            options: presentedQuickActionOptions(for: item),
            onDismiss: { selectedQuickActionMedia = nil }
        )
    }

    /// The menu's options. On Apple TV an option only records its action, which `runChosenQuickAction` runs once the
    /// menu has closed and tvOS has given the focus back to the card the menu came from.
    private func presentedQuickActionOptions(for item: MediaDisplayItem) -> [PlinxQuickActionOption] {
        #if os(tvOS)
        quickActionOptions(for: item).map { option in
            PlinxQuickActionOption(
                id: option.id,
                title: option.title,
                systemImage: option.systemImage,
                role: option.role,
                action: { chosenQuickAction = option.action }
            )
        }
        #else
        quickActionOptions(for: item)
        #endif
    }

    #if os(tvOS)
    /// Runs the option chosen in the menu (the presentation's `onDismiss`). tvOS puts the focus back on the card a
    /// frame after the menu has gone; a page pushed or a player presented before then would not remember the card,
    /// and Back or closing the player would land on the first card of the page instead.
    func runChosenQuickAction() {
        guard let action = chosenQuickAction else { return }
        chosenQuickAction = nil
        Task { @MainActor in
            await Self.waitForRestoredFocus()
            action()
        }
    }

    /// Waits, for at most `timeout`, until the key window has a focused item again.
    @MainActor
    private static func waitForRestoredFocus(timeout: Duration = .milliseconds(500)) async {
        let deadline = ContinuousClock.now + timeout
        while keyWindowFocusedItem == nil, ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(16))
        }
    }

    /// `UIScreen.focusedItem` is unavailable to apps with scenes; the window's focus system answers instead.
    @MainActor
    private static var keyWindowFocusedItem: UIFocusItem? {
        let window = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)
        return window.flatMap { UIFocusSystem.focusSystem(for: $0) }?.focusedItem
    }
    #endif

    func presentQuickActions(for item: MediaDisplayItem, showsPrimary: Bool = true) {
        guard ContentSafetyGate.shared.isAllowed(item) else {
            quickActionErrorMessage = String(localized: "media.unavailable.title", table: "Plinx")
            return
        }
        quickActionShowsPrimary = showsPrimary
        selectedQuickActionMedia = item
    }

    func quickActionOptions(for item: MediaDisplayItem) -> [PlinxQuickActionOption] {
        switch item {
        case let .playable(media):
            var actions: [PlinxQuickActionOption] = []
            if quickActionShowsPrimary {
                actions.append(PlinxQuickActionOption(
                    id: "play",
                    title: String(localized: "common.actions.play"),
                    systemImage: "play.fill",
                    role: nil,
                    action: {
                        handlePrimarySelection(item)
                    }
                ))
            }
            actions.append(
                PlinxQuickActionOption(
                    id: "toggle-watched",
                    title: isWatched(media)
                        ? String(localized: "quickActions.markUnwatched", table: "Plinx")
                        : String(localized: "quickActions.markWatched", table: "Plinx"),
                    systemImage: isWatched(media) ? "checkmark.circle.fill" : "checkmark.circle",
                    role: nil,
                    action: {
                        Task { await toggleWatched(media) }
                    }
                )
            )

            #if !os(tvOS)
            // Only this profile's downloads count: another profile's copy of
            // the same title never turns Download into "Go to downloads".
            switch QuickActionDownloadActionPolicy.action(for: media, downloadItems: downloadManager.ownedItems) {
            case .download:
                let downloadTitle = switch media.type {
                case .series:
                    "Download All Episodes"
                case .season:
                    "Download Season"
                default:
                    "Download Video"
                }

                actions.append(
                    PlinxQuickActionOption(
                        id: "download-\(media.id)",
                        title: downloadTitle,
                        systemImage: "arrow.down.circle",
                        role: nil,
                        action: {
                            enqueueDownload(of: media)
                        }
                    )
                )
            case .goToDownloads:
                actions.append(
                    PlinxQuickActionOption(
                        id: "go-downloads-\(media.id)",
                        title: "Go to downloads",
                        systemImage: "arrow.down.circle.fill",
                        role: nil,
                        action: {
                            mainCoordinator.resetToRoot(for: .more)
                            mainCoordinator.tab = .more
                        }
                    )
                )
            }
            #endif

            if quickActionShowsPrimary {
                actions.append(PlinxQuickActionOption(
                    id: "go-details",
                    title: String(localized: "quickActions.moreInfo", table: "Plinx"),
                    systemImage: "info.circle",
                    role: nil,
                    action: {
                        mainCoordinator.showMediaDetail(media)
                    }
                ))
            }

            return actions

        case let .collection(collection):
            return [
                PlinxQuickActionOption(
                    id: "collection-details-\(collection.id)",
                    title: String(localized: "quickActions.moreInfo", table: "Plinx"),
                    systemImage: "info.circle",
                    role: nil,
                    action: {
                        mainCoordinator.showCollectionDetail(collection)
                    }
                ),
            ]

        case let .playlist(playlist):
            return [
                PlinxQuickActionOption(
                    id: "playlist-play-\(playlist.id)",
                    title: String(localized: "common.actions.play"),
                    systemImage: "play.fill",
                    role: nil,
                    action: {
                        handlePrimarySelection(item)
                    }
                ),
                PlinxQuickActionOption(
                    id: "playlist-details-\(playlist.id)",
                    title: String(localized: "quickActions.moreInfo", table: "Plinx"),
                    systemImage: "info.circle",
                    role: nil,
                    action: {
                        mainCoordinator.showPlaylistDetail(playlist)
                    }
                ),
            ]
        }
    }

    #if !os(tvOS)
    /// Downloads use the item's own server; the item is re-checked against
    /// the content policy here, and the download services of the safety
    /// boundary filter every episode of a series or season.
    func enqueueDownload(of media: MediaItem) {
        guard ContentSafetyGate.shared.isAllowed(media) else {
            quickActionErrorMessage = String(localized: "downloads.blockedByContentControls", table: "Plinx")
            return
        }
        guard let services = registry.services(for: media.identity.server) else {
            quickActionErrorMessage = String(localized: "downloads.ownerUnavailable", table: "Plinx")
            return
        }
        Task {
            switch media.type {
            case .series, .season:
                await downloadManager.enqueueItems(itemID: media.id, kind: media.type, services: services)
            default:
                await downloadManager.enqueueItem(itemID: media.id, services: services)
            }
        }
    }
    #endif

    func toggleWatched(_ item: MediaItem) async {
        guard !ReleaseScreenshotCaptureMode.isActive() else {
            selectedQuickActionMedia = nil
            return
        }
        guard let services = registry.services(for: item.identity.server) else {
            quickActionErrorMessage = String(localized: "server.unavailable.title")
            return
        }

        do {
            let didMutate = try await watchStatusStore.toggle(
                item,
                services: services,
                isAllowed: ContentSafetyGate.shared.isAllowed(item)
            )
            if didMutate {
                // Preserve the successful shared override while the home
                // reloads this server from the server's own state.
                await homeViewModel.refresh(server: services.identity)
            }
        } catch {
            quickActionErrorMessage = error.localizedDescription
        }
    }

    func isWatched(_ item: MediaItem) -> Bool {
        watchStatusStore.isWatched(item)
    }

    func isWatchedDisplay(_ item: MediaDisplayItem) -> Bool {
        watchStatusStore.isWatched(item)
    }
}
