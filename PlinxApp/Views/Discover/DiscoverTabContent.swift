import PlinxCore
import PlinxUI
import SwiftUI

/// The root of the Discover tab's stack, and where its pages are resolved (`DiscoverRoute`).
///
/// Today Discover shows the family's Youtarr videos; Seerr titles join them with the kid Discover page
/// (docs/product/seerr-discover.md, step 5). The page is mounted only while its tab is active: keeping an inactive
/// Explore page alive behind `opacity(0)` makes SwiftUI's task cancellation and the tab activation compete, so every
/// selection gets one deterministic load task, torn down when the child leaves (and `RootTabView` pops the tab's pages
/// then too).
struct DiscoverTabContent: View {
    let youtarrConfiguration: YoutarrConfiguration
    let safetyPolicy: SafetyPolicy
    let isActive: Bool
    var youtarrClient: YoutarrClient?
    var onRequestShellNavigationFocus: () -> Void = {}
    var contentFocusRequest: Int = 0

    var body: some View {
        Group {
            if isActive {
                YoutarrExploreView(
                    configuration: youtarrConfiguration,
                    safetyPolicy: safetyPolicy,
                    client: youtarrClient,
                    onRequestShellNavigationFocus: onRequestShellNavigationFocus,
                    contentFocusRequest: contentFocusRequest
                )
            } else {
                Color.clear
            }
        }
        .navigationDestination(for: DiscoverRoute.self) { route in
            DiscoverDestination(
                route: route,
                youtarrConfiguration: youtarrConfiguration,
                safetyPolicy: safetyPolicy
            )
        }
    }
}

/// The page a `DiscoverRoute` opens.
struct DiscoverDestination: View {
    let route: DiscoverRoute
    let youtarrConfiguration: YoutarrConfiguration
    let safetyPolicy: SafetyPolicy

    var body: some View {
        switch route {
        case let .youtarrChannel(channel, capabilities):
            YoutarrChannelView(
                channel: channel,
                configuration: youtarrConfiguration,
                capabilities: capabilities,
                safetyPolicy: safetyPolicy
            )
        case .asks:
            YoutarrRequestsView(configuration: youtarrConfiguration)
        case .seerrTitle, .seerrRow:
            // No Seerr page exists for children yet, and `MainCoordinator.showDiscover(_:)` refuses these routes
            // while Seerr's kid flow is off. Should one arrive anyway, it shows nothing from Seerr.
            PlinxStateView(.unavailable)
        }
    }
}
