import CoreGraphics
import Foundation
import PlinxCore
import PlinxUI
import Testing
@testable import Plinx

// The kid side of Seerr in Discover (docs/product/seerr-discover.md, step 5): the shared request status, a Seerr
// title's state and card, and what Discover shows through the profile's safe Seerr catalog.

// MARK: - Shared request status

@MainActor
struct KidRequestStatusTests {
    @Test func `seerr requests map to the shared status`() {
        let cases: [(SeerrMediaRequestStatus?, SeerrMediaStatus?, Bool, KidRequestStatus?)] = [
            (.pending, .pending, false, .waiting),
            (nil, nil, false, .waiting),
            (.approved, .pending, false, .onItsWay),
            (.pending, .processing, false, .onItsWay),
            (.completed, .processing, false, .onItsWay),
            (.completed, .pending, false, .onItsWay),
            // Completed, but the media is gone or unknown: the ask is over, and the title page offers Ask again.
            (.completed, .deleted, false, nil),
            (.completed, .unknown, false, nil),
            (.completed, nil, false, nil),
            (.approved, .available, true, .ready),
            (.completed, .partiallyAvailable, true, .ready),
            (.declined, .unknown, false, .notThisTime),
            (.pending, .blacklisted, false, .notThisTime),
            (.failed, .pending, false, .somethingWentWrong),
            // Available, but not in this profile's own filtered library: hidden, never hinted at.
            (.approved, .available, false, nil),
            (.pending, .partiallyAvailable, false, nil),
        ]
        for (request, availability, isInLibrary, expected) in cases {
            #expect(
                KidRequestStatus.seerr(request: request, availability: availability, isInLibrary: isInLibrary)
                    == expected,
                "\(String(describing: request)) \(String(describing: availability)) \(isInLibrary)",
            )
        }
    }

    @Test func `youtarr requests map to the shared status`() {
        #expect(KidRequestStatus.youtarr(.pending) == .waiting)
        #expect(KidRequestStatus.youtarr(.unknown("queued")) == .waiting)
        #expect(KidRequestStatus.youtarr(.approved) == .onItsWay)
        #expect(KidRequestStatus.youtarr(.processing) == .onItsWay)
        #expect(KidRequestStatus.youtarr(.completed) == .ready)
        #expect(KidRequestStatus.youtarr(.rejected) == .notThisTime)
        #expect(KidRequestStatus.youtarr(.failed) == .somethingWentWrong)
        #expect(KidRequestStatus.youtarr(.cancelled) == nil)
    }

    @Test func `my asks groups what can be watched first`() {
        #expect(KidRequestStatus.groupOrder == [.ready, .onItsWay, .waiting, .notThisTime, .somethingWentWrong])
        #expect(KidRequestStatus.groupOrder.filter(\.isActive) == [.onItsWay, .waiting])
    }

    @Test func `statuses draw the shared card states`() {
        #expect(KidRequestStatus.ready.cardStatus == .watch)
        #expect(KidRequestStatus.onItsWay.cardStatus == .onItsWay)
        #expect(KidRequestStatus.waiting.cardStatus == .asked)
        #expect(KidRequestStatus.notThisTime.cardStatus == .ask)
    }

    @Test func `youtarr cards read ask, asked, on its way or video`() {
        #expect(YoutarrVideoActionState.eligible.cardStatus == .ask)
        #expect(YoutarrVideoActionState.failed("x").cardStatus == .ask)
        #expect(YoutarrVideoActionState.submitting.cardStatus == .asked)
        #expect(YoutarrVideoActionState.requested(nil).cardStatus == .asked)
        #expect(YoutarrVideoActionState.requested(.pending).cardStatus == .asked)
        #expect(YoutarrVideoActionState.requested(.processing).cardStatus == .onItsWay)
        #expect(YoutarrVideoActionState.requested(.completed).cardStatus == .video)
        #expect(YoutarrVideoActionState.requested(.cancelled).cardStatus == .asked)
        #expect(YoutarrVideoActionState.downloaded.cardStatus == .video)
        #expect(YoutarrVideoActionState.unavailable.cardStatus == .video)
    }
}

// MARK: - A Seerr title's state and card

