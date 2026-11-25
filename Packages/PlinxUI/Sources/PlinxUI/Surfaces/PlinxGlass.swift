import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// PlinxGlass — the one glass modifier of Plinx, in four roles.
//
//   .chrome(isActive:)  icon and header buttons: thin material, accent stroke,
//                       soft accent shadow (the player header's recipe)
//   .control(variant)   glass controls and floating chrome: thin material,
//                       white hairline, specular highlight and depth shadow
//   .panel              modals, toasts and panels over a page: a dark base
//                       under thin material, so dense text stays legible
//   .video              `.panel` over playing video; opaque on the Apple TV
//                       models that drop frames when glass samples video
//
// Plinx draws material glass on every OS version (no native `glassEffect`),
// so every supported device gets one look. Every role falls back to an opaque
// surface under Reduce Transparency.
// ─────────────────────────────────────────────────────────────────────────────

/// Geometry and light of a `.control` glass: the standard, compact and hero variants.
public struct PlinxGlassVariant: Sendable, Equatable {
    /// Corner radius of the variant's default shape (continuous curve).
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

    /// Smaller glass for inline elements (badges, pills, keypad keys).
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

    /// The variant's own rounded rectangle.
    public var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }
}

/// What a glass surface is for; each role has one recipe.
public enum PlinxGlassRole: Sendable, Equatable {
    /// Icon and header buttons. `isActive` strengthens the stroke, for a toggled control.
    case chrome(isActive: Bool = false)
    /// Glass controls and floating chrome.
    case control(PlinxGlassVariant = .standard)
    /// Modals, toasts and panels floating over a page.
    case panel
    /// Badges, buttons and panels drawn over playing video.
    case video
}

/// The resolved values of each role, shared by the modifier and its tests.
public enum PlinxGlassMetrics {
    /// Resting stroke of `.chrome`; the `strokeAccent` token.
    public static let chromeStrokeOpacity: Double = 0.42
    public static let chromeActiveStrokeOpacity: Double = 0.85
    public static let chromeShadowOpacity: Double = 0.14
    public static let chromeShadowRadius: CGFloat = 10
    public static let chromeShadowY: CGFloat = 6

    /// Dark base under the `.panel` and `.video` material.
    public static let panelBaseOpacity: Double = 0.5
    public static let panelHairlineOpacity: Double = 0.12
    public static let panelShadowOpacity: Double = 0.35
    public static let panelShadowRadius: CGFloat = 30
    public static let panelShadowY: CGFloat = 8

    /// The opaque fill of `.panel` and `.video` when glass is off.
    public static let opaqueOverlayOpacity: Double = 0.88
}

public extension PlinxGlassRole {
    /// Whether the role draws an opaque fill instead of material.
    func drawsOpaque(reduceTransparency: Bool, prefersOpaqueVideoOverlays: Bool) -> Bool {
        if reduceTransparency { return true }
        if case .video = self { return prefersOpaqueVideoOverlays }
        return false
    }
}

public extension View {
    /// Draws Plinx glass of the given role behind the view, in `shape`.
    func plinxGlass(_ role: PlinxGlassRole, in shape: some Shape) -> some View {
        modifier(PlinxGlassModifier(role: role, shape: shape))
    }

    /// Draws a `.control` glass behind the view in the variant's own rounded rectangle.
    func plinxGlass(_ variant: PlinxGlassVariant) -> some View {
        modifier(PlinxGlassModifier(role: .control(variant), shape: variant.shape))
    }

    /// Keeps text drawn straight on playing video, without a surface behind it, readable over bright frames.
    func videoTextShadow() -> some View {
        shadow(color: .black.opacity(0.3), radius: 4, y: 2)
    }
}

private struct PlinxGlassModifier<S: Shape>: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    let role: PlinxGlassRole
    let shape: S

    func body(content: Content) -> some View {
        content.background {
            PlinxGlassSurface(
                role: role,
                shape: shape,
                isOpaque: role.drawsOpaque(
                    reduceTransparency: reduceTransparency,
                    prefersOpaqueVideoOverlays: DeviceCapabilities.prefersOpaqueVideoOverlays
                )
            )
        }
    }
}

/// The surface itself, with the opacity decision made by the caller so tests can render either branch.
struct PlinxGlassSurface<S: Shape>: View {
    let role: PlinxGlassRole
    let shape: S
    let isOpaque: Bool

    var body: some View {
        switch role {
        case let .chrome(isActive):
            shape
                .fill(isOpaque ? AnyShapeStyle(Color.surfaceSolid) : AnyShapeStyle(.thinMaterial))
                .overlay(
                    shape.stroke(
                        Color.accentColor.opacity(
                            isActive ? PlinxGlassMetrics.chromeActiveStrokeOpacity : PlinxGlassMetrics.chromeStrokeOpacity
                        ),
                        lineWidth: 1
                    )
                )
                .shadow(
                    color: Color.accentColor.opacity(PlinxGlassMetrics.chromeShadowOpacity),
                    radius: PlinxGlassMetrics.chromeShadowRadius,
                    x: 0,
                    y: PlinxGlassMetrics.chromeShadowY
                )
        case let .control(variant):
            shape
                .fill(isOpaque ? AnyShapeStyle(Color.surfaceSolid) : AnyShapeStyle(.thinMaterial))
                .overlay(shape.stroke(.white.opacity(variant.highlightOpacity), lineWidth: 1))
                // Specular highlight (light source top-left)
                .shadow(
                    color: .white.opacity(variant.highlightOpacity),
                    radius: variant.highlightBlur,
                    x: variant.highlightOffset.width,
                    y: variant.highlightOffset.height
                )
                // Depth shadow (bottom-right)
                .shadow(
                    color: .black.opacity(variant.shadowOpacity),
                    radius: variant.shadowBlur,
                    x: variant.shadowOffset.width,
                    y: variant.shadowOffset.height
                )
        case .panel, .video:
            if isOpaque {
                shape.fill(Color.black.opacity(PlinxGlassMetrics.opaqueOverlayOpacity))
            } else {
                ZStack {
                    shape.fill(Color.black.opacity(PlinxGlassMetrics.panelBaseOpacity))
                    shape.fill(.thinMaterial)
                }
                .overlay(shape.stroke(.white.opacity(PlinxGlassMetrics.panelHairlineOpacity), lineWidth: 1))
                .shadow(
                    color: .black.opacity(PlinxGlassMetrics.panelShadowOpacity),
                    radius: PlinxGlassMetrics.panelShadowRadius,
                    y: PlinxGlassMetrics.panelShadowY
                )
            }
        }
    }
}

public enum DeviceCapabilities {
    /// Apple TV HD (AppleTV5,x) and the first Apple TV 4K (AppleTV6,x) drop frames when glass samples video.
    public static let prefersOpaqueVideoOverlays: Bool = {
        #if os(tvOS)
            var systemInfo = utsname()
            uname(&systemInfo)
            let machine = withUnsafeBytes(of: &systemInfo.machine) { buffer in
                String(decoding: buffer.prefix { $0 != 0 }, as: UTF8.self)
            }
            return machine.hasPrefix("AppleTV5,") || machine.hasPrefix("AppleTV6,")
        #else
            return false
        #endif
    }()
}
