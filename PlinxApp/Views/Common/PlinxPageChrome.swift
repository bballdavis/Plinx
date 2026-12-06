import SwiftUI
import PlinxUI

// Apple TV page bands, content scroll view and grid, the title pages' shared
// layout and backdrop, and the onboarding chrome row on iPhone and iPad. The
// title artwork's placement and fade (`PlinxTVTitleArtworkFrame`) live with
// Home's hero backdrop in PlinxTVBrowseHero.swift. Every other iPhone and iPad
// page header is PlinxUI's `PlinxPageHeader`, whose `PageHeaderMetrics` the
// onboarding row follows for its top and bottom insets.

enum PlinxPageHeaderMetrics {
    #if os(tvOS)
    static let horizontalPadding: CGFloat = 42
    static let topPadding: CGFloat = 26
    static let bottomPadding: CGFloat = 20
    #else
    /// Onboarding keeps its wider brand-layout inset (sign-in, server and profile choice).
    static let horizontalPadding: CGFloat = 20
    static let topPadding: CGFloat = PageHeaderMetrics.topPadding
    static let bottomPadding: CGFloat = PageHeaderMetrics.bottomPadding
    #endif
}

/// Side margin of the Home, Library and Search tabs' content: on iPhone and
/// iPad the page header's own inset, so the header and the content below it
/// line up; Apple TV keeps its 20 points.
enum PlinxRootContentMetrics {
    static var horizontalMargin: CGFloat {
        #if os(tvOS)
        20
        #else
        PageHeaderMetrics.horizontalPadding
        #endif
    }
}

#if os(tvOS)
/// Layout of an Apple TV pushed page (a page opened from a card or a See all): its band, then its content. Both stand
/// on the content edge, `LayoutMetrics.tvContentEdgeInset`.
enum PlinxTVPageMetrics {
    /// Gap between the band's Back button and the page title.
    static let bandSpacing: CGFloat = 24
    /// Gap between the band's top (the shell header's band, or a sheet's top) and its Back button, and below it.
    static let bandVerticalPadding: CGFloat = 16
    /// Gap between the blocks of a page's content, such as a line of facts and the grid under it.
    static let contentSpacing: CGFloat = 24
    /// Room under a page's last row, so the focused card at the bottom never touches the screen's safe edge.
    static let contentBottomInset: CGFloat = 48
}

/// Whether a pushed page's content, arriving after the page appeared, may take the focus from the page's Back button.
///
/// A pushed page focuses its first item when it appears, or Back while its content loads and when it has none. Its
/// first content may then move the focus from Back to the first item only while Back still holds the focus, no item
/// of the content has had it yet, and the content arrives within `handOffWindow` of the page appearing. Content that
/// arrives later leaves the focus on Back, so a child already acting on Back (a Select to leave) never lands on a
/// title instead: arriving content never steals focus the child may be using.
struct PlinxTVPageFirstFocus {
    /// How long after a page appears its first content may still take the focus from Back.
    static let handOffWindow: Duration = .seconds(1)

    private var appearedAt: ContinuousClock.Instant?
    private var hasFocusedContent = false

    /// The page appeared, or appeared again: the window opens from now.
    mutating func pageAppeared(at now: ContinuousClock.Instant = .now) {
        appearedAt = now
    }

    /// An item of the page's content took the focus: arriving content never moves the focus again.
    mutating func contentFocused() {
        hasFocusedContent = true
    }

    /// Whether content arriving now may move the focus from Back to the first item.
    func allowsHandOff(isBackFocused: Bool, at now: ContinuousClock.Instant = .now) -> Bool {
        guard isBackFocused, !hasFocusedContent, let appearedAt else { return false }
        return appearedAt.duration(to: now) <= Self.handOffWindow
    }
}

/// The band at the top of an Apple TV pushed page, such as a collection, a playlist or a See all page: its Back
/// button, then its title, under the persistent shell header. It stands inside the safe area, whose leading edge is
/// the content edge (`LayoutMetrics.tvContentEdgeInset`), so Back and the title start where the page's content does.
/// The band is one focus section: Up from anywhere in the page's first row reaches Back. The page owns the Back
/// button, so it keeps its own focus handling; `PlinxTVBackButtonLabel` with `PlinxButtonStyle(.secondary)` draws it.
/// A sheet, which has no shell header above it and no safe area at its sides, passes `clearsShell: false`; the band
/// then insets Back and the title to the content edge itself.
struct PlinxTVPageContextRow<BackButton: View>: View {
    let title: Text
    var clearsShell = true
    @ViewBuilder let backButton: () -> BackButton

    init(title: Text, clearsShell: Bool = true, @ViewBuilder backButton: @escaping () -> BackButton) {
        self.title = title
        self.clearsShell = clearsShell
        self.backButton = backButton
    }

    init(title: String, clearsShell: Bool = true, @ViewBuilder backButton: @escaping () -> BackButton) {
        self.init(title: Text(verbatim: title), clearsShell: clearsShell, backButton: backButton)
    }

