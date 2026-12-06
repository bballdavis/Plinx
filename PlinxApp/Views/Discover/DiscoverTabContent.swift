import PlinxCore
import PlinxUI
import SwiftUI

/// The root of the Discover tab's stack, and where its pages are resolved (`DiscoverRoute`).
///
/// Discover shows the family's Youtarr videos and, while the profile may see Seerr (`DiscoverSeerr`, behind
/// `PlinxFeatureFlags.seerrKidRequests` and a working Seerr link), Seerr titles on one page with chips
/// (docs/product/seerr-discover.md, layout (b)). Without Seerr nothing from Seerr shows, and Seerr routes resolve to
/// nothing. The page is mounted only while its tab is active: keeping an inactive page alive behind `opacity(0)` makes
/// SwiftUI's task cancellation and the tab activation compete, so every selection gets one deterministic load task,
/// torn down when the child leaves (and `RootTabView` pops the tab's pages then too).
struct DiscoverTabContent: View {
    let youtarrConfiguration: YoutarrConfiguration?
    let safetyPolicy: SafetyPolicy
    let isActive: Bool
    var seerr: DiscoverSeerr?
    var youtarrClient: YoutarrClient?
    var onSearch: () -> Void = {}
    var onRequestShellNavigationFocus: () -> Void = {}
    var contentFocusRequest: Int = 0

    /// Seerr only while the kid flow is on and the profile is signed in to Seerr.
    private var availableSeerr: DiscoverSeerr? {
        guard DiscoverRoute.allowsSeerr, let seerr, seerr.isAvailable else { return nil }
        return seerr
    }

    var body: some View {
        Group {
            if isActive {
                if let youtarrConfiguration {
                    YoutarrExploreView(
                        configuration: youtarrConfiguration,
                        safetyPolicy: safetyPolicy,
                        client: youtarrClient,
                        seerr: availableSeerr,
                        onSearch: onSearch,
                        onRequestShellNavigationFocus: onRequestShellNavigationFocus,
                        contentFocusRequest: contentFocusRequest
                    )
                    // A different set of sources is a different page.
                    .id(availableSeerr != nil)
                } else if let availableSeerr {
                    SeerrDiscoverPage(
                        seerr: availableSeerr,
                        onSearch: onSearch,
                        onRequestShellNavigationFocus: onRequestShellNavigationFocus,
                        contentFocusRequest: contentFocusRequest
                    )
                } else {
                    Color.clear
                }
            } else {
                Color.clear
            }
        }
        .navigationDestination(for: DiscoverRoute.self) { route in
            DiscoverDestination(
                route: route,
                youtarrConfiguration: youtarrConfiguration,
                safetyPolicy: safetyPolicy,
                seerr: availableSeerr,
                youtarrClient: youtarrClient,
                onRequestShellNavigationFocus: onRequestShellNavigationFocus,
                contentFocusRequest: contentFocusRequest
            )
        }
    }
}

/// The page a `DiscoverRoute` opens.
struct DiscoverDestination: View {
    let route: DiscoverRoute
    let youtarrConfiguration: YoutarrConfiguration?
    let safetyPolicy: SafetyPolicy
    let seerr: DiscoverSeerr?
    var youtarrClient: YoutarrClient?
    /// Apple TV: Up from a page's Back returns to the shell header's tab for the stack (Discover, or Search for a
    /// Seerr title opened there).
    var onRequestShellNavigationFocus: () -> Void = {}
    /// Apple TV: changes when a Down from the shell header asks the page for its focus (the Seerr title page).
    var contentFocusRequest = 0

    var body: some View {
        switch route {
        case let .youtarrChannel(channel, capabilities):
            if let youtarrConfiguration {
                YoutarrChannelView(
                    channel: channel,
                    configuration: youtarrConfiguration,
                    capabilities: capabilities,
                    safetyPolicy: safetyPolicy,
                    onRequestShellNavigationFocus: onRequestShellNavigationFocus
                )
            } else {
                PlinxStateView(.unavailable)
            }
        case .youtarrVideos:
            if let youtarrConfiguration {
                YoutarrVideosPage(
                    configuration: youtarrConfiguration,
                    safetyPolicy: safetyPolicy,
                    client: youtarrClient,
                    onRequestShellNavigationFocus: onRequestShellNavigationFocus
                )
            } else {
                PlinxStateView(.unavailable)
            }
        case .youtarrChannels:
            if let youtarrConfiguration {
                YoutarrChannelsPage(
                    configuration: youtarrConfiguration,
                    safetyPolicy: safetyPolicy,
                    client: youtarrClient,
                    onRequestShellNavigationFocus: onRequestShellNavigationFocus
                )
            } else {
                PlinxStateView(.unavailable)
            }
        case .asks:
            MyAsksView(
                youtarrConfiguration: youtarrConfiguration,
                seerr: seerr,
                onRequestShellNavigationFocus: onRequestShellNavigationFocus
            )
        case let .seerrTitle(ref):
            if let seerr {
                SeerrTitleView(
                    ref: ref,
                    seerr: seerr,
                    onRequestShellNavigationFocus: onRequestShellNavigationFocus,
                    contentFocusRequest: contentFocusRequest
                )
            } else {
                // `MainCoordinator.showDiscover(_:)` refuses Seerr routes while Seerr's kid flow is off. Should one
                // arrive anyway, it shows nothing from Seerr.
                PlinxStateView(.unavailable)
            }
        case let .seerrRow(row):
            if let seerr {
                SeerrRowPage(row: row, seerr: seerr, onRequestShellNavigationFocus: onRequestShellNavigationFocus)
            } else {
                PlinxStateView(.unavailable)
            }
        }
    }
}
