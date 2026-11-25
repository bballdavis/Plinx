import Foundation

/// Seerr's public settings (`GET /settings/public`, no sign-in needed).
struct SeerrSettings: Hashable, Decodable {
    let movie4kEnabled: Bool
    let series4kEnabled: Bool
    let partialRequestsEnabled: Bool
    let enableSpecialEpisodes: Bool
    let youtubeUrl: String?
    /// Seerr's image proxy answers only while this is on.
    let cacheImages: Bool?
    /// 1 Plex, 2 Jellyfin, 3 Emby, 4 not configured.
    let mediaServerType: Int?
    /// Sign-in with a Seerr local user (email and password) is enabled.
    let localLogin: Bool?
    /// Plex users who never signed in to Seerr before may sign in.
    let newPlexLogin: Bool?
}