    var body: some View {
        HStack(spacing: PlinxTVPageMetrics.bandSpacing) {
            backButton()

            title
                .font(.tileTitle)
                .foregroundStyle(.textPrimary)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 0)
        }
        .padding(
            .top,
            (clearsShell ? PlinxTVShellMetrics.contentClearance : 0) + PlinxTVPageMetrics.bandVerticalPadding
        )
        .padding(.bottom, PlinxTVPageMetrics.bandVerticalPadding)
        // A sheet has no safe area at its sides, so there the band insets itself to the content edge, where
        // `PlinxTVPageScrollView` puts the sheet's column.
        .padding(.horizontal, clearsShell ? 0 : LayoutMetrics.tvContentEdgeInset)
        .background(Color.heroShade)
        .focusSection()
    }
}

/// The vertical scroll view of an Apple TV pushed page's content, under its band. It runs to the screen's sides, so a
/// focus-scaled card or row in the first or last column is never clipped, and stacks its content between the two
/// content edges (`LayoutMetrics.tvContentEdgeInset`), with room above the first row for its focus scale.
struct PlinxTVPageScrollView<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PlinxTVPageMetrics.contentSpacing) {
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, LayoutMetrics.tvContentEdgeInset)
            .padding(.top, LayoutMetrics.railVerticalInset)
            .padding(.bottom, PlinxTVPageMetrics.contentBottomInset)
        }
        .ignoresSafeArea(.container, edges: .horizontal)
    }
}

/// The columns of every Apple TV card grid (pushed pages, the library's Browse and Collections tabs, Youtarr's
/// channels): as many columns of a card's width as fit between the content edges, widened so every row spans them
/// (`PosterGridLayout`; whole points keep the artwork's hairline crisp, so a row ends at most a point per column short
/// of the edge). The gap between columns is wider than the focus ring and the focused card's growth, so a focused card
/// never covers its neighbor, and rows stand the focus halo further apart so it clears the labels above it.
struct PlinxTVPageGridLayout: Equatable {
    let columnCount: Int
    let cardWidth: CGFloat
    /// The gap between columns.
    let spacing: CGFloat

    /// Columns of a rail's cards with the rail's gap.
    init(availableWidth: CGFloat, layout: MediaCarousel.Layout) {
        self.init(
            availableWidth: availableWidth,
            targetWidth: LayoutMetrics.cardSize(for: layout, sizeClass: nil).width,
            spacing: LayoutMetrics.railSpacing(for: layout)
        )
    }

    init(availableWidth: CGFloat, targetWidth: CGFloat, spacing: CGFloat) {
        let grid = PosterGridLayout(availableWidth: availableWidth, targetWidth: targetWidth, spacing: spacing)
        columnCount = grid.columnCount
        cardWidth = grid.cardWidth
        self.spacing = spacing
    }

    /// The gap between rows: the column gap plus the focus halo.
    var rowSpacing: CGFloat {
        spacing + PlinxCardMetrics.focusHalo
    }

    var columns: [GridItem] {
        Array(repeating: GridItem(.fixed(cardWidth), spacing: spacing, alignment: .top), count: columnCount)
    }
}

/// The card grid of an Apple TV pushed page, or of a full-width grid on a tab page such as Discover's Movies and Shows
/// chips, laid out by `PlinxTVPageGridLayout` from a rail's cards. `content` gets the card width. It draws before its
/// width is measured (one column at the rail's card width), so a page's first card can take focus on arrival.
struct PlinxTVPageGrid<Content: View>: View {
    let layout: MediaCarousel.Layout
    @ViewBuilder let content: (CGFloat) -> Content

    @State private var availableWidth: CGFloat = 0

    var body: some View {
        let grid = PlinxTVPageGridLayout(availableWidth: availableWidth, layout: layout)
        LazyVGrid(columns: grid.columns, alignment: .leading, spacing: grid.rowSpacing) {
            content(grid.cardWidth)
        }
        // A zero minimum keeps the fixed columns from holding the width open, so the grid measures the page.
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { availableWidth = $0 }
    }
}

/// The label of an Apple TV page's Back button.
struct PlinxTVBackButtonLabel: View {
    var body: some View {
        Label {
            Text("common.actions.back", tableName: "Plinx")
        } icon: {
            Image(systemName: "chevron.left")
        }
    }
}

// MARK: - The Apple TV title pages

