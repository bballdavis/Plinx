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

/// Spacing and page insets of a poster grid page, such as a hub's or a person's page.
enum PosterGridMetrics {
    /// Gap between columns.
    static var columnSpacing: CGFloat {
        #if os(tvOS)
            32
        #else
            12
        #endif
    }

    /// Gap between rows.
    static var rowSpacing: CGFloat {
        #if os(tvOS)
            32
        #else
            16
        #endif
    }

    /// Horizontal inset of the page; the page margin on iPhone and iPad.
    static var horizontalPadding: CGFloat {
        #if os(tvOS)
            48
        #else
            LayoutMetrics.pageMargin
        #endif
    }

    /// Inset above and below the page's content.
    static var verticalPadding: CGFloat {
        #if os(tvOS)
            48
        #else
            16
        #endif
    }
}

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
