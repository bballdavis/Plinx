import PlinxUI
import SwiftUI
import UIKit

// ─────────────────────────────────────────────────────────────────────────────
// Seerr artwork — posters and backdrops through Seerr's image proxy only
// ─────────────────────────────────────────────────────────────────────────────
//
// Artwork URLs come only from `SeerrCatalogService.artworkURL(path:width:)`,
// which builds them on the family's Seerr server (`/imageproxy/tmdb/...`) and
// returns `nil` while Seerr's image caching is off. The device never contacts
// TMDB. Without a URL, or when the proxy fails, the card draws a plain title
// tile (`PlinxCardTitleTile`).
//
// The loader has its own ephemeral session: no cookies (the proxy needs no
// sign-in and the profile's Seerr cookie never rides along), no disk cache, and
// no redirect to another origin. Only image responses up to a few megabytes
// are drawn.
//
// ─────────────────────────────────────────────────────────────────────────────

/// Loads Seerr proxy artwork, with a small in-memory cache shared by every card.
@MainActor
final class SeerrArtworkLoader: ObservableObject {
    enum Phase: Equatable {
        case loading
        case loaded
        case failed
    }

    @Published private(set) var image: UIImage?
    @Published private(set) var phase: Phase = .loading

    static let maximumBytes = 8 * 1024 * 1024

    private static let cache: NSCache<NSURL, UIImage> = {
        let cache = NSCache<NSURL, UIImage>()
        cache.countLimit = 300
        return cache
    }()

    static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.timeoutIntervalForRequest = 20
        return URLSession(configuration: configuration, delegate: SeerrSameOriginRedirects(), delegateQueue: nil)
    }()

    /// Only Seerr's image proxy: anything else is refused before a request is made.
    static func isProxyURL(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https", url.host != nil else {
            return false
        }
        return url.path.contains("/imageproxy/")
    }

    func load(_ url: URL) async {
        if let cached = Self.cache.object(forKey: url as NSURL) {
            image = cached
            phase = .loaded
            return
        }
        guard Self.isProxyURL(url) else {
            phase = .failed
            return
        }
        image = nil
        phase = .loading
        do {
            var request = URLRequest(url: url)
            request.setValue("image/*", forHTTPHeaderField: "Accept")
            let (data, response) = try await Self.session.data(for: request)
            try Task.checkCancellation()
            guard let http = response as? HTTPURLResponse, (200 ..< 300).contains(http.statusCode),
                  http.mimeType?.lowercased().hasPrefix("image/") == true,
                  data.count <= Self.maximumBytes,
                  let decoded = UIImage(data: data)
            else {
                phase = .failed
                return
            }
            Self.cache.setObject(decoded, forKey: url as NSURL)
            image = decoded
            phase = .loaded
        } catch {
            if !error.isCancellation {
                phase = .failed
            }
        }
    }
}

/// What Seerr artwork draws while it has no image: a plain title tile when there is none to load (no URL, because image
/// caching is off, or the proxy failed), a quiet placeholder, or nothing at all.
enum SeerrArtworkStandIn: Equatable {
    case titleTile
    case placeholder
    case nothing

    /// - Parameters:
    ///   - hasFailed: Whether there is no image to wait for: no URL, or the proxy failed. Otherwise it is loading.
    ///   - showsTitleTile: Whether a title with no image shows its name on a tile; a backdrop has none.
    ///   - showsPlaceholder: Whether a placeholder stands in while the image loads, and for an image that never comes
    ///     when there is no title tile.
    static func resolve(hasFailed: Bool, showsTitleTile: Bool, showsPlaceholder: Bool) -> Self {
        if hasFailed, showsTitleTile {
            return .titleTile
        }
        return showsPlaceholder ? .placeholder : .nothing
    }
}

/// A Seerr title's artwork filling its frame: the proxy image, a placeholder while it loads, and the plain title tile
/// when there is no URL (image caching off) or the proxy fails. A backdrop behind a page passes
/// `showsTitleTile: false, showsPlaceholder: false`: it draws nothing until its image has loaded, then fades it in, so
/// the page's own background shows meanwhile and when there is no image.
struct SeerrArtworkImage: View {
    let url: URL?
    let title: String
    var systemImage = "film.fill"
    /// A backdrop has no title tile: it stays a quiet placeholder.
    var showsTitleTile = true
    /// Whether a placeholder stands in until the image loads; without one, nothing is drawn but the loaded image.
    var showsPlaceholder = true

    var body: some View {
        if let url {
            SeerrLoadedArtwork(
                url: url,
                title: title,
                systemImage: systemImage,
                showsTitleTile: showsTitleTile,
                showsPlaceholder: showsPlaceholder
            )
        } else {
            SeerrArtworkStandInView(
                standIn: .resolve(hasFailed: true, showsTitleTile: showsTitleTile, showsPlaceholder: showsPlaceholder),
                title: title,
                systemImage: systemImage
            )
        }
    }
}

private struct SeerrLoadedArtwork: View {
    let url: URL
    let title: String
    let systemImage: String
    let showsTitleTile: Bool
    let showsPlaceholder: Bool
    @StateObject private var loader = SeerrArtworkLoader()

    var body: some View {
        // A container rather than a group, so the load still starts when nothing stands in for the image.
        ZStack {
            if let image = loader.image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .accessibilityHidden(true)
            } else {
                SeerrArtworkStandInView(
                    standIn: .resolve(
                        hasFailed: loader.phase == .failed,
                        showsTitleTile: showsTitleTile,
                        showsPlaceholder: showsPlaceholder
                    ),
                    title: title,
                    systemImage: systemImage
                )
            }
        }
        // With nothing standing in for it, the image fades in rather than appearing at once.
        .animation(showsPlaceholder ? nil : Motion.crossfade, value: loader.phase)
        .task(id: url) {
            await loader.load(url)
        }
    }
}

private struct SeerrArtworkStandInView: View {
    let standIn: SeerrArtworkStandIn
    let title: String
    let systemImage: String

    var body: some View {
        switch standIn {
        case .titleTile:
            PlinxCardTitleTile(title: title)
        case .placeholder:
            PlinxCardArtworkPlaceholder(systemImage: systemImage)
        case .nothing:
            Color.clear
        }
    }
}
