import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// ColorRoles — the color roles every Plinx screen draws with.
//
// Values are unchanged from the app's former Core/Views/Theme/Colors.swift and
// App/ThemeExtensions.swift. Design-system consolidation step 2 only moves them;
// step 3 gives them the Plinx values (docs/product/design-system-consolidation.md).
// ─────────────────────────────────────────────────────────────────────────────

public extension ShapeStyle where Self == Color {
    static var textPrimary: Color {
        .white
    }

    static var textSecondary: Color {
        .white.opacity(0.65)
    }

    static var textTertiary: Color {
        .white.opacity(0.45)
    }

    /// The one color of selected states: a checkmark, the current option, the active category.
    static var selectionAccent: Color {
        .accentColor
    }

    static var surfaceSubtle: Color {
        .white.opacity(0.09)
    }

    static var surfaceRaised: Color {
        .white.opacity(0.14)
    }

    static var strokeSubtle: Color {
        .white.opacity(0.18)
    }

    /// Dims the page or video behind a modal, prompt or panel.
    static var overlayScrim: Color {
        .black.opacity(0.6)
    }

    /// Dark pill behind status badges laid over artwork, so they stay legible on any image.
    static var badgeBackground: Color {
        .black.opacity(0.65)
    }

    static var progressTrack: Color {
        .white.opacity(0.25)
    }

    /// Part of a playback timeline already loaded ahead of the playhead.
    static var progressBuffered: Color {
        .white.opacity(0.55)
    }

    static var progressFill: Color {
        .white
    }

    /// Decorative accent stripe; follows the user-selected accent through the environment's tint.
    static var brandPrimary: Color {
        .accentColor
    }

    static var brandPrimaryForeground: Color {
        .white
    }

    /// Section title text: neutral light gray, never purple.
    static var brandSecondary: Color {
        Color(white: 0.82)
    }

    static var brandSecondaryForeground: Color {
        .white
    }
}

public extension Color {
    static var brandPrimary: Color {
        .accentColor
    }

    static var brandPrimaryForeground: Color {
        .white
    }

    static var brandSecondary: Color {
        Color(white: 0.82)
    }

    static var brandSecondaryForeground: Color {
        .white
    }

    /// Screen background behind every Plinx page.
    static var appBackground: Color {
        PlinxBrand.shell
    }
}
