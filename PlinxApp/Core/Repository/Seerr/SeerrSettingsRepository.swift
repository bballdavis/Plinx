import Foundation

final class SeerrSettingsRepository {
    private let client: SeerrNetworkClient

    init(baseURL: URL, session: URLSession = SeerrNetworkClient.detachedSession) {
        client = SeerrNetworkClient(baseURL: baseURL, session: session)
    }

    /// On a profile's own connection (`SeerrProfileSession`).
    init(baseURL: URL, connection: SeerrConnection) {
        client = SeerrNetworkClient(baseURL: baseURL, connection: connection)
    }

    func getPublicSettings() async throws -> SeerrSettings {
        try await client.request(path: "settings/public")
    }
}
