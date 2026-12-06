import CoreGraphics
import XCTest
@testable import Plinx

final class DownloadsGridLayoutPolicyTests: XCTestCase {
    private typealias Policy = DownloadsGridLayoutPolicy
    private typealias Entry = DownloadsGridLayoutPolicy.Entry

    private let portrait = Policy.Artwork.portrait
    private let landscape = Policy.Artwork.landscape(aspectRatio: 16.0 / 9.0)

    /// The Downloads grid's poster columns at a given content width, at a regular height.
    private func metrics(width: CGFloat) -> LibraryCardLayoutPolicy.GridMetrics {
        Policy.posterMetrics(availableWidth: width, heightIsCompact: false)
    }

    private func entry(_ id: String, _ artwork: Policy.Artwork) -> Entry {
        Entry(id: id, artwork: artwork)
    }

    /// The seed-17 fixture's order: movie, episode and clip repeating (clips draw landscape), ten items.
    private func seedSeventeenMix() -> [Entry] {
        let kinds: [Policy.Artwork] = [portrait, portrait, landscape]
        return (0 ..< 10).map { index in
            entry("item-\(index)", kinds[index % kinds.count])
        }
    }

    private func ids(_ row: Policy.Row) -> [String] {
        row.placements.map(\.id)
    }

    // MARK: - Shared column line

    func test_everyPlacementStartsOnASharedColumnLine() {
        let columns = metrics(width: 361)
        let pitch = columns.cardWidth + columns.spacing
        let rows = Policy.rows(for: seedSeventeenMix(), metrics: columns)

        for placement in rows.flatMap(\.placements) {
            XCTAssertLessThan(placement.column, columns.columnCount)
            XCTAssertEqual(placement.minX, CGFloat(placement.column) * pitch, accuracy: 0.0001)
        }
    }

    func test_cardsStartAtTheirColumnAfterTheGapBeforeThem() {
        let columns = metrics(width: 500)
        let rows = Policy.rows(
            for: [entry("a", portrait), entry("b", portrait), entry("c", landscape), entry("d", portrait)],
            metrics: columns
        )

        // Row one is a, b and d: d skips the gap that the landscape card would have needed.
        let placements = rows[0].placements
        XCTAssertEqual(placements.map(\.column), [0, 1, 2])
        var edge: CGFloat = 0
        for placement in placements {
            XCTAssertEqual(edge + placement.leadingGap, placement.minX, accuracy: 0.0001)
            edge = placement.minX + placement.cellWidth
        }
    }

    // MARK: - Spans

    func test_landscapeSpansTwoColumnsAtItsOwnRatio() {
        let columns = metrics(width: 361)
        let rows = Policy.rows(for: [entry("l", landscape)], metrics: columns)

        let placement = rows[0].placements[0]
        XCTAssertEqual(placement.span, 2)
        XCTAssertEqual(placement.cellWidth, 2 * columns.cardWidth + columns.spacing, accuracy: 0.0001)
        XCTAssertEqual(placement.posterSize.height, placement.cellWidth * 9 / 16, accuracy: 0.01)
    }

    func test_portraitPosterTakesOneColumnAtThePosterRatio() {
        let columns = metrics(width: 361)
        let rows = Policy.rows(for: [entry("p", portrait)], metrics: columns)

        let placement = rows[0].placements[0]
        XCTAssertEqual(placement.span, 1)
        XCTAssertEqual(placement.cellWidth, columns.cardWidth, accuracy: 0.0001)
        XCTAssertEqual(placement.posterSize.height, columns.cardWidth * 1.5, accuracy: 0.01)
    }

    func test_landscapeOnlyRowUsesTheLandscapeHeight() {
        let columns = metrics(width: 361)
        let wide = Policy.Artwork.landscape(aspectRatio: 2.0)
        let rows = Policy.rows(for: [entry("l", wide)], metrics: columns)

        let cellWidth = 2 * columns.cardWidth + columns.spacing
        XCTAssertEqual(rows[0].posterAreaHeight, cellWidth / 2.0, accuracy: 0.01)
    }

