import SwiftUI

/// Visual constants for Plinx's restrained selected and focused surfaces.
public struct PlinxFocusSurfaceStyle: Sendable, Equatable {
    public let selectionOpacity: Double
    public let focusRingOpacity: Double
    public let focusedScale: CGFloat
    public let focusedShadowRadius: CGFloat
    public let cornerRadius: CGFloat
    public let focusedFillOpacity: Double?

    public init(
        selectionOpacity: Double = 0.72,
        focusRingOpacity: Double = 0.98,
        focusedScale: CGFloat = 1.035,
        focusedShadowRadius: CGFloat = 18,
        cornerRadius: CGFloat = 18,
        focusedFillOpacity: Double? = nil
    ) {
        self.selectionOpacity = selectionOpacity
        self.focusRingOpacity = focusRingOpacity
        self.focusedScale = focusedScale
        self.focusedShadowRadius = focusedShadowRadius
        self.cornerRadius = cornerRadius
        self.focusedFillOpacity = focusedFillOpacity
    }

    /// The calm premium default: persistent selection, with a brighter live-focus cue.
    public static let calmPremium = Self()

    /// Apple TV buttons: the calm default with a light accent fill, so a focused plate reads as lit. `PlinxButtonStyle`
    /// draws its glass roles and chips with it, and so does a control that must draw its own button body.
    public static func tvButton(cornerRadius: CGFloat) -> Self {
        Self(cornerRadius: cornerRadius, focusedFillOpacity: 0.12)
    }

    /// The stable Settings focus treatment: no scale, a quieter glow and an accent fill, so tvOS never applies its
    /// own bright focus plate while each control keeps its native geometry.
    public static func tvSettings(cornerRadius: CGFloat) -> Self {
        Self(
            selectionOpacity: 0.72,
            focusRingOpacity: 0.98,
            focusedScale: 1,
            focusedShadowRadius: 10,
            cornerRadius: cornerRadius,
            focusedFillOpacity: 0.14
        )
    }

    /// Resolves motion without changing the focused fill or ring cue.
    public func resolvedScale(isFocused: Bool, reduceMotion: Bool) -> CGFloat {
        isFocused && !reduceMotion ? focusedScale : 1
    }
}

/// Separates persistent selection from transient platform focus.
public struct PlinxFocusSurfaceModifier: ViewModifier {
    public let isSelected: Bool
    public let isFocused: Bool
    public let style: PlinxFocusSurfaceStyle

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        isSelected: Bool,
        isFocused: Bool,
        style: PlinxFocusSurfaceStyle = .calmPremium
    ) {
        self.isSelected = isSelected
        self.isFocused = isFocused
        self.style = style
    }

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: style.cornerRadius, style: .continuous)
        let focusScale = style.resolvedScale(
            isFocused: isFocused,
            reduceMotion: reduceMotion
        )

        content
            .background {
                if isFocused, let focusedFillOpacity = style.focusedFillOpacity {
                    shape.fill(Color.accentColor.opacity(focusedFillOpacity))
                }
            }
            .overlay {
                shape.stroke(
                    PlinxBrand.gradient,
                    lineWidth: isFocused ? 3 : (isSelected ? 2 : 0)
                )
                .opacity(isFocused ? style.focusRingOpacity : style.selectionOpacity)
            }
            .shadow(
                color: isFocused ? PlinxBrand.lime.opacity(0.30) : .clear,
                radius: isFocused ? style.focusedShadowRadius : 0
            )
            .scaleEffect(focusScale)
            .animation(
                reduceMotion ? nil : .easeOut(duration: 0.18),
                value: isFocused
            )
    }
}

public extension View {
    /// Applies Plinx's calm focus treatment without conflating selection and focus.
    func plinxFocusSurface(
        isSelected: Bool,
        isFocused: Bool,
        style: PlinxFocusSurfaceStyle = .calmPremium
    ) -> some View {
        modifier(PlinxFocusSurfaceModifier(
            isSelected: isSelected,
            isFocused: isFocused,
            style: style
        ))
    }
}
