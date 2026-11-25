import Foundation

/// A page the Discover tab's stack can push (`MainCoordinator.showDiscover(_:)`).
///
/// Each source has its own typed routes, so a Seerr value and a Youtarr value never share a pushed type and every
/// destination knows which source it shows. A library title reached from Discover (Watch) pushes the existing
/// `MainCoordinator.Route.mediaDetail` instead, and is shown with its own server's services.
enum DiscoverRoute: Hashable {
    /// A Seerr title page.
    case seerrTitle(SeerrTitleRef)
    /// "See all" for a Seerr row.
    case seerrRow(SeerrDiscoverRow)
    /// A Youtarr channel's videos, with the Youtarr permissions Discover read when it loaded.
    case youtarrChannel(YoutarrChannel, YoutarrCapabilities)
    /// The child's own requests ("My asks").
    case asks

    /// The route shows Seerr titles.
    var isSeerr: Bool {
        switch self {
        case .seerrTitle, .seerrRow:
            true
        case .youtarrChannel, .asks:
            false
        }
    }

    /// Seerr pages open only while Seerr's kid flow is on (`PlinxFeatureFlags.seerrKidRequests`, always off in
    /// Release until it ships). Nothing pushes them before the kid Discover screens exist
    /// (docs/product/seerr-discover.md, step 5).
    static var allowsSeerr: Bool {
        PlinxFeatureFlags.seerrKidRequests
    }
}
