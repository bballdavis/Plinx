@testable import Plinx
import XCTest

/// The download options sheet (Quality, versions, tracks) explains a missing connection in plain words instead of
/// the system's error text ("The operation couldn't be completed. (Plinx.PlexAPIError error 5.)").
@MainActor
final class DownloadOptionsErrorMessageTests: XCTestCase {
    private let offline = "Download options need a connection to the server. Try again when you’re back online."

    func test_noConnectionReadsAsOffline() {
        XCTAssertEqual(DownloadOptionsViewModel.message(for: PlexAPIError.missingConnection), offline)
        XCTAssertEqual(DownloadOptionsViewModel.message(for: PlexAPIError.unreachableServer), offline)
        XCTAssertEqual(DownloadOptionsViewModel.message(for: URLError(.notConnectedToInternet)), offline)
        XCTAssertEqual(DownloadOptionsViewModel.message(for: URLError(.timedOut)), offline)
        XCTAssertEqual(DownloadOptionsViewModel.message(for: JellyfinAPIError.serverUnreachable), offline)
        XCTAssertFalse(DownloadOptionsViewModel.message(for: PlexAPIError.missingConnection).contains("PlexAPIError"))
    }

    func test_otherErrorsKeepTheirDescription() {
        let error = PlexAPIError.requestFailed(statusCode: 500)
        XCTAssertEqual(DownloadOptionsViewModel.message(for: error), error.localizedDescription)
    }
}
