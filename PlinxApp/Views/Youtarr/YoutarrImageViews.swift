import SwiftUI
import PlinxCore
import PlinxUI

/// A Youtarr thumbnail at a fixed aspect ratio, such as Video Details' 16:9 header: the card artwork, cropped to fill.
struct YoutarrThumbnailView: View {
    let rawURL: String?
    let configuration: YoutarrConfiguration
    let aspectRatio: CGFloat

    var body: some View {
        YoutarrCardArtwork(rawURL: rawURL, configuration: configuration)
            .aspectRatio(aspectRatio, contentMode: .fit)
            .clipped()
            .accessibilityHidden(true)
    }
}

/// Youtarr artwork filling a card's artwork frame (`PlinxMediaCard`): the video or channel thumbnail through the
/// family's Youtarr server only, with the card's placeholder while it loads or when there is none.
struct YoutarrCardArtwork: View {
    let rawURL: String?
    let configuration: YoutarrConfiguration
    var systemImage = "play.rectangle.fill"

    var body: some View {
        switch YoutarrAssetRequestPolicy.route(rawURL: rawURL, configuration: configuration) {
        case let .authenticated(request):
            YoutarrCardAuthenticatedImage(request: request, systemImage: systemImage)
        case .unavailable:
            PlinxCardArtworkPlaceholder(systemImage: systemImage)
        }
    }
}

private struct YoutarrCardAuthenticatedImage: View {
    let request: URLRequest
    let systemImage: String
    @StateObject private var loader = YoutarrAuthenticatedImageLoader()

    var body: some View {
        Group {
            if let image = loader.image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                PlinxCardArtworkPlaceholder(systemImage: loader.didFail ? "photo" : systemImage)
            }
        }
        .accessibilityHidden(true)
        .task(id: request.url) {
            await loader.load(request)
        }
    }
}
