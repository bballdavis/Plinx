import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// IconSize — the point sizes of SF Symbol glyphs drawn on their own, by role.
// A glyph beside text in a Label takes the text's type role instead. Use one
// with its weight: `.font(.system(size: IconSize.prompt, weight: .bold))`.
// The frozen player chrome keeps its own glyph sizes
// (PlinxPlayerControlLayout, PlinxPlayerControlButtonsTV).
// ─────────────────────────────────────────────────────────────────────────────

public enum IconSize {
    /// The glyph on `PlinxStateView`'s circle.
    public static var state: CGFloat {
        #if os(tvOS)
            88
        #else
            64
        #endif
    }

    /// A page's notice that a title can't be shown, such as the blocked title page's lock.
    public static let notice: CGFloat = 56

    /// The glyph above a short prompt, such as Search's.
    public static let prompt: CGFloat = 48

    /// A list row's trailing action glyph, such as the play glyph at the end of a Downloads list row.
    public static let rowAction: CGFloat = 40

    /// A glyph standing in for missing details, such as File Information's. Missing artwork takes the card's
    /// `PlinxCardArtworkPlaceholder`, which sizes its glyph from the artwork.
    public static let placeholder: CGFloat = 36

    /// The glyph on a text tile, such as a folder tile's.
    public static var tile: CGFloat {
        #if os(tvOS)
            40
        #else
            24
        #endif
    }

    /// A glyph alone in a control, such as the play glyph in the Apple TV title page's Play or the delete key of the
    /// Apple TV profile PIN pad.
    public static let control: CGFloat = 24

    /// A glyph in a small badge: the touch lock's badge on iPhone and iPad, a profile's badge on Apple TV.
    public static var badge: CGFloat {
        #if os(tvOS)
            16
        #else
            13
        #endif
    }

    /// A glyph beside a fact, such as a rating's source on the Apple TV hero.
    public static let fact: CGFloat = 12
}
