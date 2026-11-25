import CoreGraphics
import Foundation

// ─────────────────────────────────────────────────────────────────────────────
// SafeSeerrCatalogService — the content-safety boundary for Seerr
// ─────────────────────────────────────────────────────────────────────────────
//
// `SeerrServices.init` wraps every Seerr catalog in this type, the way
// `MediaServices.init` applies `SafeMediaServices`, so no unfiltered Seerr
// catalog exists. It judges titles with the same `ContentSafetyGate` (the
// shared one in the app), so it follows the same policy, revision and parent
// unlock as every library source. `ContentSafetyGate+Seerr.swift` has the
// rules.
//
//   • Listings (discover, search, related): movies the listing flags adult
//     are dropped before any lookup; every other title is judged on its
//     certification, from `SeerrCertificationStore` when fresh, otherwise
//     looked up four at a time. A title whose lookup fails is dropped. Pages
//     keep Seerr's page numbers and lose its unfiltered count.
//   • A title page is judged on the certification its own detail carries, and
//     throws `ContentSafetyError.blocked` when it fails.
//   • The user's requests: only the user's own, each judged like a listing
//     title, so a tighter policy hides old asks.
//   • A request is refused with `.blocked` before it reaches Seerr unless the
//     title passes on a certification no older than a day. Seerr checks no
//     rating on a request, so this is the only rating check before a parent
//     sees it.
//   • The server, the user, the quota, cancelling the user's own request and
//     artwork URLs carry no titles and pass through. Artwork only draws paths
//     the caller already has, and only titles that passed hand out a path.
//
// ─────────────────────────────────────────────────────────────────────────────

@MainActor
final class SafeSeerrCatalogService: SeerrCatalogService {
    /// Certifications are looked up this many at a time.
    static let lookupConcurrency = 4

    private let base: any SeerrCatalogService
    private let gate: ContentSafetyGate
    private let store: SeerrCertificationStore
    private let server: String
    private var lookups: [SeerrTitleRef: Task<SeerrCertification?, Never>] = [:]

    init(base: any SeerrCatalogService, gate: ContentSafetyGate, store: SeerrCertificationStore, server: String) {
        self.base = base
        self.gate = gate
        self.store = store
        self.server = server
    }

    // MARK: Passthrough

    func instance() async throws -> SeerrInstance {
        try await base.instance()
    }

    func currentUser() async throws -> SeerrUser {
        try await base.currentUser()
    }

    func quota() async throws -> SeerrUserQuota {
        try await base.quota()
    }

    func certification(of ref: SeerrTitleRef) async throws -> SeerrCertification {
        let certification = try await base.certification(of: ref)
        guard certification.ref == ref else { throw ContentSafetyError.blocked }
        store.record(certification, server: server)
        return certification
    }

    func cancel(requestID: Int) async throws {
        try await base.cancel(requestID: requestID)
    }

    func artworkURL(path: String, width: CGFloat?) -> URL? {
        base.artworkURL(path: path, width: width)
    }

    // MARK: Filtered

    func discover(_ row: SeerrDiscoverRow, page: Int) async throws -> SeerrTitlePage {
        try await filter(base.discover(row, page: page))
    }

    func search(query: String, page: Int) async throws -> SeerrTitlePage {
        try await filter(base.search(query: query, page: page))
    }

    func related(to ref: SeerrTitleRef, kind: SeerrRelatedKind, page: Int) async throws -> SeerrTitlePage {
        try await filter(base.related(to: ref, kind: kind, page: page))
    }

    func title(_ ref: SeerrTitleRef) async throws -> SeerrTitleDetail {
        if let cached = store.certification(of: ref, server: server), !gate.isAllowed(cached) {
            throw ContentSafetyError.blocked
        }
        let detail = try await base.title(ref)
        // Only the title asked for, judged on the certification its own detail carries.
        guard detail.title.ref == ref, detail.certification.ref == ref else { throw ContentSafetyError.blocked }
        store.record(detail.certification, server: server)
        guard detail.title.isAdult != true, gate.isAllowed(detail.certification) else {
            throw ContentSafetyError.blocked
        }
        return detail
    }

