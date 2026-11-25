import SwiftUI
import PlinxUI

enum MediaArtworkMetrics {
    static let compactCornerRadius: CGFloat = Radius.compact
    /// The card radius: 14, or 18 on Apple TV.
    static var cornerRadius: CGFloat { Radius.card }
    static let largeDetailCornerRadius: CGFloat = 24
}

enum MediaArtworkStyle {
    case compact
    case standard
    case largeDetail

    fileprivate var cornerRadius: CGFloat {
        switch self {
        case .compact:
            MediaArtworkMetrics.compactCornerRadius
        case .standard:
            MediaArtworkMetrics.cornerRadius
        case .largeDetail:
            MediaArtworkMetrics.largeDetailCornerRadius
        }
    }
}

private struct MediaArtworkStyleModifier: ViewModifier {
    let style: MediaArtworkStyle
    let borderColor: Color

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: style.cornerRadius, style: .continuous)

        content
            .containerShape(shape)
            .clipShape(shape)
            // Clipping does not limit hit testing: a scaled-to-fill image would take taps meant for its neighbors.
            .contentShape(shape)
            .overlay {
                shape.strokeBorder(borderColor, lineWidth: 1)
            }
    }
}

extension View {
    func mediaArtworkStyle(
        _ style: MediaArtworkStyle = .standard,
        borderColor: Color = Color.primary.opacity(0.08),
    ) -> some View {
        modifier(MediaArtworkStyleModifier(style: style, borderColor: borderColor))
    }
}

/// Artwork while it loads or when an item has none: the shared card placeholder with the item's type glyph.
struct MediaArtworkPlaceholder: View {
    let mediaKind: MediaKind?

    init(mediaKind: MediaKind? = nil) {
        self.mediaKind = mediaKind
    }

    var body: some View {
        PlinxCardArtworkPlaceholder(systemImage: systemImage)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("media.placeholder.noArtwork")
    }

    private var systemImage: String {
        switch mediaKind {
        case .movie:
            "film.stack.fill"
        case .series:
            "tv.fill"
        case .season, .collection:
            "rectangle.stack.fill"
        case .episode, .clip:
            "play.rectangle.fill"
        case .playlist:
            "music.note.list"
        case .folder:
            "folder.fill"
        case .unknown, nil:
            "film.fill"
        }
    }
}

/// Artwork of an item loaded through its server's services; the placeholder when the server is not available.
struct ItemArtworkView: View {
    let services: MediaServices?
    let kind: MediaImageViewModel.ArtworkKind
    let media: MediaDisplayItem

    var body: some View {
        if let services {
            MediaImageView(viewModel: MediaImageViewModel(services: services, artworkKind: kind, media: media))
        } else {
            MediaArtworkPlaceholder(mediaKind: media.type)
        }
    }
}

struct MediaImageView: View {
    let viewModel: MediaImageViewModel

    var body: some View {
        // The content keeps its first model in `@State`. Lists keyed by position reuse a cell for another item
        // when they reorder, which would leave the previous item's artwork next to the new title.
        MediaImageContent(viewModel: viewModel)
            .id(viewModel.media.id)
    }
}

private struct MediaImageContent: View {
    @Environment(SettingsManager.self) private var settingsManager
    @State private var viewModel: MediaImageViewModel

    init(viewModel: MediaImageViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    private var spoilerProtection: SpoilerProtectionLevel {
        settingsManager.interface.spoilerProtection
    }

    private var landscapeEpisodeArtwork: LandscapeEpisodeArtwork {
        settingsManager.interface.landscapeEpisodeArtwork
    }

    private var portraitEpisodeArtwork: PortraitEpisodeArtwork {
        settingsManager.interface.portraitEpisodeArtwork
    }

    private var isSpoilerProtected: Bool {
        viewModel.hidesSpoiler(
            at: spoilerProtection,
            landscape: landscapeEpisodeArtwork,
            portrait: portraitEpisodeArtwork,
        )
    }

    var body: some View {
        Group {
            if viewModel.resource != nil {
                ArtworkResourceView(resource: viewModel.resource)
            } else {
                placeholder
            }
        }
        .overlay(alignment: .topLeading) {
            if isSpoilerProtected {
                SpoilerProtectionIndicator()
                    .padding(8)
            }
        }
        .task(id: taskID) {
            viewModel.spoilerProtection = spoilerProtection
            viewModel.landscapeEpisodeArtwork = landscapeEpisodeArtwork
            viewModel.portraitEpisodeArtwork = portraitEpisodeArtwork
            await viewModel.load()
        }
    }

    private var taskID: String {
        [
            viewModel.media.id,
            viewModel.artworkKind.rawValue,
            spoilerProtection.rawValue,
            landscapeEpisodeArtwork.rawValue,
            portraitEpisodeArtwork.rawValue,
        ].joined(separator: "-")
    }

    private var placeholder: some View {
        MediaArtworkPlaceholder(mediaKind: viewModel.media.type)
    }
}

struct SpoilerProtectionIndicator: View {
    var body: some View {
        Image(systemName: "eye.slash.fill")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.primary)
            .padding(7)
            .plinxGlass(.control(.compact), in: Circle())
            .accessibilityLabel("media.spoilerProtection.artworkHidden")
    }
}

extension View {
    /// Download badge on episode artwork; tvOS has no downloads.
    func downloadStatusOverlay(_ media: MediaDisplayItem) -> some View {
        #if os(tvOS)
            self
        #else
            overlay(alignment: .bottomTrailing) {
                DownloadStatusBadge(media: media)
            }
        #endif
    }

    /// Greys out items that cannot be played while their server is unreachable; tvOS has no offline mode.
    func offlineAvailability(of media: MediaDisplayItem) -> some View {
        #if os(tvOS)
            self
        #else
            modifier(OfflineDimmingModifier(media: media, server: media.server))
        #endif
    }
}