@MainActor
struct SeerrKidTitleStateTests {
    private func title(
        _ availability: SeerrMediaStatus? = nil,
        requests: [SeerrTitleRequest] = [],
        kind: SeerrTitleRef.Kind = .movie,
    ) -> SeerrTitle {
        KidSeerrFixtures.title(id: 10, name: "Lantern Valley", kind: kind, availability: availability, requests: requests)
    }

    private func resolve(
        _ title: SeerrTitle,
        library: SeerrLibraryPresence = .unknown,
        canRequest: Bool = true,
        quotaReached: Bool = false,
        localAsk: Int? = nil,
        cancelledLocally: Bool = false,
    ) -> SeerrKidTitleState {
        SeerrKidTitleState.resolve(
            title,
            library: library,
            canRequest: canRequest,
            quotaReached: quotaReached,
            localAsk: localAsk,
            cancelledLocally: cancelledLocally,
        )
    }

    @Test func `an available title is watch only when the profile's library has it`() {
        let item = KidSeerrFixtures.libraryItem()
        #expect(resolve(title(.available), library: .found(item)) == .watch)
        #expect(resolve(title(.partiallyAvailable), library: .found(item)) == .watch)
        #expect(resolve(title(.available), library: .notFound) == .hidden)
        #expect(resolve(title(.available), library: .unknown) == .hidden)
        #expect(resolve(title(.blacklisted)) == .hidden)
    }

    @Test func `requests resolve to asked, on its way or ask without naming who asked`() {
        let mine = SeerrTitleRequest(id: 4, status: .pending, isMine: true)
        let theirs = SeerrTitleRequest(id: 5, status: .pending, isMine: false)
        let approved = SeerrTitleRequest(id: 6, status: .approved, isMine: false)
        let declined = SeerrTitleRequest(id: 7, status: .declined, isMine: true)
        #expect(resolve(title(.pending, requests: [theirs, mine])) == .askedByMe(requestID: 4))
        #expect(resolve(title(.pending, requests: [theirs])) == .askedBySomeoneElse)
        #expect(resolve(title(.pending)) == .askedBySomeoneElse)
        #expect(resolve(title(.processing, requests: [approved])) == .onItsWay)
        #expect(resolve(title(.unknown, requests: [declined])) == .ask)
        #expect(resolve(title()) == .ask)
    }

    /// The title page and My asks agree on a completed request whose media is gone: no status, and Ask again.
    @Test func `a completed request whose media is gone can be asked again`() {
        let completed = SeerrTitleRequest(id: 8, status: .completed, isMine: true)
        for availability in [SeerrMediaStatus.deleted, .unknown, nil] as [SeerrMediaStatus?] {
            #expect(resolve(title(availability, requests: [completed])) == .ask, "\(String(describing: availability))")
            #expect(
                KidRequestStatus.seerr(request: .completed, availability: availability, isInLibrary: false) == nil,
                "\(String(describing: availability))",
            )
        }
        #expect(resolve(title(.processing, requests: [completed])) == .onItsWay)
        #expect(KidRequestStatus.seerr(request: .completed, availability: .processing, isInLibrary: false) == .onItsWay)
    }

    @Test func `permissions, the request limit and local asks change what the child can do`() {
        #expect(resolve(title(), canRequest: false) == .viewOnly)
        #expect(resolve(title(), quotaReached: true) == .quotaReached)
        #expect(resolve(title(), localAsk: 31) == .askedByMe(requestID: 31))
        let mine = SeerrTitleRequest(id: 4, status: .pending, isMine: true)
        #expect(resolve(title(.pending, requests: [mine]), cancelledLocally: true) == .ask)
    }

    @Test func `states draw watch, ask, asked or on its way`() {
        #expect(SeerrKidTitleState.watch.cardStatus == .watch)
        #expect(SeerrKidTitleState.ask.cardStatus == .ask)
        #expect(SeerrKidTitleState.askedByMe(requestID: 1).cardStatus == .asked)
        #expect(SeerrKidTitleState.askedBySomeoneElse.cardStatus == .asked)
        #expect(SeerrKidTitleState.onItsWay.cardStatus == .onItsWay)
        #expect(SeerrKidTitleState.viewOnly.cardStatus == nil)
        #expect(SeerrKidTitleState.quotaReached.cardStatus == nil)
        #expect(!SeerrKidTitleState.hidden.isShown)
    }

    @Test func `the card shows the title, year, rating and state`() {
        let artwork = URL(string: "http://seerr.local:5055/imageproxy/tmdb/t/p/w185/poster.jpg")
        let model = SeerrTitleCardModel(title: title(), state: .askedByMe(requestID: 2), rating: " PG ", artworkURL: artwork)
        #expect(model.title == "Lantern Valley")
        #expect(model.metadata == ["2024"])
        #expect(model.rating == "PG")
        #expect(model.status == .asked)
        #expect(model.artworkURL == artwork)
        #expect(model.accessibilityIdentifier == "discover.seerr.movie.10")
        #expect(model.accessibilityLabel.hasPrefix("Lantern Valley, 2024, PG"))
    }

    @Test func `without image caching the card draws a title tile`() {
        let model = SeerrTitleCardModel(title: title(kind: .tv), state: .ask, rating: "", artworkURL: nil)
        #expect(model.artworkURL == nil)
        #expect(model.rating == nil)
        #expect(model.accessibilityIdentifier == "discover.seerr.tv.10")
    }

    @Test func `artwork is drawn from Seerr's image proxy only`() throws {
        #expect(SeerrArtworkLoader.isProxyURL(try #require(URL(string: "http://seerr.local:5055/imageproxy/tmdb/t/p/w185/a.jpg"))))
        #expect(!SeerrArtworkLoader.isProxyURL(try #require(URL(string: "https://image.tmdb.org/t/p/w185/a.jpg"))))
        #expect(!SeerrArtworkLoader.isProxyURL(try #require(URL(string: "file:///imageproxy/a.jpg"))))
        #expect(SeerrArtworkLoader.session.configuration.httpCookieStorage == nil)
        #expect(!SeerrArtworkLoader.session.configuration.httpShouldSetCookies)
    }
}