    func myRequests(page: Int) async throws -> SeerrRequestPage {
        let requests = try await base.myRequests(page: page)
        let own = requests.asks.filter(\.isMine)
        let certifications = await certifications(of: own.map(\.ref))
        return SeerrRequestPage(
            page: requests.page,
            pages: requests.pages,
            asks: own.filter { ask in certifications[ask.ref].map(gate.isAllowed) ?? false },
        )
    }

    func ask(_ request: SeerrKidRequest) async throws -> SeerrRequestReceipt {
        let ref = request.title
        let certification: SeerrCertification
        if let fresh = store.certification(of: ref, server: server, maxAge: SeerrCertificationStore.requestFreshness) {
            certification = fresh
        } else {
            guard let fetched = await lookUp(ref) else { throw ContentSafetyError.blocked }
            certification = fetched
        }
        guard gate.isAllowed(certification) else { throw ContentSafetyError.blocked }
        return try await base.ask(SeerrKidRequest(title: ref))
    }

    // MARK: Judging

    private func filter(_ page: SeerrTitlePage) async -> SeerrTitlePage {
        // A movie the listing itself flags adult is dropped before any lookup.
        let candidates = page.titles.filter { $0.isAdult != true }
        let certifications = await certifications(of: candidates.map(\.ref))
        let shown = candidates.filter { title in
            certifications[title.ref].map(gate.isAllowed) ?? false
        }
        return SeerrTitlePage(page: page.page, totalPages: page.totalPages, totalResults: nil, titles: shown)
    }

    /// The certification of each title: from the store while fresh, otherwise looked up, a few at a time. A title
    /// whose lookup failed (now or in the last 30 seconds) has none, so it is hidden.
    private func certifications(of refs: [SeerrTitleRef]) async -> [SeerrTitleRef: SeerrCertification] {
        var found: [SeerrTitleRef: SeerrCertification] = [:]
        var missing: [SeerrTitleRef] = []
        var seen: Set<SeerrTitleRef> = []
        for ref in refs where seen.insert(ref).inserted {
            if let cached = store.certification(of: ref, server: server) {
                found[ref] = cached
            } else if !store.recentlyFailed(ref, server: server) {
                missing.append(ref)
            }
        }
        var start = missing.startIndex
        while start < missing.endIndex {
            let end = min(start + Self.lookupConcurrency, missing.endIndex)
            let batch = missing[start ..< end].map { ($0, lookUpTask(for: $0)) }
            for (ref, task) in batch {
                if let certification = await task.value {
                    found[ref] = certification
                }
            }
            start = end
        }
        return found
    }

    private func lookUp(_ ref: SeerrTitleRef) async -> SeerrCertification? {
        await lookUpTask(for: ref).value
    }

    /// One lookup per title at a time: a lookup another listing already started is shared. Not tied to the request
    /// that started it, so a cancelled screen does not cancel a lookup another one waits for.
    private func lookUpTask(for ref: SeerrTitleRef) -> Task<SeerrCertification?, Never> {
        if let running = lookups[ref] {
            return running
        }
        let task = Task { @MainActor [base, store, server] () -> SeerrCertification? in
            defer { self.lookups[ref] = nil }
            do {
                let certification = try await base.certification(of: ref)
                // Only the title asked for can stand for it.
                guard certification.ref == ref else {
                    store.recordFailure(of: ref, server: server)
                    return nil
                }
                store.record(certification, server: server)
                return certification
            } catch {
                // A cancelled lookup, or one whose profile session ended, says nothing about the title.
                if !error.isCancellation, error as? SeerrSessionError != .ended {
                    store.recordFailure(of: ref, server: server)
                }
                return nil
            }
        }
        lookups[ref] = task
        return task
    }
}