    func test_mixedRowUsesTheTallestPosterForEveryArtworkSlot() {
        let columns = metrics(width: 500)
        let rows = Policy.rows(for: [entry("p", portrait), entry("l", landscape)], metrics: columns)

        XCTAssertEqual(rows.count, 1)
        let portraitHeight = columns.cardWidth * 1.5
        XCTAssertEqual(rows[0].posterAreaHeight, portraitHeight, accuracy: 0.01)
        XCTAssertGreaterThan(rows[0].placements[0].posterSize.height, rows[0].placements[1].posterSize.height)
    }

    // MARK: - Row packing

    func test_landscapeThatDoesNotFitStartsTheNextRow() {
        let columns = metrics(width: 361)
        let rows = Policy.rows(
            for: [entry("p", portrait), entry("l1", landscape), entry("l2", landscape)],
            metrics: columns
        )

        XCTAssertEqual(rows.map(ids), [["p"], ["l1"], ["l2"]])
    }

    func test_noRowSpansMoreColumnsThanTheGridHas() {
        for width in [CGFloat(200), 361, 500, 681, 1000] {
            let columns = metrics(width: width)
            let rows = Policy.rows(for: seedSeventeenMix(), metrics: columns)

            for row in rows {
                let spanTotal = row.placements.reduce(0) { $0 + $1.span }
                XCTAssertLessThanOrEqual(spanTotal, columns.columnCount, "width \(width)")
            }
        }
    }

    func test_lookaheadFillsASingleFreeColumnWithTheFollowingPoster() {
        let columns = metrics(width: 500)
        XCTAssertEqual(columns.columnCount, 3)

        let rows = Policy.rows(
            for: [entry("a", portrait), entry("b", portrait), entry("c", landscape), entry("d", portrait)],
            metrics: columns
        )

        XCTAssertEqual(rows.map(ids), [["a", "b", "d"], ["c"]])
        XCTAssertEqual(rows[0].placements.map(\.column), [0, 1, 2])
        XCTAssertEqual(rows[1].placements[0].column, 0)
    }

    func test_lookaheadDoesNotMoveALandscapeCardAheadOfAnotherLandscapeCard() {
        let columns = metrics(width: 500)
        let rows = Policy.rows(
            for: [entry("a", portrait), entry("b", portrait), entry("c", landscape), entry("d", landscape)],
            metrics: columns
        )

        XCTAssertEqual(rows.map(ids), [["a", "b"], ["c"], ["d"]])
    }

    func test_lookaheadOnlyConsidersTheVeryNextItem() {
        let columns = metrics(width: 500)
        XCTAssertEqual(columns.columnCount, 3)

        let rows = Policy.rows(
            for: [
                entry("a", portrait), entry("b", portrait), entry("c", landscape), entry("d", landscape),
                entry("e", portrait),
            ],
            metrics: columns
        )

        // c doesn't fit beside a and b, and the item after it (d) is landscape, so row one keeps its free column; e,
        // further on, is not pulled forward. e is the item right after d, so it fills the column beside c.
        XCTAssertEqual(rows.map(ids), [["a", "b"], ["c", "e"], ["d"]])
    }

    func test_sortedOrderIsKeptWithoutALookahead() {
        let columns = metrics(width: 361)
        let rows = Policy.rows(
            for: (1 ... 5).map { entry("p\($0)", portrait) },
            metrics: columns
        )

        XCTAssertEqual(rows.map(ids), [["p1", "p2"], ["p3", "p4"], ["p5"]])
    }

    // MARK: - The seed-17 mix

    func test_seedSeventeenMixFillsEveryRowAtTwoColumns() {
        let columns = metrics(width: 361)
        XCTAssertEqual(columns.columnCount, 2)

        let rows = Policy.rows(for: seedSeventeenMix(), metrics: columns)

        XCTAssertEqual(rows.map(ids), [
            ["item-0", "item-1"],
            ["item-2"],
            ["item-3", "item-4"],
            ["item-5"],
            ["item-6", "item-7"],
            ["item-8"],
            ["item-9"],
        ])
        // Every row but the last is full: the landscape cards span both columns.
        for row in rows.dropLast() {
            XCTAssertEqual(row.placements.reduce(0) { $0 + $1.span }, 2)
        }
    }

