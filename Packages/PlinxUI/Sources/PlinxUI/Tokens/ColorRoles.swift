import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// ColorRoles — the color roles every Plinx screen draws with.
//
// Role names follow upstream Strimr's design system so hand-ports stay cheap;
// the values are Plinx's (docs/product/branding.md, "Design tokens"). A screen
// never declares its own color: if a role is missing, add it here and document
// it in branding.
// ─────────────────────────────────────────────────────────────────────────────

public extension ShapeStyle where Self == Color {
    // MARK: Text

    /// Titles and body copy.
    static var textPrimary: Color {
        .white
    }

    /// Onboarding and supporting copy under a title.
    static var textSupporting: Color {
        Color(white: 0.82)
    }

    /// Metadata: years, durations, ratings.
    static var textSecondary: Color {
        .white.opacity(0.65)
    }

    /// The quietest text level; still at least 4.5:1 on the shell, so kid screens get no low-contrast copy.
    static var textTertiary: Color {
        .white.opacity(0.55)
    }

    // MARK: Accent

    /// The one color of selected states: a checkmark, the current option, the active category. Follows the
    /// parent's accent choice through the root tint.
    static var selectionAccent: Color {
        .accentColor
    }

    // MARK: Surfaces and strokes

    static var surfaceSubtle: Color {
        .white.opacity(0.08)
    }

    static var surfaceRaised: Color {
        .white.opacity(0.14)
    }

    /// Opaque surface: Apple TV buttons and anything that sits behind a focus ring.
    static var surfaceSolid: Color {
        PlinxBrand.surface
    }

    static var strokeSubtle: Color {
        .white.opacity(0.18)
    }

    /// The faint outline of a card, tile or row surface on the shell: the shared card's hairline.
    static var strokeHairline: Color {
        .white.opacity(0.08)
    }

    /// Resting stroke of chrome buttons and glass controls.
    static var strokeAccent: Color {
        .accentColor.opacity(0.42)
    }

    /// Dims the page or video behind a modal, prompt or panel.
    static var overlayScrim: Color {
        .black.opacity(0.6)
    }

    /// Light dim over hero artwork, so the title and actions read on bright art.
    static var heroShade: Color {
        .black.opacity(0.2)
    }

    /// Dark pill behind status badges laid over artwork, so they stay legible on any image.
    static var badgeBackground: Color {
        .black.opacity(0.65)
    }

    // MARK: Progress

    static var progressTrack: Color {
        .white.opacity(0.30)
    }

    /// Part of a playback timeline already loaded ahead of the playhead.
    static var progressBuffered: Color {
        .white.opacity(0.55)
    }

    /// Watch progress is state, so it fills with the accent. The player timeline draws its own colors.
    static var progressFill: Color {
        .accentColor
    }

    // MARK: Status

    /// Log out, delete, remove.
    static var destructive: Color {
        .red
    }

    /// The one caution color.
    static var warning: Color {
        .orange
    }

    /// Done: saved, downloaded, connected. Never the only cue; a glyph or a word says it too.
    static var success: Color {
        .green
    }

    // MARK: Background

    /// Screen background behind every Plinx page.
    static var appBackground: Color {
        PlinxBrand.shell
    }
}
