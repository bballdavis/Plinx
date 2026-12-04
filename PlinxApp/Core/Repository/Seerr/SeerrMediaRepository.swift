import Foundation

final class SeerrMediaRepository {
    private let client: SeerrNetworkClient

    /// On a Seerr connection of its own: a profile's (`SeerrProfileSession`) or the parent probe's.
    init(baseURL: URL, connection: SeerrConnection) {
        client = SeerrNetworkClient(baseURL: baseURL, connection: connection)
    }

    func getMovie(id: Int) async throws -> SeerrMedia {
        try await client.request(path: "movie/\(id)")
    }

    func getTV(id: Int) async throws -> SeerrMedia {
        try await client.request(path: "tv/\(id)")
    }

    func getMovieRecommendations(id: Int, page: Int) async throws -> SeerrPaginatedResponse<SeerrMedia> {
        try await pagedRequest(path: "movie/\(id)/recommendations", page: page)
    }

    func getMovieSimilar(id: Int, page: Int) async throws -> SeerrPaginatedResponse<SeerrMedia> {
        try await pagedRequest(path: "movie/\(id)/similar", page: page)
    }

    func getTVRecommendations(id: Int, page: Int) async throws -> SeerrPaginatedResponse<SeerrMedia> {
        try await pagedRequest(path: "tv/\(id)/recommendations", page: page)
    }

    func getTVSimilar(id: Int, page: Int) async throws -> SeerrPaginatedResponse<SeerrMedia> {
        try await pagedRequest(path: "tv/\(id)/similar", page: page)
    }

    private func pagedRequest(path: String, page: Int) async throws -> SeerrPaginatedResponse<SeerrMedia> {
        let queryItems = [URLQueryItem(name: "page", value: String(page))]
        return try await client.request(path: path, queryItems: queryItems)
    }
}
