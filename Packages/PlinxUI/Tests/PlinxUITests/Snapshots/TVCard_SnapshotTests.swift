// ─────────────────────────────────────────────────────────────────────────────
// TVCard_SnapshotTests.swift — poster cards for shows and episodes
// (docs/product/design-system-consolidation.md, step 6).
//
// Shows carry the unwatched count badge; episodes carry the watch progress
// capsule inset 10 points from the artwork's bottom edge, clamped to a full
// bar, and up to two metadata lines. Baselines live in
// __Snapshots__/TVCard_SnapshotTests/.
// ─────────────────────────────────────────────────────────────────────────────

#if canImport(XCTest) && canImport(UIKit)
import XCTest
import SnapshotTesting
import SwiftUI
@testable import PlinxUI

@MainActor
final class TVCard_SnapshotTests: PlinxSnapshotTestCase {
    private static let size = CGSize(width: 150, height: 260)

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

    /// A show with episodes left shows the count in a capsule.
    func test_tvShowCard_unwatchedCount() {
        assertCard(ContentTypeFixtures.tvCard(badge: .unwatched(12)), named: "unwatched-count")
    }

    /// A show without a badge or progress.
    func test_tvShowCard_noBadgeNoProgress() {
        assertCard(ContentTypeFixtures.tvCard(title: "Sesame Street", subtitle: "54 Seasons"), named: "plain")
    }

    /// The title and two metadata lines, each on one line.
    func test_episodeCard_threeLabelLines() {
        assertCard(
            ContentTypeFixtures.card(.poster, title: "Bluey", metadata: ["Sleepytime", "S2 · E26"], progress: 0.3),
            named: "three-lines"
        )
    }

    /// 45% progress fills a little under half the capsule.
    func test_episodeCard_withProgress() {
        assertCard(ContentTypeFixtures.episodeCard(progress: 0.45), named: "progress-45pct")
    }

    /// Progress over 1 draws a full capsule and never overflows.
    func test_episodeCard_clampedProgress() {
        assertCard(ContentTypeFixtures.episodeCard(progress: 1.5), named: "progress-clamped")
    }

    /// Zero progress draws no capsule.
    func test_episodeCard_zeroProgress_noBar() {
        assertCard(ContentTypeFixtures.episodeCard(progress: 0), named: "progress-zero")
    }
}
#endif
