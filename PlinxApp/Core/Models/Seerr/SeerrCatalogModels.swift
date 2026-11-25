import Foundation

// The values `SeerrCatalogService` hands out. They carry only what a kid screen may show: no trailer, no outside link,
// no person or collection, and never the name of whoever else asked for a title.

/// A movie or a show on the family's Seerr server, by its TMDB ID. There is no person or collection case.
struct SeerrTitleRef: Hashable, Codable, Sendable {
    enum Kind: String, Hashable, Codable, Sendable {
        case movie
        case tv
    }

    let kind: Kind
    let tmdbID: Int

    static func movie(_ tmdbID: Int) -> SeerrTitleRef {
        SeerrTitleRef(kind: .movie, tmdbID: tmdbID)
    }

    static func tv(_ tmdbID: Int) -> SeerrTitleRef {
        SeerrTitleRef(kind: .tv, tmdbID: tmdbID)
    }
}

/// The Seerr rows Discover can show.
enum SeerrDiscoverRow: String, CaseIterable, Hashable, Sendable {
    case trending
    case popularMovies
    case popularShows
    case upcomingMovies
    case upcomingShows
}

/// What a title page's "More like this" row is built from.
enum SeerrRelatedKind: String, Hashable, Sendable {
    case recommendations
    case similar
}

/// One request for a title, without who made it: kid screens never show another family member's name.
struct SeerrTitleRequest: Identifiable, Hashable, Sendable {
    let id: Int
    let status: SeerrMediaRequestStatus?
    /// Made by the signed-in Seerr user (the active profile's own user).
    let isMine: Bool
}

/// A movie or show from a Seerr listing.
struct SeerrTitle: Identifiable, Hashable, Sendable {
    let ref: SeerrTitleRef
    let name: String
    let overview: String?
    let year: Int?
    /// TMDB artwork paths. They are drawn only through Seerr's same-origin image proxy
    /// (`SeerrCatalogService.artworkURL(path:width:)`), never from TMDB.
    let posterPath: String?
    let backdropPath: String?
    /// TMDB's adult flag as the listing gives it. Seerr gives shows none.
    let isAdult: Bool?
    /// What Seerr knows of the title on the family's media server.
    let availability: SeerrMediaStatus?
    let requests: [SeerrTitleRequest]

    var id: SeerrTitleRef {
        ref
    }
}

/// A page of a Seerr listing.
struct SeerrTitlePage: Hashable, Sendable {
    let page: Int
    let totalPages: Int
    /// Seerr's count before filtering. The safe wrapper drops it: it counts blocked titles too.
    let totalResults: Int?
    let titles: [SeerrTitle]

    var hasMore: Bool {
        page < totalPages
    }
}

/// A show's season, as far as a request needs it.
struct SeerrTitleSeason: Hashable, Sendable {
    let number: Int
    let episodeCount: Int?
    let availability: SeerrMediaStatus?
}

/// A title page: the title, the certification that let it through and the facts the page shows. Cast are names only:
/// there are no person pages.
struct SeerrTitleDetail: Hashable, Sendable {
    let title: SeerrTitle
    let certification: SeerrCertification
    let runtimeMinutes: Int?
    let seasonCount: Int?
    let genres: [String]
    let castNames: [String]
    let tagline: String?
    /// Empty for a movie.
    let seasons: [SeerrTitleSeason]
}

/// A title's US certifications and TMDB adult flag, as Seerr's detail endpoints give them. Rating text only, no title:
/// `SeerrCertificationStore` keeps these, and `ContentSafetyGate` judges them under the current policy.
struct SeerrCertification: Hashable, Codable, Sendable {
    let ref: SeerrTitleRef
    /// TMDB's adult flag. Seerr gives shows none, so a show is judged on its US content rating alone.
    let isAdult: Bool
    /// Every non-empty US certification: for a movie, across all its release types; for a show, its US content
    /// rating. Empty when Seerr knows none.
    let usCertifications: [String]

    init(ref: SeerrTitleRef, isAdult: Bool, usCertifications: [String]) {
        self.ref = ref
        self.isAdult = isAdult
        var seen = Set<String>()
        self.usCertifications = usCertifications
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
    }
}

/// Seerr's media server, from its public settings.
enum SeerrMediaServerType: Hashable, Sendable {
    case plex
    case jellyfin
    case emby
    case notConfigured
    case unknown(Int?)

    init(rawValue: Int?) {
        switch rawValue {
        case 1: self = .plex
        case 2: self = .jellyfin
        case 3: self = .emby
        case 4: self = .notConfigured
        default: self = .unknown(rawValue)
        }
    }
}

/// The family's Seerr server: version and the settings Plinx depends on. No titles.
struct SeerrInstance: Hashable, Sendable {
    /// Seerr 3.4.0 added Jellyfin Quick Connect and recent security fixes; older servers are not supported.
    static let minimumVersion = SeerrVersion(major: 3, minor: 4, patch: 0)

    let version: String?
    let mediaServerType: SeerrMediaServerType
    /// Seerr's image proxy answers only while "cache images" is on. Without it, cards draw plain tiles.
    let cacheImages: Bool
    let localLogin: Bool
    let newPlexLogin: Bool
    let partialRequestsEnabled: Bool
    let enableSpecialEpisodes: Bool

    var isSupportedVersion: Bool {
        guard let parsed = version.flatMap(SeerrVersion.init(parsing:)) else { return false }
        return parsed >= Self.minimumVersion
    }
}

/// A Seerr release number. Anything that does not start with `major.minor` is not a version Plinx can check, and so is
/// not supported.
struct SeerrVersion: Comparable, Hashable, Sendable {
    let major: Int
    let minor: Int
    let patch: Int

    init(major: Int, minor: Int, patch: Int) {
        self.major = major
        self.minor = minor
        self.patch = patch
    }

    init?(parsing text: String) {
        var value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.lowercased().hasPrefix("v") {
            value.removeFirst()
        }
        let core = value.prefix { $0.isNumber || $0 == "." }
        let parts = core.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
        guard parts.count >= 2, let major = parts[0], let minor = parts[1] else { return nil }
        let patch = parts.count > 2 ? parts[2] : 0
        guard let patch else { return nil }
        self.init(major: major, minor: minor, patch: patch)
    }

    static func < (lhs: SeerrVersion, rhs: SeerrVersion) -> Bool {
        (lhs.major, lhs.minor, lhs.patch) < (rhs.major, rhs.minor, rhs.patch)
    }
}

/// One of the signed-in user's own requests.
struct SeerrAsk: Identifiable, Hashable, Sendable {
    let id: Int
    let ref: SeerrTitleRef
    let status: SeerrMediaRequestStatus?
    /// What Seerr knows of the title on the family's media server.
    let availability: SeerrMediaStatus?
    /// Made by the signed-in user. The safe wrapper drops every other request.
    let isMine: Bool
}

struct SeerrRequestPage: Hashable, Sendable {
    let page: Int
    let pages: Int
    let asks: [SeerrAsk]
}

/// What a kid can ask for: a title, nothing else. There is no user, 4K, server, profile, folder, tag or quota field, so
/// none can be sent. A show is asked for whole; a parent trims it in Seerr.
struct SeerrKidRequest: Equatable, Sendable {
    let title: SeerrTitleRef
}

/// What Seerr answered to a request.
struct SeerrRequestReceipt: Hashable, Sendable {
    let requestID: Int?
    let status: SeerrMediaRequestStatus?
}
