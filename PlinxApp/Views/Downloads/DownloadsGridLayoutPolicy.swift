import CoreGraphics

/// Chooses the Downloads grid's columns and packs the downloads into rows.
///
/// The columns come from `LibraryCardLayoutPolicy.gridMetrics`, the same maths Browse, Collections and the "see all"
/// page use, so every card grid on iPhone and iPad shares one column line (see `columns(for:availableWidth:
/// heightIsCompact:)` for the sizes Downloads picks). The packing:
///
/// - On poster columns a portrait poster takes one column. A landscape card (a 16:9 video or a wider poster) takes
///   two, or the whole row when the grid has one column. On thumbnail columns, used when every download is
///   landscape, each card takes one column.
/// - Items stay in their sorted order. A landscape card that does not fit the columns left in a row starts the next
///   row, unless the item right after it is a portrait poster: that poster takes the free column first, and the
///   landscape card starts the next row. Only that one item moves, so a row keeps an empty column only when the next
///   download cannot fill it.
/// - A row's posters share one artwork slot, as tall as its tallest poster. Each artwork sits on the slot's bottom
///   edge, so every title in the row starts on one line.
///
/// Pure: no UIKit, no screen size. The view measures the width and passes it in.
enum DownloadsGridLayoutPolicy {
    /// The smallest poster column when there is room for two: an iPhone in portrait keeps two large posters, where
    /// the library's 104-point minimum gives three.
    static let minimumPosterWidth: CGFloat = 150

    /// Above the widest card a grid of two or more 150-point columns reaches (150 + 162 / 2 = 231), so the cards
    /// always widen to fill the row. The library's 180-point cap would stop two large posters short of the trailing
    /// margin on the larger iPhones and on 11-inch iPads.
    static let maximumPosterWidth: CGFloat = 232

    /// The columns a set of downloads is packed into.
    struct Columns: Equatable {
        let metrics: LibraryCardLayoutPolicy.GridMetrics
        /// How many columns a landscape card takes.
        let landscapeSpan: Int
    }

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

    /// The columns for `entries` in `availableWidth` (the page width inside its 16-point margins).
    ///
    /// - When every download is landscape, the library's thumbnail columns, as Browse shows a clip library: each card
    ///   takes one column, so every row is full at any width.
    /// - Otherwise poster columns, with a landscape card across two. They are at least `minimumPosterWidth` wide when
    ///   two fit and the height is regular. A phone held sideways (compact height) and a window too narrow for two
    ///   large posters use the library's own poster minimum instead, so a whole poster fits on screen and a narrow
    ///   window still shows two columns.
    ///
    /// Poster columns always widen to fill the row; thumbnail columns are Browse's own, with its 300-point cap. Either
    /// way the grid starts on the page's leading margin.
    static func columns(for entries: [Entry], availableWidth: CGFloat, heightIsCompact: Bool) -> Columns {
        if !entries.isEmpty, entries.allSatisfy(\.artwork.isLandscape) {
            let metrics = LibraryCardLayoutPolicy.gridMetrics(availableWidth: availableWidth, usesLandscapeCards: true)
            return Columns(metrics: metrics, landscapeSpan: 1)
        }

        let metrics = posterMetrics(availableWidth: availableWidth, heightIsCompact: heightIsCompact)
        return Columns(metrics: metrics, landscapeSpan: min(2, metrics.columnCount))
    }

    /// Poster columns for `availableWidth`: see `columns(for:availableWidth:heightIsCompact:)`.
    static func posterMetrics(availableWidth: CGFloat, heightIsCompact: Bool) -> LibraryCardLayoutPolicy.GridMetrics {
        if !heightIsCompact {
            let large = LibraryCardLayoutPolicy.gridMetrics(
                availableWidth: availableWidth,
                usesLandscapeCards: false,
                minimumCardWidth: minimumPosterWidth,
                maximumCardWidth: maximumPosterWidth
            )
            if large.columnCount >= 2 {
                return large
            }
        }
        return LibraryCardLayoutPolicy.gridMetrics(
            availableWidth: availableWidth,
            usesLandscapeCards: false,
            maximumCardWidth: maximumPosterWidth
        )
    }

    /// Rows for `entries`, in sorted order, with the one-item lookahead described above. A landscape card takes
    /// `landscapeSpan` columns, never more than the grid has.
    static func rows(for entries: [Entry], columns: Columns) -> [Row] {
        rows(for: entries, metrics: columns.metrics, landscapeSpan: columns.landscapeSpan)
    }

    /// Rows for `entries` on `metrics`, a landscape card across `landscapeSpan` columns (two, as on poster columns,
    /// unless given).
    static func rows(
        for entries: [Entry],
        metrics: LibraryCardLayoutPolicy.GridMetrics,
        landscapeSpan: Int = 2
    ) -> [Row] {
        let columnCount = max(metrics.columnCount, 1)
        let landscapeSpan = min(max(landscapeSpan, 1), columnCount)
        var pending = entries
        var rows: [Row] = []

        while !pending.isEmpty {
            var placed: [(entry: Entry, column: Int, span: Int)] = []
            var usedColumns = 0

            while let next = pending.first {
                let span = next.artwork.isLandscape ? landscapeSpan : 1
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
