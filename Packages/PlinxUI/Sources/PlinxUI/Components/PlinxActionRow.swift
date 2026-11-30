import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// PlinxActionRow — the row of actions under a title's Play button.
//
// Every action gets the same width and the row spans its container, like the
// Play button above it. When an action would get narrower than
// `minimumItemWidth` (a narrow phone, or a large Dynamic Type size, since
// callers scale the minimum with the text), the actions wrap into balanced
// rows: five become 3 + 2, four become 2 × 2. Each row's actions share its
// height and an unfilled last row's actions share its width, so the edges stay
// aligned. Actions use `.plinx(.action(isActive:))` with a `PlinxActionLabel`.
// ─────────────────────────────────────────────────────────────────────────────

public struct PlinxActionRow: Layout {
    public var spacing: CGFloat
    public var minimumItemWidth: CGFloat

    public init(spacing: CGFloat = 10, minimumItemWidth: CGFloat = 60) {
        self.spacing = spacing
        self.minimumItemWidth = minimumItemWidth
    }

    /// The number of actions per row: all of them when each keeps `minimumItemWidth`, otherwise fewer, balanced so
    /// no row holds more than one action more than another.
    public nonisolated static func columnCount(
        itemCount: Int,
        width: CGFloat,
        spacing: CGFloat,
        minimumItemWidth: CGFloat
    ) -> Int {
        guard itemCount > 1 else { return max(itemCount, 1) }
        guard width.isFinite else { return itemCount }
        var columns = itemCount
        while columns > 1 {
            let itemWidth = (width - spacing * CGFloat(columns - 1)) / CGFloat(columns)
            if itemWidth >= minimumItemWidth { break }
            columns -= 1
        }
        let rows = (itemCount + columns - 1) / columns
        return (itemCount + rows - 1) / rows
    }

    /// The index ranges of each row's actions.
    public nonisolated static func rows(itemCount: Int, columns: Int) -> [Range<Int>] {
        guard itemCount > 0, columns > 0 else { return [] }
        return stride(from: 0, to: itemCount, by: columns).map { $0 ..< min($0 + columns, itemCount) }
    }

    private func itemWidth(rowWidth: CGFloat, count: Int) -> CGFloat {
        max(0, (rowWidth - spacing * CGFloat(count - 1)) / CGFloat(count))
    }

    private func layoutRows(width: CGFloat, subviews: Subviews) -> [(range: Range<Int>, itemWidth: CGFloat, height: CGFloat)] {
        let columns = Self.columnCount(
            itemCount: subviews.count,
            width: width,
            spacing: spacing,
            minimumItemWidth: minimumItemWidth
        )
        return Self.rows(itemCount: subviews.count, columns: columns).map { range in
            let itemWidth = itemWidth(rowWidth: width, count: range.count)
            let height = range.map {
                subviews[$0].sizeThatFits(ProposedViewSize(width: itemWidth, height: nil)).height
            }.max() ?? 0
            return (range, itemWidth, height)
        }
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let width = proposal.width ?? subviews.reduce(spacing * CGFloat(subviews.count - 1)) {
            $0 + $1.sizeThatFits(.unspecified).width
        }
        let rows = layoutRows(width: width, subviews: subviews)
        let height = rows.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: width, height: height)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in layoutRows(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in row.range {
                subviews[index].place(
                    at: CGPoint(x: x, y: y),
                    anchor: .topLeading,
                    proposal: ProposedViewSize(width: row.itemWidth, height: row.height)
                )
                x += row.itemWidth + spacing
            }
            y += row.height + spacing
        }
    }
}

/// The label of a `.plinx(.action(isActive:))` button: a glyph above a short label that says the state ("Watched",
/// "Downloading 40%") and may wrap to two lines. The glyph takes the accent, or the label's color when active, on
/// the stronger glass; a spinner replaces it while the action works.
public struct PlinxActionLabel: View {
    public let title: String
    public let systemImage: String
    public let isActive: Bool
    public let isLoading: Bool

    #if os(tvOS)
        @ScaledMetric(relativeTo: .title3) private var glyphHeight: CGFloat = 40
    #else
        @ScaledMetric(relativeTo: .title3) private var glyphHeight: CGFloat = 26
    #endif

    public init(_ title: String, systemImage: String, isActive: Bool = false, isLoading: Bool = false) {
        self.title = title
        self.systemImage = systemImage
        self.isActive = isActive
        self.isLoading = isLoading
    }

    public var body: some View {
        VStack(spacing: 6) {
            ZStack {
                if isLoading {
                    ProgressView()
                        .tint(.textPrimary)
                } else {
                    Image(systemName: systemImage)
                        .font(.actionGlyph)
                        .foregroundStyle(isActive ? Color.textPrimary : Color.accentColor)
                }
            }
            .frame(height: glyphHeight)
            .accessibilityHidden(true)

            Text(verbatim: title)
                .font(.actionLabel)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }
}
