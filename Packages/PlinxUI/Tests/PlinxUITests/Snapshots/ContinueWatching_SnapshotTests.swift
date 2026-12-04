// ─────────────────────────────────────────────────────────────────────────────
// ContinueWatching_SnapshotTests.swift — the Continue Watching row
// (docs/product/design-system-consolidation.md, step 6).
//
// Home's Continue Watching row draws landscape cards, 200 points wide on
// iPhone, with the watch progress and no watched badge (MediaItemCard drops
// it; MediaItemCardModelTests covers that rule). The progress capsule fills
// in proportion, clamps at a full bar and is absent without progress.
// Baselines live in __Snapshots__/ContinueWatching_SnapshotTests/.
// ─────────────────────────────────────────────────────────────────────────────

#if canImport(XCTest) && canImport(UIKit)
import XCTest
import SnapshotTesting
import SwiftUI
@testable import PlinxUI

@MainActor
final class ContinueWatching_SnapshotTests: PlinxSnapshotTestCase {
    private static let size = CGSize(width: 240, height: 200)

    private func card(_ progress: Double?) -> FixtureCard {
        ContentTypeFixtures.card(.landscape, title: "Bluey", metadata: ["Stories", "S3 · E12 · 12 min left"], progress: progress)
    }

    private func assertCard(_ card: some View, named name: String, size: CGSize = size, file: StaticString = #filePath, testName: String = #function, line: UInt = #line) {
        assertSnapshot(
            of: CardSnapshotHost.controller(card.padding(20), size: size),
            as: .image(perceptualPrecision: 0.98, size: size),
            named: name,
            file: file,
            testName: testName,
            line: line
        )
    }

    func test_continueWatching_progressSteps() {
        assertCard(card(0.45), named: "progress-45pct")
        assertCard(card(0.67), named: "progress-67pct")
        assertCard(card(0.9), named: "progress-90pct")
        assertCard(card(1.0), named: "progress-100pct")
    }

    func test_continueWatching_overflowProgress_clamps() {
        assertCard(card(1.5), named: "progress-clamped")
    }

    func test_continueWatching_nilProgress_noBar() {
        assertCard(card(nil), named: "no-progress")
    }

    /// Three cards in a row at Home's 12-point spacing.
    func test_continueWatchingRow() {
        let row = HStack(alignment: .top, spacing: 12) {
            ContentTypeFixtures.card(.landscape, title: "Bluey", metadata: ["S3 · E12"], progress: 0.45)
            ContentTypeFixtures.card(.landscape, title: "PAW Patrol", metadata: ["S4 · E2"], progress: 0.67)
            ContentTypeFixtures.card(.landscape, title: "Peppa Pig", metadata: ["S2 · E6"], progress: 0.15)
        }
        assertCard(row, named: "row", size: CGSize(width: 664, height: 200))
    }
}
#endif
