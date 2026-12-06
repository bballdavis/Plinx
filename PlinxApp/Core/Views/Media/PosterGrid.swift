import PlinxUI
import SwiftUI

/// Fits as many columns of at least `targetWidth` as possible, then widens cards so each row fills the width.
struct PosterGridLayout: Equatable {
    let columnCount: Int
    let cardWidth: CGFloat

    init(availableWidth: CGFloat, targetWidth: CGFloat, spacing: CGFloat) {
        guard availableWidth > 0 else {
            columnCount = 1
            cardWidth = targetWidth
            return
        }
        columnCount = max(1, Int((availableWidth + spacing) / (targetWidth + spacing)))
        cardWidth = ((availableWidth - spacing * CGFloat(columnCount - 1)) / CGFloat(columnCount)).rounded(.down)
    }
}

#if !os(tvOS)
// iPhone and iPad only: an Apple TV page lays its cards out with `PlinxTVPageGrid` (PlinxPageChrome.swift), which
// sizes them from the rails' cards between the content edges.

/// Spacing and page insets of a poster grid page, such as a person's page.
enum PosterGridMetrics {
    /// Gap between columns.
    static let columnSpacing: CGFloat = 12

    /// Gap between rows.
    static let rowSpacing: CGFloat = 16

    /// Horizontal inset of the page: the page margin.
    static var horizontalPadding: CGFloat {
        LayoutMetrics.pageMargin
    }

    /// Inset above and below the page's content.
    static let verticalPadding: CGFloat = 16
}

/// A grid of cards at the poster size setting's width, widened so each row fills the page.
struct PosterGrid<Content: View>: View {
    @Environment(SettingsManager.self) private var settingsManager
    @State private var availableWidth: CGFloat = 0

    var spacing: CGFloat = PosterGridMetrics.columnSpacing
    var rowSpacing: CGFloat = PosterGridMetrics.rowSpacing
    @ViewBuilder let content: (CGFloat) -> Content

    var body: some View {
        let layout = PosterGridLayout(
            availableWidth: availableWidth,
            targetWidth: settingsManager.interface.posterSize.gridCardWidth,
            spacing: spacing,
        )
        LazyVGrid(
            columns: Array(
                repeating: GridItem(.fixed(layout.cardWidth), spacing: spacing, alignment: .top),
                count: layout.columnCount,
            ),
            alignment: .leading,
            spacing: rowSpacing,
        ) {
            content(layout.cardWidth)
        }
        // Lets a scroll view report which cards are visible.
        .scrollTargetLayout()
        // A zero minimum keeps the fixed columns from holding the width open, so the grid can shrink and refit.
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { availableWidth = $0 }
    }
}
#endif