// MARK: - Discover through the safe catalog

@MainActor
struct DiscoverSeerrTests {
    private func discover(
        _ catalog: KidSeerrCatalog,
        permissions: Int = SeerrPermission.request.rawValue,
        libraryLookup: (@MainActor (SeerrTitle) async -> MediaItem?)? = nil,
    ) -> DiscoverSeerr {
        let services = SeerrServices(
            catalog: catalog,
            baseURL: KidSeerrFixtures.baseURL,
            contentGate: ContentSafetyGate(policy: .ratingOnly(maxMovie: .pg, maxTV: .tvPg, allowUnrated: true)),
            certificationStore: SeerrCertificationStore(fileURL: nil),
        )
        return DiscoverSeerr(
            services: services,
            permissionReview: SeerrPermissionReview(permissions: permissions),
            libraryLookup: libraryLookup,
        )
    }

    @Test func `only titles that pass the boundary reach Discover`() async {
        let catalog = KidSeerrCatalog()
        let discover = discover(catalog)
        await discover.loadRows([.popularMovies])
        let shown = discover.titles(in: .popularMovies).map(\.ref.tmdbID)
        #expect(shown == KidSeerrFixtures.allowedMovieIDs)
        for blocked in [KidSeerrFixtures.overCeilingID, KidSeerrFixtures.unratedID, KidSeerrFixtures.adultID] {
            #expect(!shown.contains(blocked))
        }
        // The rating chip shows the certification that let each title through.
        #expect(discover.cardModel(for: discover.titles(in: .popularMovies)[0], width: 120).rating == "G")
    }

    @Test func `a row holds its place until it reads, then shows with four titles or is dropped`() async {
        let catalog = KidSeerrCatalog()
        let discover = discover(catalog)
        // Expected but not read yet: the placeholder rail holds its place.
        #expect(discover.presence(of: .popularMovies) == .loading)
        #expect(discover.shortfall(of: [.popularMovies]) == nil)

        await discover.loadRows([.popularMovies])
        #expect(discover.presence(of: .popularMovies) == .shown)
        // The four movies leave no shows: once read, the rail is dropped rather than drawn short.
        #expect(discover.presence(of: .popularMovies, kind: .tv) == .hidden)
        // A grid shows from one title.
        #expect(discover.presence(of: .popularMovies, kind: .tv, minimumCount: 1) == .hidden)
        #expect(discover.presence(of: .popularMovies, minimumCount: 1) == .shown)
        #expect(discover.shortfall(of: [.popularMovies]) == nil)
        #expect(discover.shortfall(of: [.popularMovies], kind: .tv) == .empty)
    }

