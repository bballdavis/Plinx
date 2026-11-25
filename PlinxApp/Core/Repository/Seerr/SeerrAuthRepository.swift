import Foundation

/// Seerr sign-in and session calls. Plinx signs in only as the active profile's own Seerr user (see
/// `SeerrProfileSession`): never with Seerr's API key, never with a Jellyfin password, never as a parent.
final class SeerrAuthRepository {
    private let client: SeerrNetworkClient

    init(baseURL: URL, session: URLSession = SeerrNetworkClient.detachedSession) {
        client = SeerrNetworkClient(baseURL: baseURL, session: session)
    }

    /// On a profile's own connection (`SeerrProfileSession`).
    init(baseURL: URL, connection: SeerrConnection) {
        client = SeerrNetworkClient(baseURL: baseURL, connection: connection)
    }

    func checkStatus() async throws {
        try await client.send(path: "status")
    }

    func fetchStatus() async throws -> SeerrStatus {
        try await client.request(path: "status")
    }

    func signInWithPlex(authToken: String) async throws {
        try await client.send(
            path: "auth/plex",
            method: "POST",
            body: SeerrPlexAuthRequest(authToken: authToken),
        )
    }

    func signInWithLocal(email: String, password: String) async throws {
        try await client.send(
            path: "auth/local",
            method: "POST",
            body: SeerrLocalAuthRequest(email: email, password: password),
        )
    }

    /// Seerr 3.4.0 and later: Seerr asks its Jellyfin server for a Quick Connect code.
    func initiateJellyfinQuickConnect() async throws -> SeerrQuickConnectInitiation {
        try await client.request(path: "auth/jellyfin/quickconnect/initiate", method: "POST")
    }

    /// Signs in once the code was authorized on the Jellyfin server.
    func authenticateJellyfinQuickConnect(secret: String) async throws {
        try await client.send(
            path: "auth/jellyfin/quickconnect/authenticate",
            method: "POST",
            body: SeerrQuickConnectAuthenticateRequest(secret: secret),
        )
    }

    /// Ends the session on the server. Seerr also deletes its Jellyfin device for a Jellyfin user. Sent even while the
    /// profile's connection is closing.
    func signOut() async throws {
        try await client.send(path: "auth/logout", method: "POST", whileClosing: true)
    }

    func fetchCurrentUser() async throws -> SeerrUser {
        try await client.request(path: "auth/me")
    }

    func fetchQuota(userId: Int) async throws -> SeerrUserQuota {
        try await client.request(path: "user/\(userId)/quota")
    }
}
