import CoreGraphics

/// Packs the Downloads poster grid into rows of the library's poster columns.
///
/// The columns come from `LibraryCardLayoutPolicy.GridMetrics`, the same maths Browse, Collections and the "see
/// all" page use, so every card grid on iPhone and iPad shares one column line. This policy adds only the packing:
///
/// - A portrait poster takes one column. A landscape card (a 16:9 video or a wider poster) takes two, or the whole
///   row when the grid has one column.
/// - Items stay in their sorted order. A landscape card that does not fit the columns left in a row starts the next
///   row, unless the item after it is a portrait poster that fits: that poster takes the free column first, and the
///   landscape card starts the next row. No row is left ragged when a poster can fill its gap.
/// - A row's posters share one artwork slot, as tall as its tallest poster. Each artwork sits on the slot's bottom
///   edge, so every title in the row starts on one line.
///
/// Pure: no UIKit, no screen size. The view measures the width and passes the metrics in.
enum DownloadsGridLayoutPolicy {
    /// The shape one download's artwork takes in the grid.
    enum Artwork: Equatable {
        case portrait
        /// The artwork's width over its height.
        case landscape(aspectRatio: CGFloat)

        var isLandscape: Bool {
            if case .landscape = self { return true }
            return false
        }
    }

    /// One download, identified by its id, with the artwork shape it draws.
    struct Entry: Equatable {
        let id: String
        let artwork: Artwork
    }

    /// One card in a row. `leadingGap` is the empty width before the card, so the card starts at `minX`.
    struct Placement: Identifiable, Equatable {
        let id: String
        let column: Int
        let span: Int
        /// The width of the card's column span, gutters included.
        let cellWidth: CGFloat
        /// The artwork's drawn size: `cellWidth` wide, at the artwork's own height.
        let posterSize: CGSize
        /// The card's leading edge within the grid's content width.
        let minX: CGFloat
        /// The empty width between the previous card's trailing edge and this card's leading edge.
        let leadingGap: CGFloat
    }

    /// One row of cards. `id` is the first card's download id, so a row keeps its identity as the list re-sorts.
    struct Row: Identifiable, Equatable {
        let id: String
        let placements: [Placement]
        /// The tallest artwork in the row. Every card's artwork slot is this tall.
        let posterAreaHeight: CGFloat
    }

    /// The artwork shape for a download.
    ///
    /// A portrait style keeps the portrait poster unless the downloaded image is wider than tall. A wider image is
    /// drawn at its own ratio, which the Downloads range clamps (see `DownloadsArtworkLayoutPolicy`). Landscape
    /// styles (clips and other videos) always draw landscape. Ratio is taken from the landscape rule, never from the
    /// portrait style: that rule would give a wide poster a 2:3 box, twice the height of its row.
    static func artwork(for style: DownloadArtworkLayoutStyle, imageSize: CGSize?) -> Artwork {
        let imageIsWide = imageSize.map { $0.width > $0.height } ?? false
        if style.isPortrait, !imageIsWide {
            return .portrait
        }
        return .landscape(
            aspectRatio: DownloadsArtworkLayoutPolicy.displayAspectRatio(for: .landscape, imageSize: imageSize)
        )
    }

    /// Rows for `entries`, in sorted order, with the one-item lookahead described above.
    static func rows(for entries: [Entry], metrics: LibraryCardLayoutPolicy.GridMetrics) -> [Row] {
        let columnCount = max(metrics.columnCount, 1)
        var pending = entries
        var rows: [Row] = []

        while !pending.isEmpty {
            var placed: [(entry: Entry, column: Int, span: Int)] = []
            var usedColumns = 0

            while let next = pending.first {
                let span = span(for: next.artwork, columnCount: columnCount)
                if usedColumns + span <= columnCount {
                    placed.append((entry: next, column: usedColumns, span: span))
                    usedColumns += span
                    pending.removeFirst()
                } else if usedColumns < columnCount, pending.count > 1, pending[1].artwork == .portrait {
                    // The landscape card does not fit the free column; a poster that does fills it instead.
                    placed.append((entry: pending.remove(at: 1), column: usedColumns, span: 1))
                    usedColumns += 1
                } else {
                    break
                }
            }

            // The first item always fits an empty row (its span never exceeds the column count), so `placed` is
            // never empty and the outer loop always makes progress.
            rows.append(makeRow(placed, metrics: metrics))
        }
        return rows
    }

    /// The height of a poster of `width`: portrait at the poster ratio, landscape at its own ratio.
    static func posterHeight(for artwork: Artwork, width: CGFloat) -> CGFloat {
        switch artwork {
        case .portrait:
            return width / DownloadsArtworkLayoutPolicy.portraitAspectRatio
        case let .landscape(aspectRatio):
            guard aspectRatio > 0 else { return 0 }
            return width / aspectRatio
        }
    }

    private static func span(for artwork: Artwork, columnCount: Int) -> Int {
        artwork.isLandscape ? min(2, columnCount) : 1
    }

    private static func makeRow(
        _ placed: [(entry: Entry, column: Int, span: Int)],
        metrics: LibraryCardLayoutPolicy.GridMetrics
    ) -> Row {
        let columnPitch = metrics.cardWidth + metrics.spacing
        var trailingEdge: CGFloat = 0
        var placements: [Placement] = []

        for item in placed {
            let cellWidth = CGFloat(item.span) * metrics.cardWidth + CGFloat(item.span - 1) * metrics.spacing
            let minX = CGFloat(item.column) * columnPitch
            let placement = Placement(
                id: item.entry.id,
                column: item.column,
                span: item.span,
                cellWidth: cellWidth,
                posterSize: CGSize(width: cellWidth, height: posterHeight(for: item.entry.artwork, width: cellWidth)),
                minX: minX,
                leadingGap: max(minX - trailingEdge, 0)
            )
            placements.append(placement)
            trailingEdge = minX + cellWidth
        }

        return Row(
            id: placements[0].id,
            placements: placements,
            posterAreaHeight: placements.map(\.posterSize.height).max() ?? 0
        )
    }
}
