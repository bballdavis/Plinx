import Foundation
import Observation

// ─────────────────────────────────────────────────────────────────────────────
// DiscoverSeerr — the active profile's Seerr, as Discover shows it
// ─────────────────────────────────────────────────────────────────────────────
//
// One per profile activation (`RootTabView` owns it, and is rebuilt for every
// profile and every new content policy). It reads only through the profile's
// own `SeerrServices`, whose catalog is the safe wrapper
// (`SafeSeerrCatalogService`): no kid screen holds a raw Seerr repository.
//
// It is available only while `PlinxFeatureFlags.seerrKidRequests` is on and the
// profile has a working Seerr link (`SeerrKidAccess`): its own identity or a
// parent's local user, Seerr 3.4.0 or later, and a permission review that
// passed. Otherwise it holds nothing, and Discover shows no Seerr content.
//
// It keeps what Discover's pages share: the rows, the library lookups behind
// Watch, the request limit, and the asks made since the rows were read.
//
// ─────────────────────────────────────────────────────────────────────────────

@MainActor
@Observable
final class DiscoverSeerr {
    struct Row: Equatable {
        enum Phase: Equatable {
            case idle
            case loading
            case loaded
            case failed

            /// Not read yet, or reading: a row Discover expects still holds its place.
            var isPending: Bool {
                self == .idle || self == .loading
            }
        }

        var titles: [SeerrTitle] = []
        var phase: Phase = .idle
        var nextPage = 1
        var hasMore = true
    }

    /// A row under All shows only once it has this many titles to show.
    nonisolated static let minimumRowCount = 4
    /// Rows fill to this many titles, reading at most `maximumPagesPerRow` pages.
    static let rowTarget = 10
    static let maximumPagesPerRow = 3
    static let libraryLookupConcurrency = 3

    /// Only while the profile is signed in to Seerr and the kid flow is on.
    private(set) var services: SeerrServices?
    private(set) var permissionReview: SeerrPermissionReview?
    private(set) var rows: [SeerrDiscoverRow: Row] = [:]
    private(set) var quota: SeerrUserQuota?
    private(set) var library: [SeerrTitleRef: SeerrLibraryPresence] = [:]
    /// Asks made here since the titles were read, by title, with the request Seerr created.
    private(set) var localAsks: [SeerrTitleRef: Int] = [:]
    /// The child's own requests cancelled here (Never mind) since the titles were read.
    private(set) var localCancels: Set<SeerrTitleRef> = []

    /// Finds a title in the profile's filtered libraries, for **Watch**. Without it every available title is hidden.
    @ObservationIgnored var libraryLookup: (@MainActor (SeerrTitle) async -> MediaItem?)?
    @ObservationIgnored private var session: SeerrProfileSession?
    @ObservationIgnored private var accessGeneration = 0
    @ObservationIgnored private var contentGeneration = 0
    @ObservationIgnored private var pendingLookups: Set<SeerrTitleRef> = []

    init() {}

    /// Already signed in: tests and previews.
    init(
        services: SeerrServices,
        permissionReview: SeerrPermissionReview?,
        libraryLookup: (@MainActor (SeerrTitle) async -> MediaItem?)? = nil,
    ) {
        self.services = services
        self.permissionReview = permissionReview
        self.libraryLookup = libraryLookup
    }

    var isAvailable: Bool {
        services != nil
    }

    // MARK: - Access

    /// Signs the active profile in to the family's Seerr when the kid flow is on and a server is set, and keeps its
    /// services only when the profile may see Seerr (`SeerrKidAccess`). With the flag off it ends the profile's
    /// Seerr session and holds nothing.
    func refresh(featureEnabled: Bool, baseURL: URL?, sessionManager: SessionManager) async {
        accessGeneration &+= 1
        let generation = accessGeneration
        guard featureEnabled, let baseURL, let session = sessionManager.seerrSession(baseURL: baseURL) else {
            if self.session != nil || services != nil {
                sessionManager.seerr.endCurrent()
            }
            clear()
            return
        }
        if session !== self.session {
            clear()
            self.session = session
        }
        do {
            let signedIn = try await session.signIn()
            guard generation == accessGeneration else { return }
            guard SeerrKidAccess.isAvailable(featureEnabled: featureEnabled, session: session.state) else {
                clear()
                return
            }
            if signedIn !== services {
                resetContent()
                services = signedIn
            }
            permissionReview = session.permissionReview
        } catch {
            guard generation == accessGeneration else { return }
            clear()
        }
    }

    private func clear() {
        session = nil
        services = nil
        permissionReview = nil
        resetContent()
    }

    private func resetContent() {
        contentGeneration &+= 1
        rows = [:]
        quota = nil
        library = [:]
        localAsks = [:]
        localCancels = []
        pendingLookups = []
    }

    // MARK: - Rows

    /// Loads each row that has not loaded yet, to `rowTarget` titles, and the request limit.
    func loadRows(_ wanted: [SeerrDiscoverRow]) async {
        if quota == nil {
            await loadQuota()
        }
        await withTaskGroup(of: Void.self) { group in
            for row in wanted where rows[row]?.phase != .loaded && rows[row]?.phase != .loading {
                group.addTask { @MainActor in
                    await self.fill(row)
                }
            }
        }
    }

