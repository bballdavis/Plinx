import Foundation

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
        self.server = server
        self.catalog = SafeSeerrCatalogService(
            base: catalog,
            gate: gate,
            store: certificationStore ?? .shared,
            server: server,
        )
        self.contentGate = gate
    }
}
