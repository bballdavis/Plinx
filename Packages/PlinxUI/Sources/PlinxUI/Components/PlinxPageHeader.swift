import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// PlinxPageHeader — the one header row of every iPhone and iPad page: an
// optional leading control (the Back button), the page title, and trailing
// chrome buttons, at one top inset, one row height and one spacing.
//
// The row is as tall as a chrome button (`plinxChromeControlSideLength`, which
// the app sets from the parent's button-size preference), so a page with
// buttons and a page without them put the title at the same height. Pages put
// the header at the top of their scroll view or pin it with
// `safeAreaInset(edge: .top)`; either way it starts at the safe area, so
// switching tabs or pushing a page never moves it. A larger Dynamic Type size
// may make a page title taller than the buttons; the row then grows, the same
// on every page. A tab's title (`PlinxPageTitle(_:role: .tab)`) instead matches
// Home's Plinx lockup in place and size. Apple TV keeps its shell header and
// page bands instead.
// ─────────────────────────────────────────────────────────────────────────────

/// Geometry of `PlinxPageHeader` (docs/product/branding.md, "Page header").
public enum PageHeaderMetrics {
    /// Leading and trailing inset of the row, the page margin.
    public static let horizontalPadding: CGFloat = 16
    /// Inset from the top of the safe area to the row.
    public static let topPadding: CGFloat = 8
    /// Gap under the row, before the page's content.
    public static let bottomPadding: CGFloat = 10
    /// Gap between the leading control, the title and the trailing buttons.
    public static let itemSpacing: CGFloat = 12
    /// Gap between two trailing buttons.
    public static let trailingSpacing: CGFloat = 8
    /// Side of a chrome button at the default (medium) button size.
    public static let defaultControlSideLength: CGFloat = 52

    /// Height of the whole header, padding included, for a row of `rowHeight` points.
    public static func height(rowHeight: CGFloat) -> CGFloat {
        topPadding + rowHeight + bottomPadding
    }

    /// Height of a tab's identity, Home's Plinx lockup or another tab's title, in a row of `rowHeight` points: the row
    /// itself, capped so the large button size does not inflate it.
    public static func tabIdentityHeight(rowHeight: CGFloat) -> CGFloat {
        min(rowHeight, 56)
    }

    /// Room before a tab's identity of `identityHeight` points, inside the row's horizontal padding. The Plinx mark
    /// starts this far into Home's lockup (47.4 of the mark's 260 canvas units), so every tab's title starts where
    /// the mark does, clear of the display's rounded corner.
    public static func tabIdentityLeadingInset(identityHeight: CGFloat) -> CGFloat {
        identityHeight * 3271 / 17940
    }

    /// Point size of a tab's title in a row of `rowHeight` points: its capitals stand as tall as the "P" of the Plinx
    /// wordmark beside the mark in Home's lockup (measured on screen: about 32 points at the default button size).
    public static func tabTitleFontSize(rowHeight: CGFloat) -> CGFloat {
        (tabIdentityHeight(rowHeight: rowHeight) * 0.88).rounded()
    }
}

public extension EnvironmentValues {
    /// Side of the app's chrome buttons; `PlinxPageHeader` makes its row this tall.
    @Entry var plinxChromeControlSideLength: CGFloat = PageHeaderMetrics.defaultControlSideLength
}

/// The page title of a `PlinxPageHeader`, on one line.
///
/// A tab's own page (Library, Search, Discover, offline Downloads) uses `.tab`: the title takes the place and size of
/// Home's Plinx lockup, starting where the mark does with letters as tall as the wordmark, so the top bar looks the
/// same on every tab. Its box is the lockup's height, so the row stays a chrome button tall and the title sits on the
/// buttons' center line. A page opened from a tab (with a Back button) uses `.page`: the section-title role.
public struct PlinxPageTitle: View {
    public enum Role: Sendable {
        /// A page opened from a tab, beside its Back button.
        case page
        /// A tab's own page, in the place of Home's lockup.
        case tab
    }

    @Environment(\.plinxChromeControlSideLength) private var controlSideLength

    private let text: Text
    private let role: Role
    private let accessibilityIdentifier: String?

    public init(_ text: Text, role: Role = .page, accessibilityIdentifier: String? = nil) {
        self.text = text
        self.role = role
        self.accessibilityIdentifier = accessibilityIdentifier
    }

    public var body: some View {
        let title = styled
            .foregroundStyle(.textPrimary)
            .lineLimit(1)
            .accessibilityAddTraits(.isHeader)
        if let accessibilityIdentifier {
            title.accessibilityIdentifier(accessibilityIdentifier)
        } else {
            title
        }
    }

    @ViewBuilder
    private var styled: some View {
        switch role {
        case .page:
            text
                .font(.sectionTitle)
                .minimumScaleFactor(0.75)
        case .tab:
            let identityHeight = PageHeaderMetrics.tabIdentityHeight(rowHeight: controlSideLength)
            text
                .font(.system(size: PageHeaderMetrics.tabTitleFontSize(rowHeight: controlSideLength), weight: .bold))
                // A long title or a narrow window shrinks it before it truncates.
                .minimumScaleFactor(0.6)
                // The line is a little taller than the lockup. Keep its natural height, so only the width can
                // shrink it, and center it in the lockup's box, which the row measures.
                .fixedSize(horizontal: false, vertical: true)
                .frame(height: identityHeight)
                .padding(.leading, PageHeaderMetrics.tabIdentityLeadingInset(identityHeight: identityHeight))
        }
    }
}

/// The header row of an iPhone and iPad page. `leading` holds the Back button, if any; `title` the page's title or
/// identity, leading-aligned; `trailing` its chrome buttons. Empty slots take no room.
public struct PlinxPageHeader<Leading: View, Title: View, Trailing: View>: View {
    @Environment(\.plinxChromeControlSideLength) private var controlSideLength

    private let leading: Leading
    private let title: Title
    private let trailing: Trailing

    public init(
        @ViewBuilder leading: () -> Leading,
        @ViewBuilder title: () -> Title,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.leading = leading()
        self.title = title()
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(spacing: PageHeaderMetrics.itemSpacing) {
            leading

            if Title.self == EmptyView.self {
                // Nothing to draw, and nothing to catch a tap beside the Back button.
                Spacer(minLength: 0)
            } else {
                title
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if Trailing.self != EmptyView.self {
                HStack(spacing: PageHeaderMetrics.trailingSpacing) {
                    trailing
                }
            }
        }
        .frame(minHeight: controlSideLength)
        .padding(.horizontal, PageHeaderMetrics.horizontalPadding)
        .padding(.top, PageHeaderMetrics.topPadding)
        .padding(.bottom, PageHeaderMetrics.bottomPadding)
    }
}

public extension PlinxPageHeader where Trailing == EmptyView {
    init(@ViewBuilder leading: () -> Leading, @ViewBuilder title: () -> Title) {
        self.init(leading: leading, title: title, trailing: { EmptyView() })
    }
}

public extension PlinxPageHeader where Title == EmptyView, Trailing == EmptyView {
    /// A header with only its leading control, such as the Back button over a title page's backdrop.
    init(@ViewBuilder leading: () -> Leading) {
        self.init(leading: leading, title: { EmptyView() }, trailing: { EmptyView() })
    }
}

public extension PlinxPageHeader where Leading == EmptyView {
    /// A root page's header: its title or identity, and its trailing buttons.
    init(@ViewBuilder title: () -> Title, @ViewBuilder trailing: () -> Trailing) {
        self.init(leading: { EmptyView() }, title: title, trailing: trailing)
    }
}