    /// Pull to refresh: reads every row shown so far again. The asks made here are then in Seerr's own answers.
    func reload() async {
        let shown = Array(rows.keys)
        resetContent()
        await loadRows(shown)
    }

    /// Reads pages until the row has `rowTarget` titles to show, Seerr has no more, or `maximumPagesPerRow` pages
    /// were read.
    private func fill(_ row: SeerrDiscoverRow) async {
        guard let services else { return }
        let generation = contentGeneration
        var content = rows[row] ?? Row()
        content.phase = .loading
        rows[row] = content
        var pagesRead = 0
        while content.hasMore, pagesRead < Self.maximumPagesPerRow,
              shownCount(of: content.titles) < Self.rowTarget
        {
            do {
                let page = try await services.catalog.discover(row, page: content.nextPage)
                guard generation == contentGeneration else { return }
                content.titles = Self.merging(content.titles, page.titles)
                content.nextPage = page.page + 1
                content.hasMore = page.hasMore
                pagesRead += 1
                rows[row] = content
                await lookUpLibrary(for: page.titles)
                guard generation == contentGeneration else { return }
            } catch {
                guard generation == contentGeneration else { return }
                if !error.isCancellation {
                    content.phase = content.titles.isEmpty ? .failed : .loaded
                    rows[row] = content
                } else {
                    content.phase = .idle
                    rows[row] = content
                }
                return
            }
        }
        content.phase = .loaded
        rows[row] = content
    }

    /// The next page of a row, for its grid ("See all", Movies and Shows).
    func loadMore(_ row: SeerrDiscoverRow) async {
        guard let services, var content = rows[row], content.phase == .loaded, content.hasMore else { return }
        let generation = contentGeneration
        content.phase = .loading
        rows[row] = content
        do {
            let page = try await services.catalog.discover(row, page: content.nextPage)
            guard generation == contentGeneration else { return }
            content.titles = Self.merging(content.titles, page.titles)
            content.nextPage = page.page + 1
            content.hasMore = page.hasMore
            content.phase = .loaded
            rows[row] = content
            await lookUpLibrary(for: page.titles)
        } catch {
            guard generation == contentGeneration else { return }
            content.phase = .loaded
            content.hasMore = !error.isCancellation ? false : content.hasMore
            rows[row] = content
        }
    }

    /// The titles of a row a child sees, optionally of one kind only. Hidden titles are left out.
    func titles(in row: SeerrDiscoverRow, kind: SeerrTitleRef.Kind? = nil) -> [SeerrTitle] {
        (rows[row]?.titles ?? []).filter { title in
            (kind == nil || title.ref.kind == kind) && state(for: title).isShown
        }
    }

    func phase(of row: SeerrDiscoverRow) -> Row.Phase {
        rows[row]?.phase ?? .idle
    }

    func hasMore(_ row: SeerrDiscoverRow) -> Bool {
        rows[row]?.hasMore ?? true
    }

    /// How a row's rail shows: its placeholder while the row still reads, the rail once it has `minimumCount` titles
    /// (`minimumRowCount` for a rail), and nothing once it finished with fewer.
    func presence(
        of row: SeerrDiscoverRow,
        kind: SeerrTitleRef.Kind? = nil,
        minimumCount: Int = minimumRowCount
    ) -> DiscoverSectionPresence {
        DiscoverSectionPresence(
            hasContent: titles(in: row, kind: kind).count >= minimumCount,
            isLoading: phase(of: row).isPending
        )
    }

    /// What rows that show nothing come to once none still reads.
    enum Shortfall: Equatable {
        /// Every row failed to read.
        case failed
        /// The rows read, and none had enough to show.
        case empty
    }

    /// Why `rows` show nothing at all, once every one has finished reading: `nil` while one shows or still reads.
    func shortfall(
        of rows: [SeerrDiscoverRow],
        kind: SeerrTitleRef.Kind? = nil,
        minimumCount: Int = minimumRowCount
    ) -> Shortfall? {
        guard !rows.isEmpty,
              rows.allSatisfy({ presence(of: $0, kind: kind, minimumCount: minimumCount) == .hidden })
        else {
            return nil
        }
        return rows.allSatisfy { phase(of: $0) == .failed } ? .failed : .empty
    }

    private func shownCount(of titles: [SeerrTitle]) -> Int {
        titles.filter { state(for: $0).isShown }.count
    }

    static func merging(_ existing: [SeerrTitle], _ new: [SeerrTitle]) -> [SeerrTitle] {
        var seen = Set(existing.map(\.ref))
        return existing + new.filter { seen.insert($0.ref).inserted }
    }

    // MARK: - Title state

    func state(for title: SeerrTitle) -> SeerrKidTitleState {
        SeerrKidTitleState.resolve(
            title,
            library: library[title.ref] ?? .unknown,
            canRequest: canRequest(title.ref.kind),
            quotaReached: isQuotaReached(for: title.ref.kind),
            localAsk: localAsks[title.ref],
            cancelledLocally: localCancels.contains(title.ref),
        )
    }