/// What the two Apple TV title pages share, the Plinx title page (`PlinxMediaDetailView`) and the Seerr title page
/// (`SeerrTitleView`), so they read as one family: the labeled Back (`PlinxTVBackButtonLabel`) under the shell's band,
/// then a title column and the rows under it on the content edge (the safe area's leading edge,
/// `LayoutMetrics.tvContentEdgeInset`, with no inset of their own), over the same backdrop
/// (`PlinxTVTitlePageBackdrop`).
enum PlinxTVTitlePageMetrics {
    /// Keeps the page's Back below the persistent shell header's band.
    static let shellClearance: CGFloat = PlinxTVShellMetrics.contentClearance + 12
    /// Above the Back, so its focus ring and scale stay clear of the band.
    static let topPadding: CGFloat = 14
    static let bottomPadding: CGFloat = 56
    /// Between the Back, the title column and the rows under it.
    static let sectionSpacing: CGFloat = 38
    /// Between the title, the action and the text of the title column.
    static let columnSpacing: CGFloat = 22
    /// The title column's share of the safe width; Play and the action row span it.
    static let columnWidthFraction: CGFloat = 0.78
    /// Where the title's artwork starts fading out towards the bottom, as a share of its height: the same share as Home's
    /// hero artwork (`TvBrowseHeroMetrics.default.backdropFadeStartLocation`).
    static let artworkBottomFadeStartLocation: CGFloat = TvBrowseHeroMetrics.default.backdropFadeStartLocation

    /// The title column's width in a page as wide as the safe area.
    static func columnWidth(in safeWidth: CGFloat) -> CGFloat {
        safeWidth * columnWidthFraction
    }
}

/// The backdrop of an Apple TV title page, edge to edge behind the page: the title's artwork on the trailing side,
/// placed and faded as Home's hero artwork is (`PlinxTVTitleArtworkFrame`), under a leading shade that keeps the title
/// column readable even on light or busy artwork. The artwork is deliberately supportive. The Plinx title page passes
/// `TvPinnedHeroBackdrop`, Home's hero backdrop; the Seerr title page passes its proxy image in a
/// `PlinxTVTitleArtworkFrame`.
struct PlinxTVTitlePageBackdrop<Artwork: View>: View {
    @ViewBuilder let artwork: () -> Artwork

    var body: some View {
        ZStack {
            artwork()

            LinearGradient(
                colors: [
                    Color.appBackground.opacity(0.98),
                    Color.appBackground.opacity(0.90),
                    Color.appBackground.opacity(0.58),
                    .clear,
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
#endif

// Shared by every platform so a grid drawn on both can mark its first item; only an Apple TV pushed page sets the
// focus, so elsewhere the mark does nothing.

/// Apple TV: what a pushed page whose content another view draws (a Discover section page) can focus.
enum PlinxTVPageFocus: Hashable {
    case back
    /// The item the content marks with `plinxTVPageFirstItem(_:)`.
    case firstItem
}

extension EnvironmentValues {
    /// Apple TV: the focus of a pushed page whose content another view draws (a Discover section page's grid). The
    /// page owns the state; the content marks its first item with `plinxTVPageFirstItem(_:)`.
    @Entry var plinxTVPageFocus: FocusState<PlinxTVPageFocus?>.Binding?
}

/// Whether a pushed page's content has marked a first item, so the page knows, before it moves the focus, whether
/// there is an item to focus or only Back.
struct PlinxTVPageHasFirstItemKey: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

extension View {
    /// Apple TV: marks the first item of a pushed page's content, so the page can focus it when it appears. Outside
    /// such a page, or on any other item, it does nothing.
    func plinxTVPageFirstItem(_ isFirst: Bool) -> some View {
        modifier(PlinxTVPageFirstItemModifier(isFirst: isFirst))
    }
}

private struct PlinxTVPageFirstItemModifier: ViewModifier {
    @Environment(\.plinxTVPageFocus) private var focus
    let isFirst: Bool

    func body(content: Content) -> some View {
        if isFirst, let focus {
            content
                .focused(focus, equals: .firstItem)
                .preference(key: PlinxTVPageHasFirstItemKey.self, value: true)
        } else {
            content
        }
    }
}

#if os(tvOS)
extension EnvironmentValues {
    /// The global y where Apple TV page content may start: the bottom of the persistent shell header's band
    /// (`PlinxTVShellMetrics.contentClearance` below the shell's top). Zero outside the shell, such as in harnesses.
    @Entry var plinxTVShellContentTop: CGFloat = 0
}

extension View {
    /// Hides scrolling content in the band of the persistent shell header, so a page scrolled up never prints under
    /// the shell's page title or tab bar. Apply it to the scroll view only: a backdrop behind it may still reach the
    /// top edge. Focused content is scrolled into view below the band, so nothing focusable is hidden.
    func plinxTVScrollsBelowShell() -> some View {
        modifier(PlinxTVScrollsBelowShellModifier())
    }
}

private struct PlinxTVScrollsBelowShellModifier: ViewModifier {
    @Environment(\.plinxTVShellContentTop) private var shellContentTop

    /// The soft edge below the band, so content fades out rather than being cut.
    private static let fade: CGFloat = 20

    func body(content: Content) -> some View {
        content.mask {
            GeometryReader { proxy in
                let band = max(0, shellContentTop - proxy.frame(in: .global).minY)
                VStack(spacing: 0) {
                    Color.clear.frame(height: band)
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                        .frame(height: band > 0 ? Self.fade : 0)
                    Color.black
                }
            }
            .ignoresSafeArea()
        }
    }
}
#endif
