import CoreGraphics
import Foundation

/// The raw `SeerrCatalogService`: Seerr's API as the signed-in user, mapped to the values kid screens may hold.
///
/// It decodes what the safety boundary judges (the adult flag, movie `release_dates` and show `content_ratings`) and
/// drops what kids never see: people and collections, trailers and outside links, and the names of whoever else asked
/// for a title. It filters nothing by rating: `SeerrServices` only hands it out wrapped in `SafeSeerrCatalogService`.
@MainActor
final class SeerrCatalogRepository: SeerrCatalogService {
    /// Requests listed per page of `myRequests(page:)`.
    static let requestPageSize = 20

    private let baseURL: URL
    private let currentUserID: Int
    private let movieCertificationHint: @MainActor () -> String?
    private let today: () -> Date
    private let auth: SeerrAuthRepository
    private let settings: SeerrSettingsRepository
    private let discovery: SeerrDiscoverRepository
    private let media: SeerrMediaRepository
    private let requests: SeerrRequestRepository
    /// The last instance read, for artwork URLs, which need to know whether Seerr's image proxy answers.
    private(set) var latestInstance: SeerrInstance?

    /// - Parameters:
    ///   - connection: The signed-in profile's own connection (`SeerrProfileSession`); once it closes, every call
    ///     fails with `SeerrSessionError.ended`.
    ///   - currentUserID: The signed-in Seerr user, the only requester whose requests are listed as the user's own.
    ///   - movieCertificationHint: The highest US movie certification worth asking Seerr for; a hint only.
    init(
        baseURL: URL,
        connection: SeerrConnection,
        currentUserID: Int,
        instance: SeerrInstance? = nil,
        movieCertificationHint: @escaping @MainActor () -> String? = { nil },
        today: @escaping () -> Date = Date.init,
    ) {
        self.baseURL = baseURL
        self.currentUserID = currentUserID
        self.movieCertificationHint = movieCertificationHint
        self.today = today
        latestInstance = instance
        auth = SeerrAuthRepository(baseURL: baseURL, connection: connection)
        settings = SeerrSettingsRepository(baseURL: baseURL, connection: connection)
        discovery = SeerrDiscoverRepository(baseURL: baseURL, connection: connection)
        media = SeerrMediaRepository(baseURL: baseURL, connection: connection)
        requests = SeerrRequestRepository(baseURL: baseURL, connection: connection)
    }

    // MARK: - Server and user

    func instance() async throws -> SeerrInstance {
        let publicSettings = try await settings.getPublicSettings()
        let status = try await auth.fetchStatus()
        let instance = Self.instance(settings: publicSettings, status: status)
        latestInstance = instance
        return instance
    }

    func currentUser() async throws -> SeerrUser {
        try await auth.fetchCurrentUser()
    }

    func quota() async throws -> SeerrUserQuota {
        try await auth.fetchQuota(userId: currentUserID)
    }

    nonisolated static func instance(settings: SeerrSettings, status: SeerrStatus) -> SeerrInstance {
        SeerrInstance(
            version: status.version,
            mediaServerType: SeerrMediaServerType(rawValue: settings.mediaServerType),
            cacheImages: settings.cacheImages ?? false,
            localLogin: settings.localLogin ?? false,
            newPlexLogin: settings.newPlexLogin ?? false,
            partialRequestsEnabled: settings.partialRequestsEnabled,
            enableSpecialEpisodes: settings.enableSpecialEpisodes,
        )
    }

    // MARK: - Listings

    func discover(_ row: SeerrDiscoverRow, page: Int) async throws -> SeerrTitlePage {
        let upcomingFrom = Self.dayFormatter.string(from: today())
        switch row {
        case .trending:
            return try await titlePage(discovery.getTrending(page: page), kind: nil)
        case .popularMovies:
            return try await titlePage(
                discovery.discoverMovies(page: page, certificationLte: movieCertificationHint()),
                kind: .movie,
            )
        case .popularShows:
            return try await titlePage(discovery.discoverTV(page: page), kind: .tv)
        case .upcomingMovies:
            return try await titlePage(
                discovery.discoverMovies(
                    page: page,
                    primaryReleaseDateGte: upcomingFrom,
                    certificationLte: movieCertificationHint(),
                ),
                kind: .movie,
            )
        case .upcomingShows:
            return try await titlePage(discovery.discoverTV(page: page, firstAirDateGte: upcomingFrom), kind: .tv)
        }
    }

    func search(query: String, page: Int) async throws -> SeerrTitlePage {
        try await titlePage(discovery.search(query: query, page: page), kind: nil)
    }

