import PlinxUI
import XCTest
@testable import Plinx

/// Go to Downloads on a kid's offline state (`OfflineUnavailableView`): the root offers the action only while the
/// profile has downloads, and the offline state draws the button only when it is offered.
@MainActor
final class GoToDownloadsActionTests: XCTestCase {
    func test_rootOffersNoActionWithoutDownloads() {
        XCTAssertNil(GoToDownloadsAction.forRoot(hasDownloads: false) {})
    }

    func test_rootActionSwitchesToDownloads() throws {
        var switched = 0
        let action = try XCTUnwrap(GoToDownloadsAction.forRoot(hasDownloads: true) { switched += 1 })

        action()

        XCTAssertEqual(switched, 1)
    }

    func test_offlineStateShowsGoToDownloadsOnlyWhenOffered() {
        XCTAssertFalse(OfflineUnavailableView.state(goToDownloads: nil).showsDownloads)
        XCTAssertTrue(OfflineUnavailableView.state(goToDownloads: GoToDownloadsAction {}).showsDownloads)
    }

    func test_offlineStateNeverOffersRetry() {
        XCTAssertFalse(OfflineUnavailableView.state(goToDownloads: GoToDownloadsAction {}).showsRetry)
    }

    func test_offlineStateWithoutDownloadsFromTheRoot() {
        let action = GoToDownloadsAction.forRoot(hasDownloads: false) {}
        XCTAssertFalse(OfflineUnavailableView.state(goToDownloads: action).showsDownloads)
    }
}
