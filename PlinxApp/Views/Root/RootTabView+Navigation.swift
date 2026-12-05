import PlinxCore
import PlinxUI
import SwiftUI

extension RootTabView {
    /// Every destination is shown with the services of its own server.
    func destination(for route: MainCoordinator.Route) -> some View {
        ServerScopedView(server: route.server) { services in
            routeContent(route, services: services)
        }
    }

    @ViewBuilder
    func routeContent(_ route: MainCoordinator.Route, services: MediaServices) -> some View {
        switch route {
        case let .mediaDetail(media):
            let view = PlinxMediaDetailView(
                viewModel: MediaDetailViewModel(
                    media: media,
                    services: services,
                    resolutionMode: .selectedMedia,
                    copyFinder: MediaCopyFinder(sessionManager: sessionManager),
                    onSelectCopy: mainCoordinator.showMediaDetail
                ),
                onPlay: { ratingKey, type in
                    startPlayback(ratingKey: ratingKey, type: type, services: services)
                },
                onPlayFromStart: { ratingKey, type in
                    startPlayback(
                        ratingKey: ratingKey,
                        type: type,
                        services: services,
                        shouldResumeFromOffset: false
                    )
                },
                onShuffle: { ratingKey, type in
                    startPlayback(ratingKey: ratingKey, type: type, services: services, shuffle: true)
                },
                onSelectRelated: { displayItem in
                    mainCoordinator.showMediaDetail(displayItem)
                },
                onSelectParentSeries: { series in
                    mainCoordinator.returnToSeries(series)
                },
                onRequestShellNavigationFocus: {
                    requestHeaderFocus()
                },
                contentFocusRequest: detailContentFocusRequest
            )
            tvDetailFocusRegion(view)
        case let .collectionDetail(collection):
            let view = PlinxCollectionDetailView(
                viewModel: CollectionDetailViewModel(
                    collection: collection,
                    services: services
                ),
                onSelectMedia: { displayItem in
                    mainCoordinator.showMediaDetail(displayItem)
                },
                onLongPressMedia: { displayItem in
                    presentQuickActions(for: displayItem)
                },
                onRequestShellNavigationFocus: {
                    requestHeaderFocus()
                },
                contentFocusRequest: detailContentFocusRequest
            )
            tvDetailFocusRegion(view)
        case let .playlistDetail(playlist):
            let view = PlinxPlaylistDetailView(
                viewModel: PlaylistDetailViewModel(
                    playlist: playlist,
                    services: services
                ),
                onSelectMedia: { displayItem in
                    mainCoordinator.showMediaDetail(displayItem)
                },
                onPlay: { media in
                    startPlayback(ratingKey: media.id, type: media.type, services: services)
                },
                onLongPressMedia: { displayItem in
                    presentQuickActions(for: displayItem)
                },
                onRequestShellNavigationFocus: {
                    requestHeaderFocus()
                },
                contentFocusRequest: detailContentFocusRequest
            )
            tvDetailFocusRegion(view)
        case let .hubDetail(hub):
            // A related row's "see all" (Apple TV opens it through this route; iPhone and iPad open the same page in
            // a sheet from the row). A tap opens the title's details, as in the row.
            let view = PlinxHubDetailView(
                hub: hub,
                usesLandscapeCards: false,
                viewModel: HubDetailViewModel(hub: hub, services: services),
                onSelectMedia: { displayItem in
                    mainCoordinator.showMediaDetail(displayItem)
                },
                onLongPressMedia: { displayItem in
                    presentQuickActions(for: displayItem)
                },
                onRequestShellNavigationFocus: {
                    requestHeaderFocus()
                },
                contentFocusRequest: detailContentFocusRequest
            )
            tvDetailFocusRegion(view)
        case let .personDetail(person, _):
            let view = PersonDetailView(
                viewModel: PersonDetailViewModel(person: person, services: services),
                onSelectMedia: { displayItem in
                    mainCoordinator.showMediaDetail(displayItem)
                },
                onRequestShellNavigationFocus: {
                    requestHeaderFocus()
                },
                contentFocusRequest: detailContentFocusRequest
            )
            tvDetailFocusRegion(view)
        }
    }

    /// "See all" page for a library recommendation row, with the services of
    /// the library's server. A tap does what it does on the library's own
    /// rows (`handlePrimarySelection`), so a video plays at once.
    func hubDetailDestination(for route: PlinxHubDetailRoute) -> some View {
        ServerScopedView(server: route.library.server) { services in
            let view = PlinxHubDetailView(
                hub: route.hub,
                usesLandscapeCards: LibraryCardLayoutPolicy.prefersLandscape(for: route.library),
                viewModel: HubDetailViewModel(hub: route.hub, services: services),
                onSelectMedia: { displayItem in
                    handlePrimarySelection(displayItem)
                },
                onLongPressMedia: { displayItem in
                    presentQuickActions(for: displayItem)
                },
                onRequestShellNavigationFocus: {
                    requestHeaderFocus()
                },
                contentFocusRequest: detailContentFocusRequest
            )
            .environment(
                \.preferredLandscapeArtworkKind,
                ArtworkSelectionPolicy.preferredLandscapeArtworkKind(for: route.library)
            )
            tvDetailFocusRegion(view)
        }
    }

    @ViewBuilder
    func tvDetailFocusRegion<Content: View>(_ content: Content) -> some View {
        #if os(tvOS)
        content
            .onAppear {
                tvFocusCoordinator.activate(.detail)
            }
            .onDisappear {
                tvFocusCoordinator.activate(visibleContentRegion)
            }
        #else
        content
        #endif
    }

    func handlePrimarySelection(_ displayItem: MediaDisplayItem) {
        switch displayItem {
        case let .playable(media):
            guard let services = registry.services(for: media.identity.server) else {
                quickActionErrorMessage = String(localized: "playback.unavailable", table: "Plinx")
                return
            }
            startPlayback(ratingKey: media.id, type: media.type, services: services)
        case let .collection(collection):
            mainCoordinator.showCollectionDetail(collection)
        case let .playlist(playlist):
            mainCoordinator.showPlaylistDetail(playlist)
        }
    }

    /// Serialised through `PlaybackLaunchCoordinator`, so repeated taps never
    /// build several queues; `PlaybackLauncher` re-fetches and re-checks every
    /// queue member before the player is presented.
    func startPlayback(
        ratingKey: String,
        type: MediaKind,
        services: MediaServices,
        shuffle: Bool = false,
        shouldResumeFromOffset: Bool = true
    ) {
        guard ReleaseScreenshotCaptureMode.allowsPlayback(ratingKey: ratingKey) else {
            quickActionErrorMessage = String(localized: "playback.blockedByContentControls", table: "Plinx")
            return
        }
        let launcher = launcher(for: services)
        playbackLaunchCoordinator.launch { [playbackLaunchCoordinator] in
            await launcher.play(
                ratingKey: ratingKey,
                type: type,
                shuffle: shuffle,
                shouldResumeFromOffset: shouldResumeFromOffset,
                shouldContinue: { playbackLaunchCoordinator.isLaunching }
            )
        }
    }

    func handlePlaybackResult(_ result: PlaybackLauncher.Result) {
        switch result {
        case .started:
            break
        case .blocked:
            quickActionErrorMessage = String(localized: "playback.blockedByContentControls", table: "Plinx")
        case .failed:
            quickActionErrorMessage = String(localized: "playback.unavailable", table: "Plinx")
        }
    }
}