    func related(to ref: SeerrTitleRef, kind: SeerrRelatedKind, page: Int) async throws -> SeerrTitlePage {
        let response: SeerrPaginatedResponse<SeerrMedia>
        switch (ref.kind, kind) {
        case (.movie, .recommendations):
            response = try await media.getMovieRecommendations(id: ref.tmdbID, page: page)
        case (.movie, .similar):
            response = try await media.getMovieSimilar(id: ref.tmdbID, page: page)
        case (.tv, .recommendations):
            response = try await media.getTVRecommendations(id: ref.tmdbID, page: page)
        case (.tv, .similar):
            response = try await media.getTVSimilar(id: ref.tmdbID, page: page)
        }
        return titlePage(response, kind: ref.kind)
    }

    // MARK: - Titles

    func title(_ ref: SeerrTitleRef) async throws -> SeerrTitleDetail {
        let details = try await detailMedia(of: ref)
        guard let mapped = title(from: details, kind: ref.kind), mapped.ref == ref else {
            throw SeerrAPIError.requestFailed(statusCode: 404)
        }
        return SeerrTitleDetail(
            title: mapped,
            certification: Self.certification(of: ref, from: details),
            runtimeMinutes: details.runtime,
            seasonCount: details.numberOfSeasons,
            genres: (details.genres ?? []).compactMap(\.name),
            castNames: (details.credits?.cast ?? [])
                .sorted { ($0.order ?? .max) < ($1.order ?? .max) }
                .compactMap(\.name),
            tagline: details.tagline,
            seasons: Self.seasons(of: details),
        )
    }

    func certification(of ref: SeerrTitleRef) async throws -> SeerrCertification {
        let details = try await detailMedia(of: ref)
        guard details.id == ref.tmdbID else { throw SeerrAPIError.requestFailed(statusCode: 404) }
        return Self.certification(of: ref, from: details)
    }

    /// The certification Seerr's detail of a title carries: for a movie, every non-empty certification of its US
    /// releases, of every release type, and its adult flag; for a show, its US content rating.
    static func certification(of ref: SeerrTitleRef, from details: SeerrMedia) -> SeerrCertification {
        switch ref.kind {
        case .movie:
            let ratings = (details.releases?.results ?? [])
                .filter { $0.countryCode.uppercased() == "US" }
                .flatMap(\.releaseDates)
                .compactMap(\.certification)
            return SeerrCertification(ref: ref, isAdult: details.adult == true, usCertifications: ratings)
        case .tv:
            let ratings = (details.contentRatings?.results ?? [])
                .filter { $0.countryCode.uppercased() == "US" }
                .compactMap(\.rating)
            // Seerr gives shows no adult flag; one it does give still counts.
            return SeerrCertification(ref: ref, isAdult: details.adult == true, usCertifications: ratings)
        }
    }

    private func detailMedia(of ref: SeerrTitleRef) async throws -> SeerrMedia {
        switch ref.kind {
        case .movie:
            return try await media.getMovie(id: ref.tmdbID)
        case .tv:
            return try await media.getTV(id: ref.tmdbID)
        }
    }

    private static func seasons(of details: SeerrMedia) -> [SeerrTitleSeason] {
        let statuses = Dictionary(
            (details.mediaInfo?.seasons ?? []).compactMap { info in
                info.seasonNumber.map { ($0, info.status) }
            },
            uniquingKeysWith: { first, _ in first },
        )
        return (details.seasons ?? []).compactMap { season in
            guard let number = season.seasonNumber else { return nil }
            return SeerrTitleSeason(
                number: number,
                episodeCount: season.episodeCount,
                availability: statuses[number] ?? nil,
            )
        }
    }

    // MARK: - Requests

    func myRequests(page: Int) async throws -> SeerrRequestPage {
        let page = max(page, 1)
        let response = try await requests.getRequests(
            take: Self.requestPageSize,
            skip: (page - 1) * Self.requestPageSize,
            filter: "all",
            requestedBy: currentUserID,
        )
        let asks = response.results.compactMap { request -> SeerrAsk? in
            guard let tmdbID = request.media?.tmdbId,
                  let kind = Self.kind(of: request.media?.mediaType ?? request.type)
            else { return nil }
            return SeerrAsk(
                id: request.id,
                ref: SeerrTitleRef(kind: kind, tmdbID: tmdbID),
                status: request.status,
                availability: request.media?.status,
                isMine: request.requestedBy?.id == currentUserID,
            )
        }
        return SeerrRequestPage(page: page, pages: response.pageInfo.pages, asks: asks)
    }

