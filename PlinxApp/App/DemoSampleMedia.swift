import Foundation

/// The sample library's one film, "Moonbound": every sample movie, episode and video plays it.
/// `scripts/release/generate_demo_media.py` builds it from drawn frames and synthesized sound effects.
enum DemoSampleMedia {
    static let durationMilliseconds = 90_000

    static var url: URL? {
        Bundle.main.url(forResource: "movie", withExtension: "mp4", subdirectory: "DemoMedia")
    }

    static var data: Data? {
        guard let url else { return nil }
        return try? Data(contentsOf: url, options: .mappedIfSafe)
    }

    static var byteCount: Int {
        data?.count ?? 0
    }

    static var isAvailable: Bool {
        byteCount > 0
    }
}

/// Bundled artwork of the sample library: original drawings, and cropped key art of the open movies in Family
/// Movies. `scripts/demo-art/generate.mjs` makes the images in `Resources/DemoMedia/Artwork`.
enum DemoArtwork {
    enum Kind: String {
        /// `thumb` is a video's landscape thumbnail, with its title drawn on it.
        case poster, backdrop, thumb, square
    }

    /// The image for `id`, or the plain sample card when the library has no drawing for it.
    static func response(_ kind: Kind, id: String) -> DemoFixtureResponse {
        guard let data = data(kind, id: id) ?? data(kind == .poster || kind == .square ? .poster : .backdrop, id: "sample") else {
            return DemoFixtureResponse(statusCode: 404, mimeType: "text/plain", data: Data())
        }
        return DemoFixtureResponse(statusCode: 200, mimeType: "image/jpeg", data: data)
    }

    /// A Plex artwork path such as `/artwork/poster/moonbound.jpg`, also as the `url` of an image transcode request.
    static func response(forPlexArtwork address: String) -> DemoFixtureResponse {
        let decoded = address.removingPercentEncoding ?? address
        guard let match = decoded.firstMatch(of: #/artwork/(poster|backdrop|thumb)/([A-Za-z0-9-]+)/#),
              let kind = Kind(rawValue: String(match.1))
        else { return response(.poster, id: "sample") }
        return response(kind, id: String(match.2))
    }

    /// A sample Youtarr asset name: `channel-<name>.jpg` or `video-<id>.jpg`.
    static func response(forYoutarrAsset name: String) -> DemoFixtureResponse {
        let stem = name.split(separator: ".").first.map(String.init) ?? name
        if stem.hasPrefix("video-") {
            return response(.thumb, id: String(stem.dropFirst("video-".count)))
        }
        return response(.square, id: stem)
    }

    /// A Seerr image proxy path ending in `poster-<TMDB id>.jpg` or `backdrop-<TMDB id>.jpg`.
    static func response(forSeerrImage path: String) -> DemoFixtureResponse {
        guard let match = path.firstMatch(of: #/(poster|backdrop)-(\d+)/#),
              let kind = Kind(rawValue: String(match.1))
        else { return response(.poster, id: "sample") }
        return response(kind, id: "seerr-\(match.2)")
    }

    private static func data(_ kind: Kind, id: String) -> Data? {
        guard let url = Bundle.main.url(
            forResource: id,
            withExtension: "jpg",
            subdirectory: "DemoMedia/Artwork/\(kind.rawValue)",
        ) else { return nil }
        return try? Data(contentsOf: url, options: .mappedIfSafe)
    }
}
