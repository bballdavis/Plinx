// ─────────────────────────────────────────────────────────────────────────────
// StateView_SnapshotTests.swift — PlinxStateView in each kind
// (docs/product/design-system-consolidation.md, step 7).
//
// One static glyph on a `surfaceSubtle` circle, the title and the message;
// Try again only on errors and Go to Downloads only offline. The view has no
// animation at all, so Reduce Motion renders the same picture. The package
// has no tint, so the accent resolves to the system accent. Baselines live in
// __Snapshots__/StateView_SnapshotTests/; missing ones are recorded on the
// first run (which then fails once).
// ─────────────────────────────────────────────────────────────────────────────

#if canImport(XCTest) && canImport(UIKit)
import XCTest
import SnapshotTesting
import SwiftUI
@testable import PlinxUI

@MainActor
final class StateView_SnapshotTests: PlinxSnapshotTestCase {
    private static let size = CGSize(width: 390, height: 480)

    private func assertState(_ view: PlinxStateView, named name: String, file: StaticString = #filePath, testName: String = #function, line: UInt = #line) {
        assertSnapshot(
            of: CardSnapshotHost.controller(view.frame(maxHeight: .infinity), size: Self.size),
            as: .image(perceptualPrecision: 0.98, size: Self.size),
            named: name,
            file: file,
            testName: testName,
            line: line
        )
    }

    func test_empty() {
        assertState(PlinxStateView(.empty), named: "empty")
    }

    func test_error_withRetry() {
        assertState(PlinxStateView(.error, onRetry: {}), named: "error")
    }

    func test_offline_withDownloads() {
        assertState(PlinxStateView(.offline, onGoToDownloads: {}), named: "offline")
    }

    func test_unavailable_ignoresCallerCopy() {
        assertState(PlinxStateView(.unavailable, title: "Secret Movie", onRetry: {}), named: "unavailable")
    }

    /// A retry handed to a non-error state draws nothing.
    func test_empty_ignoresRetry() {
        assertState(PlinxStateView(.empty, title: "No Requests Yet", message: "Videos you ask for appear here.", onRetry: {}), named: "empty-custom")
    }
}
#endif
