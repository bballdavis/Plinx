#if canImport(XCTest) && canImport(UIKit)
import UIKit
import XCTest

/// Base class of the snapshot suites.
///
/// Every reference image is recorded at 3x on an iPhone simulator (`./scripts/ui_tests.sh --snapshots` and
/// `--record` use iPhone 17 Pro Max). A 2x simulator, such as an iPad, renders every image at two thirds of the
/// reference size, so the suites skip there with a reason instead of failing on size alone.
@MainActor
class PlinxSnapshotTestCase: XCTestCase {
    static let referenceScale: CGFloat = 3

    override func setUpWithError() throws {
        try super.setUpWithError()
        let scale = UIGraphicsImageRendererFormat.preferred().scale
        try XCTSkipUnless(
            scale == Self.referenceScale,
            "Snapshot references are recorded at 3x and this simulator renders at \(scale)x: run the PlinxUI tests on a 3x iPhone simulator."
        )
    }
}
#endif
