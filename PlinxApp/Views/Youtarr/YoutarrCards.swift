import PlinxCore
import PlinxUI
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// Youtarr cards — the Youtarr adapters over PlinxUI's `PlinxMediaCard`
// ─────────────────────────────────────────────────────────────────────────────
//
// A video draws as a 16:9 card with its channel and length, the rating chip
// Youtarr gave it, and the shared state line (`KidRequestStatus`): Ask, Asked,
// On its way, or Video once it is downloaded. A channel draws as a square
// card. Artwork comes only from the family's Youtarr server
// (`YoutarrAssetRequestPolicy`). A tap opens the video's details, where it is
// asked for; a long press opens its quick actions.
//
// ─────────────────────────────────────────────────────────────────────────────

/// Card widths of the Youtarr rails and grids.
enum YoutarrCardMetrics {
    static func videoWidth(featured: Bool, sizeClass: UserInterfaceSizeClass?) -> CGFloat {
        #if os(tvOS)
            featured ? 420 : 360
        #else
            if featured {
                return sizeClass == .compact ? 260 : 300
            }
            return sizeClass == .compact ? 170 : 240
        #endif
    }

    static func channelWidth(sizeClass: UserInterfaceSizeClass?) -> CGFloat {
        #if os(tvOS)
            220
        #else
            sizeClass == .compact ? 120 : 150
        #endif
    }

    static var spacing: CGFloat {
        #if os(tvOS)
            32
        #else
            16
        #endif
    }

    /// The video grid's columns for a grid `availableWidth` wide (inside its padding): as many columns of at least
    /// the standard video card width as fit, each card drawn at its column's full width. A narrow phone shows one
    /// full-width card per row rather than one narrow card beside empty space. Before the grid is measured
    /// (`availableWidth` 0) it is one column of the standard width.
    static func videoGrid(availableWidth: CGFloat, sizeClass: UserInterfaceSizeClass?) -> VideoGrid {
        let minimum = videoWidth(featured: false, sizeClass: sizeClass)
        guard availableWidth > 0 else { return VideoGrid(columnCount: 1, cardWidth: minimum) }
        let columnCount = max(1, Int(((availableWidth + spacing) / (minimum + spacing)).rounded(.down)))
        let cardWidth = ((availableWidth - spacing * CGFloat(columnCount - 1)) / CGFloat(columnCount)).rounded(.down)
        return VideoGrid(columnCount: columnCount, cardWidth: cardWidth)
    }

    struct VideoGrid: Equatable {
        let columnCount: Int
        let cardWidth: CGFloat

        var columns: [GridItem] {
            Array(repeating: GridItem(.fixed(cardWidth), spacing: YoutarrCardMetrics.spacing), count: columnCount)
        }
    }
}

struct YoutarrChannelCard: View {
    let channel: YoutarrChannel
    let configuration: YoutarrConfiguration
    let width: CGFloat

    #if os(tvOS)
        @Environment(\.isFocused) private var isFocused
    #else
        private let isFocused = false
    #endif

    var body: some View {
        PlinxMediaCard(
            shape: .poster,
            width: width,
            artworkHeight: width,
            title: channel.title,
            metadata: [channelSummary],
            isFocused: isFocused
        ) {
            YoutarrCardArtwork(
                rawURL: channel.thumbnailUrl,
                configuration: configuration,
                systemImage: "person.crop.square.fill"
            )
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "\(channel.title), \(channel.videoCount) "
                + YoutarrStrings.value("youtarr.explore.videos")
        )
    }

    private var channelSummary: String {
        var components = [
            "\(channel.videoCount) \(YoutarrStrings.value("youtarr.explore.videos"))",
        ]
        if channel.downloadedCount > 0 {
            components.append(
                "\(channel.downloadedCount) "
                    + YoutarrStrings.value("youtarr.explore.downloaded")
            )
        }
        return components.joined(separator: " • ")
    }
}

struct YoutarrVideoCard: View {
    let video: YoutarrVideo
    let configuration: YoutarrConfiguration
    let width: CGFloat
    let requestState: YoutarrVideoActionState
    let selectionAction: () -> Void
    let longPressAction: () -> Void

    var body: some View {
        #if os(tvOS)
            Button(action: selectionAction) {
                YoutarrVideoCardBody(card: self)
            }
            .buttonStyle(PlinkButtonStyle())
            .focusEffectDisabled()
            .plinxQuickActionLongPress(longPressAction)
            .accessibilityIdentifier("youtarr.explore.video.\(video.youtubeId)")
        #else
            YoutarrVideoCardBody(card: self)
                .plinxMediaCardInteraction(onTap: selectionAction, onLongPress: longPressAction)
                .accessibilityAddTraits(.isButton)
                .accessibilityElement(children: .contain)
                .accessibilityAction {
                    selectionAction()
                }
                .accessibilityIdentifier("youtarr.explore.video.\(video.youtubeId)")
        #endif
    }
}

private struct YoutarrVideoCardBody: View {
    #if os(tvOS)
        @Environment(\.isFocused) private var isFocused
    #else
        private let isFocused = false
    #endif

    let card: YoutarrVideoCard

    var body: some View {
        PlinxMediaCard(
            shape: .landscape,
            width: card.width,
            title: card.video.title,
            metadata: PlinxCardMetrics.metadataLines([card.video.channelTitle, card.video.duration?.displayValue]),
            rating: card.video.rating?.displayValue,
            status: card.requestState.cardStatus,
            isFocused: isFocused
        ) {
            YoutarrCardArtwork(rawURL: card.video.thumbnailUrl, configuration: card.configuration)
        }
    }
}
