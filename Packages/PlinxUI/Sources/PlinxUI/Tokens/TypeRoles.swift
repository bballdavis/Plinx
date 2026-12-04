import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// TypeRoles — the text roles shared by every screen. iOS follows Dynamic Type;
// tvOS has no text size preference, so its sizes are fixed. Everything renders
// SF Rounded through the app's root `.fontDesign(.rounded)`. Brand moments that
// are really layout (the sign-in headline, the home lockup) stay in the app's
// PlinxBrandLayoutMetrics.
// ─────────────────────────────────────────────────────────────────────────────

public extension Font {
    static var heroTitle: Font {
        #if os(tvOS)
            .system(size: 56, weight: .bold)
        #else
            .largeTitle.bold()
        #endif
    }

    /// Title of a rail or section, such as Home's rows.
    static var sectionTitle: Font {
        #if os(tvOS)
            .system(size: 30, weight: .bold)
        #else
            .title3.bold()
        #endif
    }

    static var tileTitle: Font {
        #if os(tvOS)
            .system(size: 38, weight: .bold)
        #else
            .title2.bold()
        #endif
    }

    /// Glyph of a large touch-remote tile, such as the tabletop player's transport. The tiles have a fixed size, so
    /// their glyphs do too.
    static var tileGlyph: Font {
        .system(size: 30, weight: .bold)
    }

    /// The play and pause glyph of the touch remote, the tile a hand finds first.
    static var tileGlyphProminent: Font {
        .system(size: 44, weight: .black)
    }

    /// Glyph above a touch-remote tile's own label, such as the tabletop Unlock tile's lock: larger and lighter than a
    /// transport glyph, since the label beside it carries the weight.
    static var tileGlyphLabeled: Font {
        .system(size: 34, weight: .semibold)
    }

    /// Title of a full-width list row, such as a library item or a folder in list mode.
    static var rowTitle: Font {
        #if os(tvOS)
            .system(size: 30, weight: .semibold)
        #else
            .headline
        #endif
    }

    static var cardTitle: Font {
        #if os(tvOS)
            .system(size: 24, weight: .semibold)
        #else
            .subheadline.weight(.semibold)
        #endif
    }

    static var cardMetadata: Font {
        #if os(tvOS)
            .system(size: 20, weight: .regular)
        #else
            .caption
        #endif
    }

    static var bodyText: Font {
        #if os(tvOS)
            .system(size: 26, weight: .regular)
        #else
            .body
        #endif
    }

    static var facts: Font {
        #if os(tvOS)
            .system(size: 24, weight: .regular)
        #else
            .subheadline
        #endif
    }

    static var eyebrow: Font {
        #if os(tvOS)
            .system(size: 18, weight: .semibold)
        #else
            .caption2.weight(.semibold)
        #endif
    }

    static var badge: Font {
        #if os(tvOS)
            .system(size: 18, weight: .bold)
        #else
            .caption2.weight(.bold)
        #endif
    }

    /// Label of a primary button, the one main action of a screen.
    static var buttonLabel: Font {
        #if os(tvOS)
            .system(size: 28, weight: .bold)
        #else
            .title3.bold()
        #endif
    }

    /// Label of an action under a title's Play button (`PlinxActionLabel`), which can wrap to two lines.
    static var actionLabel: Font {
        #if os(tvOS)
            .system(size: 22, weight: .semibold)
        #else
            .caption.weight(.semibold)
        #endif
    }

    /// Glyph above an action's label (`PlinxActionLabel`).
    static var actionGlyph: Font {
        #if os(tvOS)
            .system(size: 32, weight: .semibold)
        #else
            .title3.weight(.semibold)
        #endif
    }

    /// Label of a secondary or destructive button.
    static var secondaryButtonLabel: Font {
        #if os(tvOS)
            .system(size: 24, weight: .bold)
        #else
            .headline
        #endif
    }
}

public extension View {
    func eyebrowStyle() -> some View {
        #if os(tvOS)
            font(.eyebrow).tracking(1.2).textCase(.uppercase)
        #else
            font(.eyebrow).tracking(1).textCase(.uppercase)
        #endif
    }
}