    @Test func `a row with too few titles is dropped, and the page says so once every row has read`() async {
        // Three allowed titles make too short a rail under All.
        let short = discover(KidSeerrCatalog(limit: 3))
        await short.loadRows([.popularShows])
        #expect(short.presence(of: .popularShows) == .hidden)
        #expect(short.shortfall(of: [.popularShows]) == .empty)

        // A failed row is dropped; the page shows the error only when every row failed.
        let failing = discover(KidSeerrCatalog(failingRows: [.trending]))
        await failing.loadRows([.popularMovies, .trending])
        #expect(failing.phase(of: .trending) == .failed)
        #expect(failing.presence(of: .trending) == .hidden)
        #expect(failing.shortfall(of: [.trending]) == .failed)
        #expect(failing.shortfall(of: [.popularMovies, .trending]) == nil)
        // A row not read yet keeps the page from saying anything.
        #expect(failing.shortfall(of: [.trending, .upcomingMovies]) == nil)
    }

    @Test func `a section with content shows, one still reading holds its place, and one that finished empty is dropped`() {
        #expect(DiscoverSectionPresence(hasContent: true, isLoading: true) == .shown)
        #expect(DiscoverSectionPresence(hasContent: true, isLoading: false) == .shown)
        #expect(DiscoverSectionPresence(hasContent: false, isLoading: true) == .loading)
        #expect(DiscoverSectionPresence(hasContent: false, isLoading: false) == .hidden)
    }

    @Test func `on iPhone and iPad a placeholder card keeps the card placeholder's own title and metadata bars`() {
        for labels in [DiscoverRailPlaceholder.CardLabels.seerrTitle, .youtarrVideo, .youtarrChannel] {
            let card = labels.cardPlaceholder(shape: .poster, width: 120, artworkHeight: 120)
            #expect(!card.showsStatus)
            #expect(card.metadataLineCount == 1)
            #expect(card.artworkHeight == 120)
        }
    }

    @Test func `an available title shows Watch once the library has it, and is hidden otherwise`() async {
        let catalog = KidSeerrCatalog(availableID: KidSeerrFixtures.allowedMovieIDs[1])
        let item = KidSeerrFixtures.libraryItem()
        let found = discover(catalog, libraryLookup: { _ in item })
        await found.loadRows([.popularMovies])
        let available = try? #require(found.titles(in: .popularMovies).first { $0.ref.tmdbID == KidSeerrFixtures.allowedMovieIDs[1] })
        #expect(available.map(found.state(for:)) == .watch)
        #expect(found.libraryItem(for: .movie(KidSeerrFixtures.allowedMovieIDs[1])) == item)

        let missing = discover(catalog, libraryLookup: { _ in nil })
        await missing.loadRows([.popularMovies])
        #expect(!missing.titles(in: .popularMovies).contains { $0.ref.tmdbID == KidSeerrFixtures.allowedMovieIDs[1] })
    }

    @Test func `asking records the child's own request and shows asked`() async throws {
        let catalog = KidSeerrCatalog()
        let discover = discover(catalog)
        await discover.loadRows([.popularMovies])
        let ref = SeerrTitleRef.movie(KidSeerrFixtures.allowedMovieIDs[0])
        try await discover.ask(ref)
        #expect(catalog.asked == [ref])
        let title = try #require(discover.titles(in: .popularMovies).first { $0.ref == ref })
        #expect(discover.state(for: title) == .askedByMe(requestID: KidSeerrCatalog.createdRequestID))
        #expect(discover.cardModel(for: title, width: 120).status == .asked)

        try await discover.cancel(ref, requestID: KidSeerrCatalog.createdRequestID)
        #expect(catalog.cancelled == [KidSeerrCatalog.createdRequestID])
        #expect(discover.state(for: title) == .ask)
    }

