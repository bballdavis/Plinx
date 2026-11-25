import Foundation

struct SeerrMediaRequestPayload: Encodable {
    let mediaId: Int
    let mediaType: SeerrMediaType
    let is4k: Bool
    let tvdbId: Int?
    let seasons: [Int]?
    let serverId: Int?
    let profileId: Int?
    let rootFolder: String?
    let tags: [Int]?
}

/// The body of a kid's request: `{ mediaId, mediaType, is4k: false, seasons }` and nothing else. It never names a user
/// (Seerr attributes the request to the signed-in user), a server, a quality profile, a folder, tags, a language
/// profile or a quota override, and never asks for 4K.
struct SeerrKidRequestPayload: Encodable, Equatable {
    let mediaId: Int
    let mediaType: SeerrMediaType
    /// Every season the show still needs; `nil` for a movie.
    let seasons: [Int]?

    var is4k: Bool {
        false
    }

    private enum CodingKeys: String, CodingKey {
        case mediaId
        case mediaType
        case is4k
        case seasons
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(mediaId, forKey: .mediaId)
        try container.encode(mediaType, forKey: .mediaType)
        try container.encode(is4k, forKey: .is4k)
        try container.encodeIfPresent(seasons, forKey: .seasons)
    }
}

/// What Seerr answers to a new request: the request it created.
struct SeerrRequestReceiptResponse: Decodable {
    let id: Int?
    let status: SeerrMediaRequestStatus?

    private enum CodingKeys: String, CodingKey {
        case id
        case status
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try? container.decodeIfPresent(Int.self, forKey: .id)
        status = try? container.decodeIfPresent(SeerrMediaRequestStatus.self, forKey: .status)
    }
}

/// `GET /status`.
struct SeerrStatus: Decodable {
    let version: String?
}
