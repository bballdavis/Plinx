import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// Metrics — the generic layout metrics shared by every screen. Rail spacing
// and card sizes that depend on the app's carousel layouts stay in the app,
// next to the rail (Core/Views/Media/MediaCarousel.swift); Live TV metrics
// live with Live TV. Corner radii are `Radius` tokens.
// ─────────────────────────────────────────────────────────────────────────────

public enum LayoutMetrics {
    /// Horizontal inset of pages; on tvOS the leading side comes from the safe area, so only the trailing one is used.
    public static var pageMargin: CGFloat {
        #if os(tvOS)
            24
        #else
            16
        #endif
    }

    #if os(tvOS)
    /// Apple TV: the one edge every page lines its content up on, in points from the screen's leading and trailing
    /// edges. It is the tvOS safe area, so a view inside the safe area needs no leading padding to stand on it, and a
    /// view that ignores the safe area (a hero, a backdrop's content) pads by this. The shell's page title and the
    /// Plinx mark, a pushed page's Back row, rail and section titles, the first card of a rail, grids, fields and a
    /// title page's column all start here; only focus rings and focus-scaled cards reach past it, and rails run on
    /// past the trailing edge.
    public static let tvContentEdgeInset: CGFloat = 80
    #endif

    /// Horizontal inset of the sections under a detail page's header; tvOS takes it from the safe area.
    public static var detailSectionMargin: CGFloat {
        #if os(tvOS)
            0
        #else
            16
        #endif
    }

    /// Gap between the chips of a row; tvOS leaves room for the focus scale of `plinxChip`.
    public static var chipSpacing: CGFloat {
        #if os(tvOS)
            16
        #else
            8
        #endif
    }

    public static var cardLabelSpacing: CGFloat {
        #if os(tvOS)
            20
        #else
            8
        #endif
    }

    /// Largest box a title logo may fill in a hero; on tvOS, small enough for the hero details to end above the rails.
    public static var heroLogoMaxSize: CGSize {
        #if os(tvOS)
            CGSize(width: 480, height: 120)
        #else
            CGSize(width: 320, height: 120)
        #endif
    }

    /// Backdrop height of an iOS detail page: 16:9 of the width so a wide iPad does not crop a 16:9 backdrop, capped so
    /// the title still shows on the first screen.
    public static func detailHeroHeight(for containerSize: CGSize) -> CGFloat {
        max(320, min(containerSize.width * 9 / 16, containerSize.height * 0.55))
    }

    /// The side insets of a side status area, such as the status column beside the content of an iPhone Duo, open or
    /// closed: a wide inset on one side and almost none on the other. Zero when there is none. A phone's camera
    /// housing insets both sides alike in landscape, so it never counts, and neither do vertical insets. Decided from
    /// the safe area alone, so folding, opening and rotating update it without identifying a device model.
    public static func sideStatusAreaInsets(_ safeArea: EdgeInsets) -> EdgeInsets {
        guard max(safeArea.leading, safeArea.trailing) >= 80,
              min(safeArea.leading, safeArea.trailing) < 20
        else { return EdgeInsets() }
        return EdgeInsets(top: 0, leading: safeArea.leading, bottom: 0, trailing: safeArea.trailing)
    }

    public static var castAvatarSize: CGFloat {
        #if os(tvOS)
            176
        #else
            96
        #endif
    }

    /// Wider than the avatar so names and characters wrap less.
    public static var castCardWidth: CGFloat {
        castAvatarSize + 24
    }

    /// Room above and below rails for the focused or hovered card to grow into.
    public static var railVerticalInset: CGFloat {
        #if os(tvOS)
            20
        #else
            0
        #endif
    }

    public static var libraryTileSpacing: CGFloat {
        #if os(tvOS)
            48
        #else
            16
        #endif
    }

    /// One tile per row on iPhone, two or three on iPad depending on the width, three on tvOS.
    public static var libraryGridColumns: [GridItem] {
        #if os(tvOS)
            Array(repeating: GridItem(.flexible(), spacing: libraryTileSpacing, alignment: .top), count: 3)
        #else
            [GridItem(.adaptive(minimum: 300, maximum: 560), spacing: libraryTileSpacing, alignment: .top)]
        #endif
    }
}

public extension EnvironmentValues {
    /// Horizontal padding of the page around a rail, which the rail scrolls under.
    @Entry var railPageMargin: CGFloat = LayoutMetrics.pageMargin
}

public extension View {
    /// Stretches a horizontal rail across the page margins to the screen edges while its first card still lines up
    /// with the page. The card clipped at the trailing edge hints that the rail scrolls. On tvOS the leading inset
    /// comes from the safe area and rails do not clip, so only the trailing side is stretched.
    func railBleed(pageMargin: CGFloat) -> some View {
        #if os(tvOS)
            padding(.trailing, -pageMargin)
        #else
            contentMargins(.leading, pageMargin, for: .scrollContent)
                .padding(.horizontal, -pageMargin)
        #endif
    }
}
