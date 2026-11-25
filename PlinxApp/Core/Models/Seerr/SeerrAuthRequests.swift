import Foundation

struct SeerrPlexAuthRequest: Encodable {
    let authToken: String
}

struct SeerrLocalAuthRequest: Encodable {
    let email: String
    let password: String
}

struct SeerrJellyfinAuthRequest: Encodable {
    let username: String
    let password: String
}

/// Seerr's answer to `auth/jellyfin/quickconnect/initiate`: the code to authorize on Jellyfin, and the secret Seerr
/// signs in with once it is.
struct SeerrQuickConnectInitiation: Decodable {
    let code: String
    let secret: String
}

struct SeerrQuickConnectAuthenticateRequest: Encodable {
    let secret: String
}
