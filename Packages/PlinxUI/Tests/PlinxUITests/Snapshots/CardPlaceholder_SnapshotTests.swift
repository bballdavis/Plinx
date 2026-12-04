// ─────────────────────────────────────────────────────────────────────────────
// CardPlaceholder_SnapshotTests.swift — the card's loading footprint and its
// no-artwork tiles (docs/product/design-system-consolidation.md, step 6).
//
// `PlinxMediaCard.placeholder` keeps a card's footprint while its page loads:
// the artwork block and two label bars in `surfaceSubtle` (it replaced the
// upstream skeleton cards and the library placeholder). The artwork
// placeholder (a 20% white type glyph on `surfaceSubtle`) and the title-only
// tile (for Seerr titles while its image proxy is off) stand in for artwork.
// Baselines live in __Snapshots__/CardPlaceholder_SnapshotTests/.
// ─────────────────────────────────────────────────────────────────────────────

#if canImport(XCTest) && canImport(UIKit)
import XCTest
import SnapshotTesting
import SwiftUI
@testable import PlinxUI

@MainActor
final class CardPlaceholder_SnapshotTests: PlinxSnapshotTestCase {
    private func assertView(_ view: some View, size: CGSize, named name: String, file: StaticString = #filePath, testName: String = #function, line: UInt = #line) {
        assertSnapshot(
            of: CardSnapshotHost.controller(view.padding(20), size: size),
            as: .image(perceptualPrecision: 0.98, size: size),
            named: name,
            file: file,
            testName: testName,
            line: line
        )
    }

    /// The placeholder has the card's footprint: same artwork size, label bars the height of the labels.
    func test_placeholder_matchesCardFootprint() {
        let row = HStack(alignment: .top, spacing: 12) {
            ContentTypeFixtures.movieCard()
            PlinxMediaCard.placeholder(shape: .poster, width: 110)
            PlinxMediaCard.placeholder(shape: .poster, width: 110, showsLabels: false)
        }
        assertView(row, size: CGSize(width: 400, height: 250), named: "poster")
    }

    func test_placeholder_landscape() {
        assertView(PlinxMediaCard.placeholder(shape: .landscape, width: 200), size: CGSize(width: 240, height: 180), named: "landscape")
    }

    /// Artwork stand-ins: the type glyph placeholder and the title-only tile.
    func test_artworkStandIns() {
        let row = HStack(alignment: .top, spacing: 12) {
            ContentTypeFixtures.card(.poster, title: "Moana", metadata: ["2016"], rating: "PG")
            PlinxMediaCard(shape: .poster, width: 110, title: "Moana", metadata: ["2016"], rating: "PG", status: .ask) {
                PlinxCardTitleTile(title: "Moana")
            }
            PlinxMediaCard(shape: .poster, width: 110, title: "Bluey", metadata: ["2018"], rating: "TV-Y", status: .watch) {
                PlinxCardTitleTile(title: "Bluey")
            }
        }
        assertView(row, size: CGSize(width: 400, height: 270), named: "stand-ins")
    }

    /// Every Discover status line under the artwork; only Watch uses the accent.
    func test_statusLines() {
        let column = VStack(alignment: .leading, spacing: 10) {
            ForEach(PlinxCardStatus.allCases, id: \.self) { status in
                PlinxCardStatusLine(status: status)
            }
        }
        assertView(column, size: CGSize(width: 200, height: 200), named: "status-lines")
    }
}
#endif