    @Test func `a blocked title is never asked for`() async {
        let catalog = KidSeerrCatalog()
        let discover = discover(catalog)
        await #expect(throws: ContentSafetyError.blocked) {
            try await discover.ask(.movie(KidSeerrFixtures.overCeilingID))
        }
        await #expect(throws: ContentSafetyError.blocked) {
            try await discover.ask(.movie(KidSeerrFixtures.adultID))
        }
        #expect(catalog.asked.isEmpty)
    }

    @Test func `without a request permission titles show without ask`() async {
        let catalog = KidSeerrCatalog()
        let discover = discover(catalog, permissions: 0)
        await discover.loadRows([.popularMovies])
        let title = discover.titles(in: .popularMovies)[0]
        #expect(discover.state(for: title) == .viewOnly)
        #expect(discover.cardModel(for: title, width: 120).status == nil)
    }
}

// MARK: - Fixtures

@MainActor
enum KidSeerrFixtures {
    static let baseURL = URL(string: "http://seerr.local:5055")!
    static let allowedMovieIDs = [101, 102, 103, 104]
    static let overCeilingID = 201
    static let unratedID = 202
    static let adultID = 203

    static func title(
        id: Int,
        name: String,
        kind: SeerrTitleRef.Kind = .movie,
        availability: SeerrMediaStatus? = nil,
        requests: [SeerrTitleRequest] = [],
        isAdult: Bool? = false,
    ) -> SeerrTitle {
        SeerrTitle(
            ref: SeerrTitleRef(kind: kind, tmdbID: id),
            name: name,
            overview: nil,
            year: 2024,
            posterPath: "/poster\(id).jpg",
            backdropPath: nil,
            isAdult: isAdult,
            availability: availability,
            requests: requests,
        )
    }

    static func libraryItem() -> MediaItem {
        MediaItem.make(
            id: "lantern-valley",
            server: ServerIdentity(provider: .plex, id: "family"),
            title: "Lantern Valley",
            externalIDs: ExternalIDs(tmdb: "101"),
            year: 2024,
            contentRating: "G",
        )
    }
}

/// A raw Seerr catalog with four allowed movies (G and PG) next to an R movie, a movie with only NR and a G movie TMDB
/// flags adult. `SeerrServices` wraps it in the real `SafeSeerrCatalogService`.
@MainActor
final class KidSeerrCatalog: SeerrCatalogService {
    static let createdRequestID = 77

    private let availableID: Int?
    /// Rows whose listing fails.
    private let failingRows: Set<SeerrDiscoverRow>
    /// Lists only the first this many allowed movies.
    private let limit: Int?
    private(set) var asked: [SeerrTitleRef] = []
    private(set) var cancelled: [Int] = []

    init(availableID: Int? = nil, failingRows: Set<SeerrDiscoverRow> = [], limit: Int? = nil) {
        self.availableID = availableID
        self.failingRows = failingRows
        self.limit = limit
    }

    private var titles: [SeerrTitle] {
        KidSeerrFixtures.allowedMovieIDs.prefix(limit ?? .max).map { id in
            KidSeerrFixtures.title(id: id, name: "Allowed \(id)", availability: id == availableID ? .available : nil)
        } + [
            KidSeerrFixtures.title(id: KidSeerrFixtures.overCeilingID, name: "Over the ceiling"),
            KidSeerrFixtures.title(id: KidSeerrFixtures.unratedID, name: "Unrated"),
            // The listing's own adult flag drops it before any lookup.
            KidSeerrFixtures.title(id: KidSeerrFixtures.adultID, name: "Adult", isAdult: true),
        ]
    }

    private func certifications(of ref: SeerrTitleRef) -> [String] {
        switch ref.tmdbID {
        case KidSeerrFixtures.allowedMovieIDs[0]: ["G"]
        case KidSeerrFixtures.overCeilingID: ["PG", "R"]
        case KidSeerrFixtures.unratedID: ["NR"]
        case KidSeerrFixtures.adultID: ["G"]
        default: ["PG"]
        }
    }

    func instance() async throws -> SeerrInstance {
        SeerrInstance(
            version: "3.5.2",
            mediaServerType: .plex,
            cacheImages: false,
            localLogin: true,
            newPlexLogin: false,
            partialRequestsEnabled: false,
            enableSpecialEpisodes: false,
        )
    }

    func currentUser() async throws -> SeerrUser {
        SeerrUser(id: 7, permissions: SeerrPermission.request.rawValue, displayName: "Kid", avatar: nil)
    }