    func cardModel(for title: SeerrTitle, width: CGFloat) -> SeerrTitleCardModel {
        SeerrTitleCardModel(
            title: title,
            state: state(for: title),
            rating: services?.rating(of: title.ref),
            artworkURL: title.posterPath.flatMap { services?.catalog.artworkURL(path: $0, width: width) },
        )
    }

    func canRequest(_ kind: SeerrTitleRef.Kind) -> Bool {
        permissionReview?.canRequest(kind) ?? false
    }

    func isQuotaReached(for kind: SeerrTitleRef.Kind) -> Bool {
        switch kind {
        case .movie: quota?.movie.restricted ?? false
        case .tv: quota?.tv.restricted ?? false
        }
    }

    /// The library copy behind **Watch**.
    func libraryItem(for ref: SeerrTitleRef) -> MediaItem? {
        library[ref]?.item
    }

    /// Looks up, a few at a time, the titles Seerr reports as available. Until a title is found it stays hidden.
    func lookUpLibrary(for titles: [SeerrTitle]) async {
        let available = titles.filter { title in
            switch title.availability {
            case .available, .partiallyAvailable:
                library[title.ref] == nil && !pendingLookups.contains(title.ref)
            default:
                false
            }
        }
        guard !available.isEmpty else { return }
        guard let libraryLookup else {
            for title in available {
                library[title.ref] = .notFound
            }
            return
        }
        let generation = contentGeneration
        available.forEach { pendingLookups.insert($0.ref) }
        var start = available.startIndex
        while start < available.endIndex {
            let end = min(start + Self.libraryLookupConcurrency, available.endIndex)
            let found = await withTaskGroup(of: (SeerrTitleRef, MediaItem?).self) { group in
                for title in available[start ..< end] {
                    group.addTask { @MainActor in
                        await (title.ref, libraryLookup(title))
                    }
                }
                var found: [(SeerrTitleRef, MediaItem?)] = []
                for await value in group {
                    found.append(value)
                }
                return found
            }
            guard generation == contentGeneration else { return }
            for (ref, item) in found {
                library[ref] = item.map(SeerrLibraryPresence.found) ?? .notFound
                pendingLookups.remove(ref)
            }
            start = end
        }
    }

    /// Records a library lookup made elsewhere (the title page).
    func recordLibrary(_ presence: SeerrLibraryPresence, for ref: SeerrTitleRef) {
        library[ref] = presence
    }

    // MARK: - Search

    /// Titles matching `query`, for the Search tab's **Ask a grown-up** section, through the safe catalog: pages are
    /// read until `rowTarget` titles a child may see, Seerr has no more, or `maximumPagesPerRow` pages were read. The
    /// request limit is read first, so each title shows the right state.
    func search(_ query: String) async throws -> [SeerrTitle] {
        guard let services else { throw SeerrSessionError.ended }
        if quota == nil {
            await loadQuota()
        }
        var titles: [SeerrTitle] = []
        var page = 1
        var pagesRead = 0
        var hasMore = true
        while hasMore, pagesRead < Self.maximumPagesPerRow, shownCount(of: titles) < Self.rowTarget {
            let result = try await services.catalog.search(query: query, page: page)
            // A session that ended or changed meanwhile hands out nothing.
            guard services === self.services else { throw SeerrSessionError.ended }
            try Task.checkCancellation()
            titles = Self.merging(titles, result.titles)
            hasMore = result.hasMore
            page = result.page + 1
            pagesRead += 1
        }
        return titles
    }

    /// Whether a title the catalog handed out still passes the boundary under the current policy: its certification is
    /// cached for this server and allowed. Search re-checks every title with it before showing it.
    func passesBoundary(_ title: SeerrTitle) -> Bool {
        services?.rating(of: title.ref) != nil
    }

    // MARK: - Asking

    func loadQuota() async {
        guard let services else { return }
        let generation = contentGeneration
        guard let loaded = try? await services.catalog.quota(), generation == contentGeneration else { return }
        quota = loaded
    }

    /// Asks a grown-up for the title, as the profile's own Seerr user, through the safe catalog: a title that no longer
    /// passes is refused before anything reaches Seerr (`ContentSafetyError.blocked`).
    func ask(_ ref: SeerrTitleRef) async throws {
        guard let services else { throw SeerrSessionError.ended }
        let receipt = try await services.catalog.ask(SeerrKidRequest(title: ref))
        localCancels.remove(ref)
        // Without an ID, the ask still shows; only Never mind needs it.
        localAsks[ref] = receipt.requestID ?? 0
        await loadQuota()
    }

    /// Cancels the child's own pending request (Never mind).
    func cancel(_ ref: SeerrTitleRef, requestID: Int) async throws {
        guard let services else { throw SeerrSessionError.ended }
        try await services.catalog.cancel(requestID: requestID)
        localAsks[ref] = nil
        localCancels.insert(ref)
        await loadQuota()
    }
}
