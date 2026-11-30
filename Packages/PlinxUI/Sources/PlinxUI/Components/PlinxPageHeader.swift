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
// may make the title taller than the buttons; the row then grows, the same on
// every page. Apple TV keeps its shell header and page bands instead.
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
}

public extension EnvironmentValues {
    /// Side of the app's chrome buttons; `PlinxPageHeader` makes its row this tall.
    @Entry var plinxChromeControlSideLength: CGFloat = PageHeaderMetrics.defaultControlSideLength
}

/// The page title of a `PlinxPageHeader`: one line in the section-title role, shrinking a little before it truncates.
public struct PlinxPageTitle: View {
    private let text: Text
    private let accessibilityIdentifier: String?

    public init(_ text: Text, accessibilityIdentifier: String? = nil) {
        self.text = text
        self.accessibilityIdentifier = accessibilityIdentifier
    }

    public var body: some View {
        let title = text
            .font(.sectionTitle)
            .foregroundStyle(.textPrimary)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .accessibilityAddTraits(.isHeader)
        if let accessibilityIdentifier {
            title.accessibilityIdentifier(accessibilityIdentifier)
        } else {
            title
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
