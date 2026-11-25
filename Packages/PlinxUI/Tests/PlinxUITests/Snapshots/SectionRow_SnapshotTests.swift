// ─────────────────────────────────────────────────────────────────────────────
// SectionRow_SnapshotTests.swift — Home's section rows on iPhone
// (docs/product/design-system-consolidation.md, step 6).
//
// A section is a bold title over a strip of cards. Rows catch what only shows
// when cards sit side by side: spacing, label widths, mixed badges and the
// poster or landscape shape a section uses.
//
//   - "moviesAndTV"  → 110pt posters, movies and shows interleaved
//   - "otherVideos"  → 200pt LANDSCAPE cards (clip / YouTube libraries)
//
// SimulatedSectionRow (TestFixtures.swift) mirrors Home's row. Baselines live
// in __Snapshots__/SectionRow_SnapshotTests/.
// ─────────────────────────────────────────────────────────────────────────────

#if canImport(XCTest) && canImport(UIKit)
import XCTest
import SnapshotTesting
import SwiftUI
@testable import PlinxUI

@MainActor
final class SectionRow_SnapshotTests: PlinxSnapshotTestCase {
    private func assertRow(_ row: SimulatedSectionRow, named name: String, file: StaticString = #filePath, testName: String = #function, line: UInt = #line) {
        let size = CGSize(width: row.layout == .landscape ? 900 : 540, height: row.layout == .landscape ? 220 : 290)
        assertSnapshot(
            of: CardSnapshotHost.controller(row, size: size),
            as: .image(perceptualPrecision: 0.98, size: size),
            named: name,
            file: file,
            testName: testName,
            line: line
        )
    }

    func test_moviesAndTVSection_posterCards() {
        assertRow(
            SimulatedSectionRow(title: "Recently Added", cards: ContentTypeFixtures.mixedMoviesAndTV, layout: .portrait),
            named: "movies-and-tv"
        )
    }

    func test_tvOnlySection_badges() {
        assertRow(
            SimulatedSectionRow(title: "TV Shows", cards: ContentTypeFixtures.tvShowCards, layout: .portrait),
            named: "tv-only"
        )
    }

    /// The "Other Videos" (clip) section must draw landscape cards, not posters.
    func test_otherVideosSection_landscapeCards() {
        assertRow(
            SimulatedSectionRow(title: "Other Videos", cards: ContentTypeFixtures.clipCards, layout: .landscape),
            named: "other-videos"
        )
    }

    func test_episodesSection_progress() {
        assertRow(
            SimulatedSectionRow(title: "Continue Watching", cards: ContentTypeFixtures.episodeCards, layout: .portrait),
            named: "episodes"
        )
    }
}
#endif
