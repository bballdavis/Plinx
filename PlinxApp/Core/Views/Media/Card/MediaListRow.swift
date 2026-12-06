import SwiftUI
import PlinxUI

/// Geometry of a full-width media list row, such as a playlist entry: a 16:9 thumbnail beside the title and its
/// facts. The text uses the card's line spacing and the type and color roles; the thumbnail is smaller than a card,
/// so it takes the compact radius and tighter insets.
struct MediaListRowMetrics {
    /// Size of the row's 16:9 thumbnail.
    let thumbnailSize: CGSize
    /// Gap between the position, the thumbnail and the text.
    let spacing: CGFloat

    init(sizeClass: UserInterfaceSizeClass?) {
        #if os(tvOS)
            thumbnailSize = CGSize(width: 240, height: 135)
            spacing = 32
        #else
            if sizeClass == .compact {
                thumbnailSize = CGSize(width: 120, height: 68)
                spacing = 12
            } else {
                thumbnailSize = CGSize(width: 160, height: 90)
                spacing = 16
            }
        #endif
    }

    var verticalPadding: CGFloat {
        #if os(tvOS)
            16
        #else
            10
        #endif
    }

    /// Corner radius of the thumbnail.
    static let thumbnailCornerRadius = Radius.compact

    /// Inset of the progress capsule from the thumbnail's sides and bottom edge.
    static let progressInset: CGFloat = 6

    /// Height of the rating source's mark on the metadata line, about its cap height.
    static var ratingIconHeight: CGFloat {
        #if os(tvOS)
            20
        #else
            12
        #endif
    }

    /// Gap between the title and each facts line, as on a card.
    static let lineSpacing = PlinxCardMetrics.lineSpacing
}

/// Full-width focus effect for list rows on tvOS: a `surfaceRaised` plate whose corners follow the thumbnail's.
struct MediaListRowHighlight: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let isFocused: Bool

    private let padding: CGFloat = 16

    func body(content: Content) -> some View {
        #if os(tvOS)
            content
                .padding(.horizontal, padding)
                .background(
                    RoundedRectangle(
                        cornerRadius: MediaListRowMetrics.thumbnailCornerRadius + padding,
                        style: .continuous,
                    )
                    .fill(isFocused ? Color.surfaceRaised : Color.clear),
                )
                .animation(Motion.focus, value: isFocused)
                .scaleEffect(isFocused && !reduceMotion ? 1.02 : 1)
                .animation(Motion.animation(Motion.focusScale, reduceMotion: reduceMotion), value: isFocused)
        #else
            content
        #endif
    }
}
