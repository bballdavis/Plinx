import Foundation

struct SeerrUser: Identifiable, Hashable, Decodable {
    let id: Int
    let permissions: Int?
    let displayName: String?
    let avatar: String?
    /// 1 Plex, 2 local, 3 Jellyfin, 4 Emby.
    var userType: Int? = nil
}
