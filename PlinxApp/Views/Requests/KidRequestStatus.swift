import Foundation
import PlinxUI
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// KidRequestStatus — the one request status a child sees
// ─────────────────────────────────────────────────────────────────────────────
//
// Seerr and Youtarr share one status model and one UI
// (docs/product/seerr-discover.md, "Shared request status"):
//
//   Kid status             Seerr                                   Youtarr
//   Ready to watch         available, found in the filtered        completed
//                          library
//   On its way             approved, media processing, or          approved, processing
//                          completed while the media is pending
//                          or processing
//   Waiting for a grown-up pending, or unknown                     pending, unknown
//   Not this time          declined (or blacklisted in Seerr)      rejected
//   Something went wrong   failed                                  failed
//   (hidden)               available but not in this profile's     cancelled
//                          library; completed but the media
//                          deleted or unknown; a title now blocked
//
// A completed request whose media Seerr marks deleted or unknown is over: the
// title page offers Ask again (`SeerrKidTitleState`), so My asks hides it
// rather than saying On its way.
//
// A child never sees who else asked for something: Seerr's requester names
// never reach these values.
//
// ─────────────────────────────────────────────────────────────────────────────

enum KidRequestStatus: String, CaseIterable, Hashable, Sendable {
    case ready
    case onItsWay
    case waiting
    case notThisTime
    case somethingWentWrong

    /// My asks shows its groups in this order: what can be watched first.
    static let groupOrder: [KidRequestStatus] = allCases

    /// The group title in My asks.
    var titleKey: String {
        "requests.status.\(rawValue)"
    }

    var systemImage: String {
        switch self {
        case .ready: "play.circle.fill"
        case .onItsWay: "arrow.down.circle.fill"
        case .waiting: "clock.fill"
        case .notThisTime: "hand.raised.fill"
        case .somethingWentWrong: "exclamationmark.circle.fill"
        }
    }

    /// The state line of a card (`PlinxMediaCard`) in this status.
    var cardStatus: PlinxCardStatus {
        switch self {
        case .ready: .watch
        case .onItsWay: .onItsWay
        case .waiting, .somethingWentWrong: .asked
        case .notThisTime: .ask
        }
    }

    /// The shared visual of this status (`PlinxRequestStatusBadge`), for Seerr and Youtarr alike. Only Ready to
    /// watch uses the accent.
    var badge: PlinxRequestStatusBadge {
        PlinxRequestStatusBadge(
            LocalizedStringResource(String.LocalizationValue(titleKey), table: "Plinx"),
            systemImage: systemImage,
            isProminent: self == .ready
        )
    }

    /// Still moving: My asks keeps refreshing while it shows one of these.
    var isActive: Bool {
        self == .waiting || self == .onItsWay
    }

    /// A Seerr request of the child's own. `nil` hides it.
    ///
    /// - Parameter isInLibrary: The title was found in this profile's own filtered library. A title Seerr reports as
    ///   available that the profile can't find (a hidden library, a stricter library rating) is hidden, so it never
    ///   hints at a library the child doesn't see.
    static func seerr(
        request: SeerrMediaRequestStatus?,
        availability: SeerrMediaStatus?,
        isInLibrary: Bool,
    ) -> KidRequestStatus? {
        switch availability {
        case .available, .partiallyAvailable:
            return isInLibrary ? .ready : nil
        case .blacklisted:
            // A parent blocked the title in Seerr.
            return .notThisTime
        case .unknown, .pending, .processing, .deleted, nil:
            break
        }
        switch request {
        case .declined:
            return .notThisTime
        case .failed:
            return .somethingWentWrong
        case .approved:
            return .onItsWay
        case .completed:
            return availability == .pending || availability == .processing ? .onItsWay : nil
        case .pending, nil:
            return availability == .processing ? .onItsWay : .waiting
        }
    }

    /// A Youtarr request. `nil` hides it: a cancelled request is no longer the child's ask.
    static func youtarr(_ status: YoutarrRequestStatus) -> KidRequestStatus? {
        switch status {
        case .pending, .unknown: .waiting
        case .approved, .processing: .onItsWay
        case .completed: .ready
        case .rejected: .notThisTime
        case .failed: .somethingWentWrong
        case .cancelled: nil
        }
    }
}

// MARK: - Youtarr cards

extension YoutarrVideoActionState {
    /// The shared status Video Details shows for a requested video, as My asks groups it. `nil` when Youtarr did not
    /// say (a duplicate answer without its request) or the request no longer counts for the child: Details then says
    /// Asked, like the card, rather than guess Waiting for a grown-up.
    var requestedKidStatus: KidRequestStatus? {
        guard case let .requested(status) = self else { return nil }
        return status.flatMap(KidRequestStatus.youtarr)
    }

    /// The state line of a Youtarr video card: **Ask** while it can be asked for, the shared status once it was, and
    /// **Video** for a video already downloaded or one this key can't ask for.
    var cardStatus: PlinxCardStatus {
        switch self {
        case .eligible, .failed:
            .ask
        case .submitting:
            .asked
        case let .requested(status):
            status.flatMap(KidRequestStatus.youtarr)?.youtarrCardStatus ?? .asked
        case .downloaded, .unavailable:
            .video
        }
    }
}

private extension KidRequestStatus {
    /// A completed Youtarr request is a downloaded video: Youtarr cards don't open the library, so it reads **Video**.
    var youtarrCardStatus: PlinxCardStatus {
        self == .ready ? .video : cardStatus
    }
}
