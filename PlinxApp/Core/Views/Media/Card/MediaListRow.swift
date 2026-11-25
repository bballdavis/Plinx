import SwiftUI
import PlinxUI

struct MediaListRowMetrics {
    let posterSize: CGSize
    let wideSize: CGSize
    let summaryLineLimit: Int
    let spacing: CGFloat

    init(sizeClass: UserInterfaceSizeClass?) {
        #if os(tvOS)
            posterSize = CGSize(width: 120, height: 180)
            wideSize = CGSize(width: 240, height: 135)
            summaryLineLimit = 3
            spacing = 32
        #elseif os(macOS)
            posterSize = CGSize(width: 80, height: 120)
            wideSize = CGSize(width: 160, height: 90)
            summaryLineLimit = 3
            spacing = 16
        #else
            if sizeClass == .compact {
                posterSize = CGSize(width: 60, height: 90)
                wideSize = CGSize(width: 120, height: 68)
                summaryLineLimit = 2
                spacing = 12
            } else {
                posterSize = CGSize(width: 80, height: 120)
                wideSize = CGSize(width: 160, height: 90)
                summaryLineLimit = 3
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

    /// Fixed on tvOS so placeholders keep `scrollTo(index)` and the character column aligned.
    var rowHeight: CGFloat {
        posterSize.height + verticalPadding * 2
    }
}

/// Full-width focus effect for list rows on tvOS.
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
                        cornerRadius: MediaArtworkMetrics.compactCornerRadius + padding,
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
