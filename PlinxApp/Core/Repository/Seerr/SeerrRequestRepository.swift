import Foundation

final class SeerrRequestRepository {
    private let client: SeerrNetworkClient

    init(baseURL: URL, session: URLSession = SeerrNetworkClient.detachedSession) {
        client = SeerrNetworkClient(baseURL: baseURL, session: session)
    }

    /// On a profile's own connection (`SeerrProfileSession`).
    init(baseURL: URL, connection: SeerrConnection) {
        client = SeerrNetworkClient(baseURL: baseURL, connection: connection)
    }

    func createRequest(_ payload: SeerrMediaRequestPayload) async throws {
        try await client.send(path: "request", method: "POST", body: payload)
    }

    func updateRequest(id: Int, payload: SeerrMediaRequestPayload) async throws {
        try await client.send(path: "request/\(id)", method: "PUT", body: payload)
    }

    func cancelRequest(id: Int) async throws {
        try await client.send(path: "request/\(id)", method: "DELETE")
    }

    func getRequestCount() async throws -> SeerrRequestCount {
        try await client.request(path: "request/count")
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

    func retryRequest(id: Int) async throws {
        try await client.send(path: "request/\(id)/retry", method: "POST")
    }

    func updateRequestStatus(id: Int, status: SeerrMediaRequestStatus) async throws {
        let action = switch status {
        case .approved:
            "approve"
        case .declined:
            "decline"
        case .pending, .failed, .completed:
            "approve"
        }
        try await client.send(path: "request/\(id)/\(action)", method: "POST")
    }
}
