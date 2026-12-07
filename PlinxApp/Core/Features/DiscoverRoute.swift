import Foundation

/// A page the Discover tab's stack can push (`MainCoordinator.showDiscover(_:)`); the Search tab pushes Seerr title pages
/// too.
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
    /// Every Youtarr video the profile may see, in a paged grid: what New Videos and All Videos open.
    case youtarrVideos
    /// Every Youtarr channel the profile may see: what Browse Channels opens.
    case youtarrChannels
    /// The child's own requests ("My asks").
    case asks

    /// The route shows Seerr titles.
    var isSeerr: Bool {
        switch self {
        case .seerrTitle, .seerrRow:
            true
        case .youtarrChannel, .youtarrVideos, .youtarrChannels, .asks:
            false
        }
    }

    /// The Search tab's stack pushes only Seerr title pages, from its **Ask a grown-up** section; the other pages
    /// belong to Discover.
    var opensFromSearch: Bool {
        if case .seerrTitle = self {
            return true
        }
        return false
    }

    /// Seerr pages open only while Seerr's kid flow is on (`PlinxFeatureFlags.seerrKidRequests`, on in every build
    /// while `seerrKidRequestsInRelease` is true). Their destinations also need the profile's working Seerr link
    /// (`DiscoverSeerr`).
    static var allowsSeerr: Bool {
        PlinxFeatureFlags.seerrKidRequests
    }
}