    func quota() async throws -> SeerrUserQuota {
        let open = SeerrQuotaRestriction(days: nil, limit: nil, used: 0, remaining: nil, restricted: false)
        return SeerrUserQuota(movie: open, tv: open)
    }

    func discover(_ row: SeerrDiscoverRow, page: Int) async throws -> SeerrTitlePage {
        if failingRows.contains(row) {
            throw SeerrAPIError.requestFailed(statusCode: 500)
        }
        return SeerrTitlePage(page: page, totalPages: 1, totalResults: titles.count, titles: titles)
    }

    func search(query _: String, page: Int) async throws -> SeerrTitlePage {
        SeerrTitlePage(page: page, totalPages: 1, totalResults: titles.count, titles: titles)
    }

    func title(_ ref: SeerrTitleRef) async throws -> SeerrTitleDetail {
        guard let title = titles.first(where: { $0.ref == ref }) else { throw SeerrAPIError.requestFailed(statusCode: 404) }
        return try await SeerrTitleDetail(
            title: title,
            certification: certification(of: ref),
            runtimeMinutes: 90,
            seasonCount: nil,
            genres: ["Family"],
            castNames: [],
            tagline: nil,
            seasons: [],
        )
    }

    func related(to _: SeerrTitleRef, kind _: SeerrRelatedKind, page: Int) async throws -> SeerrTitlePage {
        SeerrTitlePage(page: page, totalPages: 1, totalResults: nil, titles: titles)
    }

    func certification(of ref: SeerrTitleRef) async throws -> SeerrCertification {
        SeerrCertification(
            ref: ref,
            isAdult: ref.tmdbID == KidSeerrFixtures.adultID,
            usCertifications: certifications(of: ref),
        )
    }

    func myRequests(page: Int) async throws -> SeerrRequestPage {
        SeerrRequestPage(page: page, pages: 1, asks: [])
    }

    func ask(_ request: SeerrKidRequest) async throws -> SeerrRequestReceipt {
        asked.append(request.title)
        return SeerrRequestReceipt(requestID: Self.createdRequestID, status: .pending)
    }

    func cancel(requestID: Int) async throws {
        cancelled.append(requestID)
    }

    func artworkURL(path _: String, width _: CGFloat?) -> URL? {
        nil
    }
}

// MARK: - Leftover Seerr cookies

struct SeerrLegacyCookieCleanupTests {
    private func cookie(_ name: String, domain: String) -> HTTPCookie {
        HTTPCookie(properties: [.domain: domain, .path: "/", .name: name, .value: "old-session"])!
    }

    @Test func `the configured host's leftover Seerr cookie is deleted once per install`() throws {
        let defaults = try #require(UserDefaults(suiteName: "SeerrLegacyCookieCleanupTests.\(UUID().uuidString)"))
        let storage = try #require(URLSessionConfiguration.ephemeral.httpCookieStorage)
        storage.setCookie(cookie("connect.sid", domain: "seerr.local"))
        storage.setCookie(cookie("connect.sid", domain: "other.local"))
        storage.setCookie(cookie("theme", domain: "seerr.local"))
        let baseURL = URL(string: "http://seerr.local:5055")

        #expect(SeerrLegacyCookieCleanup.runOnce(baseURL: baseURL, defaults: defaults, storage: storage) == 1)
        let left = (storage.cookies ?? []).map { "\($0.name)@\($0.domain)" }.sorted()
        #expect(left == ["connect.sid@other.local", "theme@seerr.local"])

        // A later launch leaves the jar alone.
        storage.setCookie(cookie("connect.sid", domain: "seerr.local"))
        #expect(SeerrLegacyCookieCleanup.runOnce(baseURL: baseURL, defaults: defaults, storage: storage) == 0)
        #expect(storage.cookies?.contains { $0.name == "connect.sid" && $0.domain == "seerr.local" } == true)
    }

    @Test func `cookies match the host or a parent domain only`() {
        #expect(SeerrLegacyCookieCleanup.matches(domain: "seerr.local", host: "seerr.local"))
        #expect(SeerrLegacyCookieCleanup.matches(domain: ".example.com", host: "seerr.example.com"))
        #expect(!SeerrLegacyCookieCleanup.matches(domain: "example.com", host: "badexample.com"))
        #expect(!SeerrLegacyCookieCleanup.matches(domain: "", host: "seerr.local"))
    }
}
