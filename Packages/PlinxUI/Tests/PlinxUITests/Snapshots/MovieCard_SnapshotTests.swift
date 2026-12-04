// ─────────────────────────────────────────────────────────────────────────────
// MovieCard_SnapshotTests.swift — poster cards for movies
// (docs/product/design-system-consolidation.md, step 6).
//
// Movies use the poster shape (2:3) with the title and the year. These pin the
// card the app draws through MediaItemCard: the artwork placeholder, the white
// hairline, the watched badge, the rating chip and one-line labels on the dark
// shell. Layer snapshots do not render system materials, and the package has
// no tint, so the accent resolves to the system accent. Baselines live in
// __Snapshots__/MovieCard_SnapshotTests/; missing ones are recorded on the
// first run (which then fails once).
// ─────────────────────────────────────────────────────────────────────────────

#if canImport(XCTest) && canImport(UIKit)
import XCTest
import SnapshotTesting
import SwiftUI
@testable import PlinxUI

@MainActor
final class MovieCard_SnapshotTests: PlinxSnapshotTestCase {
    private static let size = CGSize(width: 150, height: 250)

    private func assertCard(_ card: FixtureCard, named name: String, file: StaticString = #filePath, testName: String = #function, line: UInt = #line) {
        assertSnapshot(
            of: CardSnapshotHost.controller(card.padding(20), size: Self.size),
            as: .image(perceptualPrecision: 0.98, size: Self.size),
            named: name,
            file: file,
            testName: testName,
            line: line
        )
    }

    /// Poster geometry, placeholder artwork, the title and the year.
    func test_movieCard_withYear() {
        assertCard(ContentTypeFixtures.movieCard(), named: "with-year")
    }

    /// A long title stays on one line and truncates.
    func test_movieCard_longTitle_truncates() {
        assertCard(
            ContentTypeFixtures.movieCard(title: "Spirit Untamed: The Extra Long Director's Edition"),
            named: "long-title"
        )
    }

    /// Without metadata only the title shows.
    func test_movieCard_noMetadata() {
        assertCard(ContentTypeFixtures.movieCard(subtitle: nil), named: "no-metadata")
    }

    /// A watched movie shows the checkmark badge at the top trailing corner.
    func test_movieCard_watchedBadge() {
        assertCard(ContentTypeFixtures.movieCard(badge: .watched), named: "watched")
    }

    /// The US rating chip sits at the bottom leading corner, above any progress.
    func test_movieCard_ratingChip() {
        assertCard(ContentTypeFixtures.movieCard(rating: "PG"), named: "rating")
        assertCard(ContentTypeFixtures.movieCard(progress: 0.4, rating: "G"), named: "rating-with-progress")
    }
}
#endif
