import Foundation
import PlinxCore

/// The family's Seerr server as one profile's Seerr user sees it. Its catalog is the `SafeSeerrCatalogService` wrapper
/// of the raw one: built here, so no unfiltered Seerr catalog can exist.
///
/// `SafeMediaServices` is per media server; Seerr is one server per family with one Seerr user per profile, so it gets
/// this sibling instead of a field on `MediaServices`. `SeerrProfileSession` builds it once the profile's own Seerr user
/// is signed in, and the session ending makes it unusable.
@MainActor
final class SeerrServices {
    /// The Seerr server, as `SeerrCertificationStore.serverKey(for:)` names it.
    let server: String
    let catalog: any SeerrCatalogService
    let contentGate: ContentSafetyGate
    /// The certifications the safe catalog judged titles on.
    let certificationStore: SeerrCertificationStore

    /// - Parameters:
    ///   - contentGate: The app's shared gate unless a test gives its own.
    ///   - certificationStore: The app's shared store unless a test gives its own.
    init(
        catalog: any SeerrCatalogService,
        baseURL: URL,
        contentGate: ContentSafetyGate? = nil,
        certificationStore: SeerrCertificationStore? = nil,
    ) {
        let server = SeerrCertificationStore.serverKey(for: baseURL)
        let gate = contentGate ?? .shared
        let store = certificationStore ?? .shared
        self.server = server
        self.catalog = SafeSeerrCatalogService(base: catalog, gate: gate, store: store, server: server)
        self.contentGate = gate
        self.certificationStore = store
    }

    /// The US rating a card shows for a title the catalog handed out: its strictest recognized certification
    /// (`ContentSafetyGate.shownRating(of:)`), so a kid always sees the rating that let it through. `nil` when the
    /// certification is no longer cached or no longer passes the current policy.
    func rating(of ref: SeerrTitleRef) -> String? {
        guard let certification = certificationStore.certification(of: ref, server: server),
              contentGate.isAllowed(certification)
        else { return nil }
        return ContentSafetyGate.shownRating(of: certification)?.rawValue
    }
}
