import Foundation

/// A kid's own requests: list, ask and cancel. Approving, declining, retrying or editing requests is not here; parents
/// do that in Seerr.
final class SeerrRequestRepository {
    private let client: SeerrNetworkClient

    /// On a Seerr connection of its own: a profile's (`SeerrProfileSession`) or the parent probe's.
    init(baseURL: URL, connection: SeerrConnection) {
        client = SeerrNetworkClient(baseURL: baseURL, connection: connection)
    }

    func cancelRequest(id: Int) async throws {
        try await client.send(path: "request/\(id)", method: "DELETE")
    }

    /// A kid's request: the title only, owned by the signed-in user.
    func createKidRequest(_ payload: SeerrKidRequestPayload) async throws -> SeerrRequestReceiptResponse {
        try await client.request(path: "request", method: "POST", body: payload)
    }

    /// `requestedBy` limits the list to one user's requests; Seerr refuses another user's unless the caller may see
    /// them.
    func getRequests(
        take: Int,
        skip: Int,
        filter: String,
        mediaType: String = "all",
        sort: String = "added",
        sortDirection: String = "desc",
        requestedBy: Int? = nil,
    ) async throws -> SeerrRequestPageResponse {
        var queryItems = [
            URLQueryItem(name: "take", value: "\(take)"),
            URLQueryItem(name: "skip", value: "\(skip)"),
            URLQueryItem(name: "filter", value: filter),
            URLQueryItem(name: "mediaType", value: mediaType),
            URLQueryItem(name: "sort", value: sort),
            URLQueryItem(name: "sortDirection", value: sortDirection),
        ]
        if let requestedBy {
            queryItems.append(URLQueryItem(name: "requestedBy", value: "\(requestedBy)"))
        }
        return try await client.request(path: "request", queryItems: queryItems)
    }
}
