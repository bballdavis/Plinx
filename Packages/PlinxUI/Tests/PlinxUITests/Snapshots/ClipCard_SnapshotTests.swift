// ─────────────────────────────────────────────────────────────────────────────
// ClipCard_SnapshotTests.swift — landscape cards for clips and other videos
// (docs/product/design-system-consolidation.md, step 6).
//
// Plex clips and "Other Videos" libraries must render the 16:9 landscape
// shape, never the 2:3 poster. These also pin the download badges, which only
// iPhone and iPad show. Baselines live in __Snapshots__/ClipCard_SnapshotTests/.
// ─────────────────────────────────────────────────────────────────────────────

#if canImport(XCTest) && canImport(UIKit)
import XCTest
import SnapshotTesting
import SwiftUI
@testable import PlinxUI

@MainActor
final class ClipCard_SnapshotTests: PlinxSnapshotTestCase {
    private static let size = CGSize(width: 240, height: 180)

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

    /// Landscape geometry: wider than tall, with the title and the source.
    func test_clipCard_landscape() {
        assertCard(ContentTypeFixtures.clipCard(), named: "landscape")
    }

    /// A long title truncates on one line.
    func test_clipCard_longTitle() {
        assertCard(
            ContentTypeFixtures.clipCard(title: "Baby Animals Learning to Walk for the Very First Time"),
            named: "long-title"
        )
    }

    /// Progress on a landscape card.
    func test_clipCard_withProgress() {
        assertCard(ContentTypeFixtures.clipCard(progress: 0.6), named: "progress")
    }

    /// Download badges: kept on the device, and downloading.
    func test_clipCard_downloadBadges() {
        assertCard(ContentTypeFixtures.clipCard(badge: .downloaded), named: "downloaded")
        assertCard(ContentTypeFixtures.clipCard(badge: .downloading(0.35)), named: "downloading")
    }

    /// A poster and a landscape card side by side: the shapes must not swap.
    func test_posterBesideLandscape() {
        let pair = HStack(alignment: .top, spacing: 12) {
            ContentTypeFixtures.movieCard()
            ContentTypeFixtures.clipCard()
        }
        assertCard(pair, named: "poster-beside-landscape", size: CGSize(width: 362, height: 250))
    }
}
#endif
