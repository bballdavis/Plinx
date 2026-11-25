// ─────────────────────────────────────────────────────────────────────────────
// CardFocus_SnapshotTests.swift — the Apple TV card focus on the shared card
// (docs/product/design-system-consolidation.md, step 6).
//
// `plinxCardFocus` draws a 4-point accent ring just outside the artwork, an
// accent glow and a 1.08 scale, on the artwork only: the labels stay white
// and do not move, because the label spacing reserves the halo. The modifier
// is the same on every platform, so this iOS suite renders it with
// `isFocused` passed in (Apple TV's label gap is checked by
// PlinxMediaCardTests). Baselines live in __Snapshots__/CardFocus_SnapshotTests/.
// ─────────────────────────────────────────────────────────────────────────────

#if canImport(XCTest) && canImport(UIKit)
import XCTest
import SnapshotTesting
import SwiftUI
@testable import PlinxUI

@MainActor
final class CardFocus_SnapshotTests: PlinxSnapshotTestCase {
    private static let size = CGSize(width: 420, height: 280)

    private func assertPair(_ resting: some View, _ focused: some View, named name: String, file: StaticString = #filePath, testName: String = #function, line: UInt = #line) {
        let pair = HStack(alignment: .top, spacing: 40) {
            resting
            focused
        }
        .padding(30)
        assertSnapshot(
            of: CardSnapshotHost.controller(pair, size: Self.size),
            as: .image(perceptualPrecision: 0.98, size: Self.size),
            named: name,
            file: file,
            testName: testName,
            line: line
        )
    }

    func test_posterFocus_ringOutsideArtwork_labelsStay() {
        assertPair(
            ContentTypeFixtures.card(.poster, title: "Moana", metadata: ["2016"], width: 130, badge: .unwatched(3)),
            ContentTypeFixtures.card(.poster, title: "Moana", metadata: ["2016"], width: 130, badge: .unwatched(3), isFocused: true),
            named: "poster"
        )
    }

    func test_landscapeFocus_withProgress() {
        assertPair(
            ContentTypeFixtures.card(.landscape, title: "The Big Race", metadata: ["S2 · E4"], width: 150, progress: 0.4),
            ContentTypeFixtures.card(.landscape, title: "The Big Race", metadata: ["S2 · E4"], width: 150, progress: 0.4, isFocused: true),
            named: "landscape"
        )
    }

    func test_folderFocus() {
        assertPair(
            PlinxMediaCard.folder(title: "Holiday Specials", width: 130),
            PlinxMediaCard.folder(title: "Holiday Specials", width: 130, isFocused: true),
            named: "folder"
        )
    }
}
#endif