    /// A movie is asked for as it is. A show is asked for whole: every season that is neither available nor already
    /// requested (season 0 only when Seerr's special episodes setting is on), so the parent can trim it in Seerr.
    func ask(_ request: SeerrKidRequest) async throws -> SeerrRequestReceipt {
        let ref = request.title
        let payload: SeerrKidRequestPayload
        switch ref.kind {
        case .movie:
            payload = SeerrKidRequestPayload(mediaId: ref.tmdbID, mediaType: .movie, seasons: nil)
        case .tv:
            let details = try await media.getTV(id: ref.tmdbID)
            let instance: SeerrInstance
            if let latestInstance {
                instance = latestInstance
            } else {
                instance = try await self.instance()
            }
            let seasons = SeerrMediaRequestAvailability.requestableSeasons(media: details, is4k: false)
                .compactMap(\.seasonNumber)
                .filter { $0 > 0 || instance.enableSpecialEpisodes }
                .sorted()
            guard !seasons.isEmpty else { throw SeerrCatalogError.nothingToRequest }
            payload = SeerrKidRequestPayload(mediaId: ref.tmdbID, mediaType: .tv, seasons: seasons)
        }
        let response = try await requests.createKidRequest(payload)
        return SeerrRequestReceipt(requestID: response.id, status: response.status)
    }

    func cancel(requestID: Int) async throws {
        try await requests.cancelRequest(id: requestID)
    }

    // MARK: - Artwork

    /// Through Seerr's same-origin image proxy only, so the device never contacts TMDB. `nil` while Seerr's image
    /// caching is off (the proxy then answers 404), before the instance was read, and for anything but a plain TMDB
    /// file path.
    func artworkURL(path: String, width: CGFloat?) -> URL? {
        guard latestInstance?.cacheImages == true, Self.isTMDBFilePath(path) else { return nil }
        return baseURL
            .appendingPathComponent("imageproxy/tmdb/t/p")
            .appendingPathComponent(Self.tmdbSize(for: width))
            .appendingPathComponent(String(path.dropFirst()))
    }

    static func tmdbSize(for width: CGFloat?) -> String {
        guard let width, width > 0 else { return "original" }
        let sizes = [92, 154, 185, 342, 500, 780]
        return sizes.first { CGFloat($0) >= width }.map { "w\($0)" } ?? "original"
    }

    /// "/abc123.jpg": one path component of letters, digits, dots, dashes and underscores.
    static func isTMDBFilePath(_ path: String) -> Bool {
        guard path.hasPrefix("/"), path.count > 1, !path.contains("..") else { return false }
        return path.dropFirst().allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "._-".contains($0)) }
    }

    // MARK: - Mapping

    private func titlePage(_ response: SeerrPaginatedResponse<SeerrMedia>, kind: SeerrTitleRef.Kind?) -> SeerrTitlePage {
        SeerrTitlePage(
            page: response.page,
            totalPages: response.totalPages,
            totalResults: response.totalResults,
            titles: response.results.compactMap { title(from: $0, kind: kind) },
        )
    }

    /// `nil` for a person, a collection, or a result of no known kind. `kind` is the listing's own when it lists one
    /// kind only, as Seerr may leave `mediaType` out there.
    private func title(from media: SeerrMedia, kind: SeerrTitleRef.Kind?) -> SeerrTitle? {
        let resolvedKind: SeerrTitleRef.Kind? = switch media.mediaType {
        case .movie: .movie
        case .tv: .tv
        case .person: nil
        case nil: kind
        }
        guard let resolvedKind else { return nil }
        if let kind, kind != resolvedKind { return nil }
        let date = resolvedKind == .movie ? media.releaseDate : media.firstAirDate
        return SeerrTitle(
            ref: SeerrTitleRef(kind: resolvedKind, tmdbID: media.id),
            name: media.title ?? media.name ?? "",
            overview: media.overview,
            year: date.flatMap { Int($0.prefix(4)) },
            posterPath: media.posterPath,
            backdropPath: media.backdropPath,
            isAdult: media.adult,
            availability: media.mediaInfo?.status,
            requests: (media.mediaInfo?.requests ?? []).map { request in
                SeerrTitleRequest(
                    id: request.id,
                    status: request.status,
                    isMine: request.requestedBy?.id == currentUserID,
                )
            },
        )
    }

    private static func kind(of type: SeerrMediaType?) -> SeerrTitleRef.Kind? {
        switch type {
        case .movie: .movie
        case .tv: .tv
        case .person, nil: nil
        }
    }

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
}

enum SeerrCatalogError: Error, Equatable {
    /// Every season of the show is already available or requested.
    case nothingToRequest
}
