import Foundation

final class SeerrDiscoverRepository {
    private let client: SeerrNetworkClient

    init(baseURL: URL, session: URLSession = SeerrNetworkClient.detachedSession) {
        client = SeerrNetworkClient(baseURL: baseURL, session: session)
    }

    /// On a profile's own connection (`SeerrProfileSession`).
    init(baseURL: URL, connection: SeerrConnection) {
        client = SeerrNetworkClient(baseURL: baseURL, connection: connection)
    }

    func getTrending(page: Int) async throws -> SeerrPaginatedResponse<SeerrMedia> {
        let queryItems = paginationQueryItems(page: page, primaryReleaseDateGte: nil)
        return try await client.request(path: "discover/trending", queryItems: queryItems)
    }

    /// `certificationLte` asks Seerr (and TMDB) for US certifications up to that one. It is a hint only: TMDB documents
    /// it for movies alone, and every result is still judged by the safety boundary.
    func discoverMovies(
        page: Int,
        primaryReleaseDateGte: String? = nil,
        certificationLte: String? = nil,
    ) async throws -> SeerrPaginatedResponse<SeerrMedia> {
        var queryItems = paginationQueryItems(
            page: page,
            primaryReleaseDateGte: primaryReleaseDateGte,
        )
        if let certificationLte, !certificationLte.isEmpty {
            queryItems.append(URLQueryItem(name: "certificationCountry", value: "US"))
            queryItems.append(URLQueryItem(name: "certificationLte", value: certificationLte))
        }
        return try await client.request(path: "discover/movies", queryItems: queryItems)
    }

    func discoverTV(
        page: Int,
        firstAirDateGte: String? = nil,
    ) async throws -> SeerrPaginatedResponse<SeerrMedia> {
        let queryItems = paginationQueryItems(
            page: page,
            primaryReleaseDateGte: nil,
            firstAirDateGte: firstAirDateGte,
        )
        return try await client.request(path: "discover/tv", queryItems: queryItems)
    }

    func search(query: String, page: Int) async throws -> SeerrPaginatedResponse<SeerrMedia> {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let queryItems = [
            URLQueryItem(name: "query", value: trimmedQuery),
            URLQueryItem(name: "page", value: String(page)),
        ]
        return try await client.request(path: "search", queryItems: queryItems)
    }

    private func paginationQueryItems(
        page: Int,
        primaryReleaseDateGte: String?,
        firstAirDateGte: String? = nil,
    ) -> [URLQueryItem] {
        var items = [URLQueryItem(name: "page", value: String(page))]

        if let primaryReleaseDateGte, !primaryReleaseDateGte.isEmpty {
            items.append(URLQueryItem(name: "primaryReleaseDateGte", value: primaryReleaseDateGte))
        }

        if let firstAirDateGte, !firstAirDateGte.isEmpty {
            items.append(URLQueryItem(name: "firstAirDateGte", value: firstAirDateGte))
        }

        return items
    }
}
