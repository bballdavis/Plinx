import CoreGraphics
import Foundation

/// The family's Seerr server, as the active profile's Seerr user sees it.
///
/// Only `SeerrServices` hands one out, wrapped in `SafeSeerrCatalogService`; every requirement is classified in
/// `SafeMediaServices.reviewedRequirements` and covered by `SafeMediaServicesTests`.
@MainActor
protocol SeerrCatalogService: AnyObject {
    /// Version, media server type, image caching and request options. No titles.
    func instance() async throws -> SeerrInstance
    /// The signed-in Seerr user and its permissions.
    func currentUser() async throws -> SeerrUser
    func quota() async throws -> SeerrUserQuota
    func discover(_ row: SeerrDiscoverRow, page: Int) async throws -> SeerrTitlePage
    func search(query: String, page: Int) async throws -> SeerrTitlePage
    /// Throws `ContentSafetyError.blocked` through the safe wrapper for a blocked title.
    func title(_ ref: SeerrTitleRef) async throws -> SeerrTitleDetail
    func related(to ref: SeerrTitleRef, kind: SeerrRelatedKind, page: Int) async throws -> SeerrTitlePage
    /// The US certifications and adult flag of a title. Rating text only.
    func certification(of ref: SeerrTitleRef) async throws -> SeerrCertification
    /// Only the signed-in user's own requests.
    func myRequests(page: Int) async throws -> SeerrRequestPage
    func ask(_ request: SeerrKidRequest) async throws -> SeerrRequestReceipt
    /// The user's own pending request.
    func cancel(requestID: Int) async throws
    /// Same-origin image proxy URL; `nil` when Seerr's image caching is off.
    func artworkURL(path: String, width: CGFloat?) -> URL?
}