    func test_seedSeventeenMixLeavesNoRaggedRowAtThreeColumns() {
        let columns = metrics(width: 500)
        XCTAssertEqual(columns.columnCount, 3)

        let rows = Policy.rows(for: seedSeventeenMix(), metrics: columns)

        XCTAssertEqual(rows.map(ids), [
            ["item-0", "item-1", "item-3"],
            ["item-2", "item-4"],
            ["item-5", "item-6"],
            ["item-7", "item-8"],
            ["item-9"],
        ])
        for row in rows.dropLast() {
            XCTAssertEqual(row.placements.reduce(0) { $0 + $1.span }, 3)
        }
    }

    // MARK: - Edge cases

    func test_aMixedListLeavesAColumnEmptyOnlyWhenTheNextDownloadIsWide() {
        // A mixed list stays on poster columns. On three columns, l1 leaves one free column and the item after l2 is
        // wide too, so that column stays empty. l2 leaves one free column and the item after l3 is a poster, which
        // fills it.
        let columns = metrics(width: 500)
        let rows = Policy.rows(
            for: [entry("l1", landscape), entry("l2", landscape), entry("l3", landscape), entry("p", portrait)],
            metrics: columns
        )

        XCTAssertEqual(rows.map(ids), [["l1"], ["l2", "p"], ["l3"]])
        XCTAssertEqual(rows.map { $0.placements.map(\.span) }, [[2], [2, 1], [2]])
    }

    func test_oneColumnClampsTheLandscapeSpanToOne() {
        let columns = metrics(width: 200)
        XCTAssertEqual(columns.columnCount, 1)

        let rows = Policy.rows(for: [entry("l", landscape), entry("p", portrait)], metrics: columns)

        XCTAssertEqual(rows.map(ids), [["l"], ["p"]])
        XCTAssertEqual(rows[0].placements[0].span, 1)
        XCTAssertEqual(rows[0].placements[0].cellWidth, columns.cardWidth, accuracy: 0.0001)
    }

    func test_emptyInputGivesNoRows() {
        XCTAssertTrue(Policy.rows(for: [], metrics: metrics(width: 361)).isEmpty)
    }

    func test_rowIdentityIsTheFirstDownloadsID() {
        let rows = Policy.rows(
            for: [entry("first", portrait), entry("second", portrait), entry("third", portrait)],
            metrics: metrics(width: 361)
        )

        XCTAssertEqual(rows.map(\.id), ["first", "third"])
    }

    func test_noRowIsTallerThanThePortraitHeightForTheSameMetrics() {
        for width in [CGFloat(361), 500, 681, 1000] {
            let columns = metrics(width: width)
            let portraitHeight = columns.cardWidth / DownloadsArtworkLayoutPolicy.portraitAspectRatio
            let rows = Policy.rows(for: seedSeventeenMix(), metrics: columns)

            for row in rows {
                XCTAssertLessThanOrEqual(row.posterAreaHeight, portraitHeight + 0.01, "width \(width)")
            }
        }
    }

    // MARK: - Columns

    func test_posterColumnsFillTheWidthWhenTwoOrMoreFit() {
        // iPhone SE, 17 and 17 Pro; the 414 to 440pt iPhones; Stage Manager and Split View sizes; iPad mini, 11-inch
        // and A16 iPads in portrait; the 13-inch iPad in both orientations. Each card is rounded down to a whole
        // point, so a full row may fall short by under a point a column.
        let widths: [CGFloat] = [343, 361, 370, 382, 388, 396, 398, 408, 468, 635, 712, 788, 802, 1000, 1148, 1344]
        for width in widths {
            let columns = metrics(width: width)
            XCTAssertGreaterThanOrEqual(columns.columnCount, 2, "width \(width)")
            XCTAssertGreaterThanOrEqual(columns.cardWidth, Policy.minimumPosterWidth, "width \(width)")
            XCTAssertLessThan(width - columns.contentWidth, CGFloat(columns.columnCount), "width \(width)")
        }
    }

    func test_aPhoneInPortraitKeepsTwoLargePosters() {
        for width: CGFloat in [343, 370, 388, 408] {
            XCTAssertEqual(metrics(width: width).columnCount, 2, "width \(width)")
        }
        XCTAssertEqual(metrics(width: 408).cardWidth, 198)
    }

    func test_aWindowTooNarrowForTwoLargePostersUsesTheLibraryPosterColumns() {
        // A Slide Over or one-third Split View window: two library posters, not one large poster with space beside it.
        let columns = metrics(width: 288)

        XCTAssertEqual(columns.columnCount, 2)
        XCTAssertEqual(columns.cardWidth, 138)
        XCTAssertLessThan(288 - columns.contentWidth, 2)
    }

