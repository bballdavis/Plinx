import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// PlinxCardFocus — the one card focus of Plinx on Apple TV: a 4-point accent
// ring just outside the artwork, an accent glow and a 1.08 scale. Labels under
// the card are never dimmed. Reduce Motion keeps the ring and drops the scale.
// ─────────────────────────────────────────────────────────────────────────────

public enum PlinxCardFocus {
    public static let focusedScale: CGFloat = 1.08
    public static let ringWidth: CGFloat = 4

    /// The scale a card draws at.
    public static func resolvedScale(isFocused: Bool, reduceMotion: Bool, focusedScale: CGFloat = focusedScale) -> CGFloat {
        isFocused && !reduceMotion ? focusedScale : 1
    }

    /// How far the ring's path sits outside the artwork edge. The ring is stroked on a path pushed out by half its
    /// width, so its inner edge lies exactly on the artwork edge and the whole thumbnail stays visible.
    public static func ringOutset(lineWidth: CGFloat = ringWidth) -> CGFloat {
        lineWidth / 2
    }

    /// Vertical offset that keeps a label under a scaled card clear of it.
    public static func labelOffset(cardHeight: CGFloat, isFocused: Bool, reduceMotion: Bool) -> CGFloat {
        (resolvedScale(isFocused: isFocused, reduceMotion: reduceMotion) - 1) * cardHeight / 2
    }
}

/// Keeps the focus ring attached to the scaled artwork edge.
///
/// The ring is expanded by half its width before the combined artwork and ring are scaled. That leaves the full
/// thumbnail unobscured and prevents the inset border that appears when a ring is applied after `scaleEffect`.
public struct PlinxCardFocusModifier: ViewModifier {
    public let isFocused: Bool
    public let cornerRadius: CGFloat
    public let focusedScale: CGFloat
    public let lineWidth: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(isFocused: Bool, cornerRadius: CGFloat, focusedScale: CGFloat, lineWidth: CGFloat) {
        self.isFocused = isFocused
        self.cornerRadius = cornerRadius
        self.focusedScale = focusedScale
        self.lineWidth = lineWidth
    }

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        content
            .overlay {
                shape
                    .stroke(isFocused ? Color.accentColor : .clear, lineWidth: lineWidth)
                    .padding(-PlinxCardFocus.ringOutset(lineWidth: lineWidth))
            }
            .shadow(
                color: isFocused ? Color.accentColor.opacity(0.58) : .clear,
                radius: isFocused ? 10 : 0
            )
            .shadow(
                color: isFocused ? Color.accentColor.opacity(0.22) : .clear,
                radius: isFocused ? 18 : 0
            )
            .scaleEffect(PlinxCardFocus.resolvedScale(
                isFocused: isFocused,
                reduceMotion: reduceMotion,
                focusedScale: focusedScale
            ))
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: isFocused)
    }
}

public extension View {
    /// The Apple TV card focus, applied to the artwork only. `cornerRadius` is the artwork's own radius.
    func plinxCardFocus(
        isFocused: Bool,
        cornerRadius: CGFloat = Radius.card,
        focusedScale: CGFloat = PlinxCardFocus.focusedScale,
        lineWidth: CGFloat = PlinxCardFocus.ringWidth
    ) -> some View {
        modifier(PlinxCardFocusModifier(
            isFocused: isFocused,
            cornerRadius: cornerRadius,
            focusedScale: focusedScale,
            lineWidth: lineWidth
        ))
    }
}

/// A whole button drawn as a card: the card focus on Apple TV, and a slight press everywhere.
public struct PlinxCardButtonStyle: ButtonStyle {
    public var cornerRadius: CGFloat

    public init(cornerRadius: CGFloat = Radius.card) {
        self.cornerRadius = cornerRadius
    }

    public func makeBody(configuration: Configuration) -> some View {
        CardButton(configuration: configuration, cornerRadius: cornerRadius)
    }

    private struct CardButton: View {
        #if os(tvOS)
            @Environment(\.isFocused) private var isFocused
        #else
            private let isFocused = false
        #endif
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        let configuration: Configuration
        let cornerRadius: CGFloat

        var body: some View {
            configuration.label
                .plinxCardFocus(isFocused: isFocused, cornerRadius: cornerRadius)
                .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
                .animation(Motion.animation(Motion.press, reduceMotion: reduceMotion), value: configuration.isPressed)
        }
    }
}

public extension ButtonStyle where Self == PlinxCardButtonStyle {
    /// A whole button drawn as a card, with the Plinx card focus.
    static func plinxCard(cornerRadius: CGFloat = Radius.card) -> PlinxCardButtonStyle {
        PlinxCardButtonStyle(cornerRadius: cornerRadius)
    }
}
