import Foundation

final class SeerrSettingsRepository {
    private let client: SeerrNetworkClient

    /// On a Seerr connection of its own: a profile's (`SeerrProfileSession`) or the parent probe's.
    init(baseURL: URL, connection: SeerrConnection) {
        client = SeerrNetworkClient(baseURL: baseURL, connection: connection)
    }

    func getPublicSettings() async throws -> SeerrSettings {
        try await client.request(path: "settings/public")
    }
}