    func test_aPhoneHeldSidewaysUsesTheLibraryPosterColumns() {
        // iPhone 17 Pro in landscape: 874 minus the side insets and margins. Large posters would run under the tab
        // bar, so the grid uses the library's poster minimum, as Browse does.
        let compact = Policy.posterMetrics(availableWidth: 718, heightIsCompact: true)

        XCTAssertEqual(compact.columnCount, 6)
        XCTAssertEqual(compact.cardWidth, 109)
        XCTAssertLessThan(compact.cardWidth / DownloadsArtworkLayoutPolicy.portraitAspectRatio, 170)
        XCTAssertGreaterThan(metrics(width: 718).cardWidth, compact.cardWidth)
    }

    func test_allLandscapeDownloadsUseTheLibraryThumbnailColumns() {
        let videos = (1 ... 7).map { entry("l\($0)", landscape) }
        // A phone in portrait and the widths where poster columns are odd (3, 5 and 7 columns).
        for width: CGFloat in [361, 500, 802, 1148] {
            let columns = Policy.columns(for: videos, availableWidth: width, heightIsCompact: false)
            XCTAssertEqual(
                columns.metrics,
                LibraryCardLayoutPolicy.gridMetrics(availableWidth: width, usesLandscapeCards: true),
                "width \(width)"
            )
            XCTAssertEqual(columns.landscapeSpan, 1, "width \(width)")

            // Every row but the last is full.
            let rows = Policy.rows(for: videos, columns: columns)
            for row in rows.dropLast() {
                XCTAssertEqual(row.placements.count, columns.metrics.columnCount, "width \(width)")
            }
        }
    }

    func test_allLandscapeListShowsTwoThumbnailsPerRowOnAPhone() {
        let videos = (1 ... 3).map { entry("l\($0)", landscape) }
        let columns = Policy.columns(for: videos, availableWidth: 361, heightIsCompact: false)

        XCTAssertEqual(Policy.rows(for: videos, columns: columns).map(ids), [["l1", "l2"], ["l3"]])
    }

    func test_onePortraitDownloadKeepsPosterColumns() {
        let mixed = [entry("l1", landscape), entry("l2", landscape), entry("p", portrait)]
        let columns = Policy.columns(for: mixed, availableWidth: 361, heightIsCompact: false)

        XCTAssertEqual(columns.metrics, metrics(width: 361))
        XCTAssertEqual(columns.landscapeSpan, 2)
    }

    func test_noDownloadsUsePosterColumns() {
        let columns = Policy.columns(for: [], availableWidth: 361, heightIsCompact: false)

        XCTAssertEqual(columns.metrics, metrics(width: 361))
    }

    // MARK: - Artwork shape

    func test_movieWithAWideImageIsLandscapeAtTheImageRatio() {
        // Fixed here as 16:9, the Downloads range's minimum.
        XCTAssertEqual(
            Policy.artwork(for: .portrait, imageSize: CGSize(width: 720, height: 405)),
            .landscape(aspectRatio: 16.0 / 9.0)
        )
        // A wider image keeps its own ratio within the range.
        XCTAssertEqual(
            Policy.artwork(for: .portrait, imageSize: CGSize(width: 1000, height: 500)),
            .landscape(aspectRatio: 2.0)
        )
    }

    func test_clipWithAPortraitImageIsLandscape() {
        XCTAssertEqual(
            Policy.artwork(for: .landscape, imageSize: CGSize(width: 480, height: 720)),
            .landscape(aspectRatio: 16.0 / 9.0)
        )
    }

    func test_moviesWithAPortraitOrMissingImageStayPortrait() {
        XCTAssertEqual(Policy.artwork(for: .portrait, imageSize: CGSize(width: 480, height: 720)), .portrait)
        XCTAssertEqual(Policy.artwork(for: .portrait, imageSize: nil), .portrait)
    }

    func test_landscapeStyleWithoutAnImageIsLandscape() {
        XCTAssertEqual(Policy.artwork(for: .landscape, imageSize: nil), .landscape(aspectRatio: 16.0 / 9.0))
    }
}
