import Foundation
import PlinxUI

/// Whether a title Seerr reports as available is in this profile's own filtered library (`SeerrLibraryMatcher`).
enum SeerrLibraryPresence: Hashable {
    /// Not looked up yet. The title stays hidden until it is.
    case unknown
    case found(MediaItem)
    case notFound

    var item: MediaItem? {
        if case let .found(item) = self {
            return item
        }
        return nil
    }
}

/// What a child can do with a Seerr title that passed the safety boundary
/// (docs/product/seerr-discover.md, "Seerr title page"). It never says who else asked.
enum SeerrKidTitleState: Hashable {
    /// Available and found in this profile's own filtered library: **Watch** opens the library page.
    case watch
    /// Can be asked for, including after a grown-up said no.
    case ask
    /// This child asked; waiting for a grown-up. `requestID` is the child's own pending request (Never mind).
    case askedByMe(requestID: Int)
    /// Someone else in the family asked; waiting for a grown-up.
    case askedBySomeoneElse
    /// Approved, or being downloaded.
    case onItsWay
    /// The child's Seerr request limit is used up.
    case quotaReached
    /// The child's Seerr user has no request permission: the title shows without a way to ask.
    case viewOnly
    /// Not shown at all: available but not in this profile's library (or not looked up yet), or blocked in Seerr.
    case hidden

    /// - Parameters:
    ///   - library: Only read for an available title.
    ///   - localAsk: A request this child made since the listing was read, which the listing doesn't show yet.
    static func resolve(
        _ title: SeerrTitle,
        library: SeerrLibraryPresence,
        canRequest: Bool,
        quotaReached: Bool,
        localAsk: Int? = nil,
        cancelledLocally: Bool = false,
    ) -> SeerrKidTitleState {
        switch title.availability {
        case .available, .partiallyAvailable:
            return library.item == nil ? .hidden : .watch
        case .blacklisted:
            return .hidden
        case .unknown, .pending, .processing, .deleted, nil:
            break
        }
        if let localAsk {
            return .askedByMe(requestID: localAsk)
        }
        let requests = title.requests.filter { request in
            // A request the child cancelled here is gone even if the listing still shows it.
            !(cancelledLocally && request.isMine)
        }
        if let mine = requests.first(where: { $0.isMine && $0.status == .pending }) {
            return .askedByMe(requestID: mine.id)
        }
        if requests.contains(where: { $0.status == .approved }) || title.availability == .processing {
            return .onItsWay
        }
        if requests.contains(where: { $0.status == .pending })
            || (title.availability == .pending && !cancelledLocally)
        {
            return .askedBySomeoneElse
        }
        guard canRequest else { return .viewOnly }
        return quotaReached ? .quotaReached : .ask
    }

    var isShown: Bool {
        self != .hidden
    }

    /// The card's state line: Watch, Ask, Asked or On its way. None when the child can't ask.
    var cardStatus: PlinxCardStatus? {
        switch self {
        case .watch: .watch
        case .ask: .ask
        case .askedByMe, .askedBySomeoneElse: .asked
        case .onItsWay: .onItsWay
        case .quotaReached, .viewOnly, .hidden: nil
        }
    }
}
