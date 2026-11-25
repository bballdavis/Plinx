import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// Liquid Glass Modifiers
// ─────────────────────────────────────────────────────────────────────────────
//
// ViewModifiers that apply the Liquid Glass visual treatment:
//   • Thin material background (frosted glass)
//   • Specular highlight (top-left white glow = "light source")
//   • Depth shadow (bottom-right dark shadow)
//   • White stroke border (edge refraction)
//   • Continuous-curve rounded rectangle
//
// ─────────────────────────────────────────────────────────────────────────────

/// Geometry and light of a glass control: the standard, compact and hero variants of Plinx glass.
public struct PlinxGlassVariant: Sendable, Equatable {
    /// Corner radius (continuous curve).
    public let cornerRadius: CGFloat
    /// Opacity of the white hairline and the specular highlight (top-left glow).
    public let highlightOpacity: CGFloat
    /// Opacity of the depth shadow (bottom-right).
    public let shadowOpacity: CGFloat
    public let highlightOffset: CGSize
    public let shadowOffset: CGSize
    public let highlightBlur: CGFloat
    public let shadowBlur: CGFloat

    public init(
        cornerRadius: CGFloat = Radius.glass,
        highlightOpacity: CGFloat = 0.45,
        shadowOpacity: CGFloat = 0.25,
        highlightOffset: CGSize = CGSize(width: -4, height: -6),
        shadowOffset: CGSize = CGSize(width: 6, height: 8),
        highlightBlur: CGFloat = 10,
        shadowBlur: CGFloat = 12
    ) {
        self.cornerRadius = cornerRadius
        self.highlightOpacity = highlightOpacity
        self.shadowOpacity = shadowOpacity
        self.highlightOffset = highlightOffset
        self.shadowOffset = shadowOffset
        self.highlightBlur = highlightBlur
        self.shadowBlur = shadowBlur
    }

    /// Default glass.
    public static let standard = Self()

    /// Smaller glass for inline elements (badges, pills).
    public static let compact = Self(
        cornerRadius: Radius.compact,
        highlightOpacity: 0.35,
        shadowOpacity: 0.2,
        highlightOffset: CGSize(width: -2, height: -3),
        shadowOffset: CGSize(width: 3, height: 4),
        highlightBlur: 6,
        shadowBlur: 8
    )

    /// Large glass for hero cards and modals.
    public static let hero = Self(
        cornerRadius: Radius.hero,
        highlightOpacity: 0.5,
        shadowOpacity: 0.3,
        highlightOffset: CGSize(width: -6, height: -8),
        shadowOffset: CGSize(width: 8, height: 12),
        highlightBlur: 16,
        shadowBlur: 20
    )
}

/// Applies the standard Liquid Glass surface treatment.
public struct LiquidGlassModifier: ViewModifier {
    private let glassStyle: PlinxGlassVariant

    public init(style: PlinxGlassVariant = .standard) {
        self.glassStyle = style
    }

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: glassStyle.cornerRadius, style: .continuous)

        content
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .background(
                shape
                    .fill(.thinMaterial)
                    .overlay(
                        shape
                            .stroke(.white.opacity(glassStyle.highlightOpacity), lineWidth: 1)
                    )
                    // Specular highlight (light source top-left)
                    .shadow(
                        color: .white.opacity(glassStyle.highlightOpacity),
                        radius: glassStyle.highlightBlur,
                        x: glassStyle.highlightOffset.width,
                        y: glassStyle.highlightOffset.height
                    )
                    // Depth shadow (bottom-right)
                    .shadow(
                        color: .black.opacity(glassStyle.shadowOpacity),
                        radius: glassStyle.shadowBlur,
                        x: glassStyle.shadowOffset.width,
                        y: glassStyle.shadowOffset.height
                    )
            )
    }
}

/// Applies glass treatment without padding — for wrapping existing padded content.
public struct LiquidGlassBackgroundModifier: ViewModifier {
    private let glassStyle: PlinxGlassVariant

    public init(style: PlinxGlassVariant = .standard) {
        self.glassStyle = style
    }

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: glassStyle.cornerRadius, style: .continuous)

        content
            .background(
                shape.fill(.thinMaterial)
                    .overlay(shape.stroke(.white.opacity(glassStyle.highlightOpacity), lineWidth: 1))
                    .shadow(
                        color: .white.opacity(glassStyle.highlightOpacity),
                        radius: glassStyle.highlightBlur,
                        x: glassStyle.highlightOffset.width,
                        y: glassStyle.highlightOffset.height
                    )
                    .shadow(
                        color: .black.opacity(glassStyle.shadowOpacity),
                        radius: glassStyle.shadowBlur,
                        x: glassStyle.shadowOffset.width,
                        y: glassStyle.shadowOffset.height
                    )
            )
            .clipShape(shape)
    }
}

// MARK: - View Extensions

public extension View {
    /// Applies Liquid Glass with padding, in the given variant (standard, compact, hero).
    func liquidGlassStyle(variant: PlinxGlassVariant = .standard) -> some View {
        modifier(LiquidGlassModifier(style: variant))
    }

    /// Applies Liquid Glass background only (no padding). Use when you manage
    /// your own padding/layout.
    func liquidGlassBackground(style: PlinxGlassVariant = .standard) -> some View {
        modifier(LiquidGlassBackgroundModifier(style: style))
    }
}
