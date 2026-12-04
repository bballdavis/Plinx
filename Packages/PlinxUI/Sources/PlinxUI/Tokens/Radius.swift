import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// Radius — the corner radii of Plinx surfaces. Every shape is a continuous
// rounded rectangle (`style: .continuous`) unless it is a capsule or a circle.
// The frozen player header keeps its own radius
// (PlinxPlayerControlLayout.headerCornerRadius).
// ─────────────────────────────────────────────────────────────────────────────

public enum Radius {
    /// Small status marks on artwork, and the small posters of parent list rows.
    public static let badge: CGFloat = 6

    /// Compact glass, small controls and search fields.
    public static let compact: CGFloat = 12

    /// Media artwork. Apple TV's larger cards get a softer corner.
    public static var card: CGFloat {
        #if os(tvOS)
            18
        #else
            14
        #endif
    }

    /// Secondary buttons, tvOS header controls and settings action buttons.
    public static let control: CGFloat = 16

    /// tvOS settings rows, list rows, touch-remote tiles and the focus surface default.
    public static let row: CGFloat = 18

    /// Primary buttons and tvOS onboarding actions.
    public static let controlLarge: CGFloat = 20

    /// Default glass.
    public static let glass: CGFloat = 22

    /// Panels and prompts floating over video or a page, such as Up Next, the info panel and toasts.
    public static var overlay: CGFloat {
        #if os(tvOS)
            28
        #else
            24
        #endif
    }

    /// Hero glass.
    public static let hero: CGFloat = 28
}
