import PlinxUI
import XCTest
@testable import Plinx

/// The Downloads poster on the shared card (`PlinxMediaCard`): a kept download shows the downloaded badge, and a
/// running transfer shows its progress in the card's capsule instead.
final class DownloadPosterCardModelTests: XCTestCase {
    private let server = ServerIdentity(provider: .plex, id: "server-a")

    func test_completedDownloadShowsTheDownloadedBadgeAndNoProgress() {
        let item = makeItem(status: .completed, progress: 1)

        XCTAssertEqual(DownloadPosterCardModel.badge(for: item), .downloaded)
        XCTAssertNil(DownloadPosterCardModel.progress(for: item))
    }

    func test_runningDownloadShowsItsProgressAndNoBadge() {
        let item = makeItem(status: .downloading, progress: 0.4)

        XCTAssertNil(DownloadPosterCardModel.badge(for: item))
        XCTAssertEqual(try XCTUnwrap(DownloadPosterCardModel.progress(for: item)), 0.4, accuracy: 0.0001)
    }

    func test_preparingDownloadShowsTheServersPreparationProgress() {
        let item = makeItem(status: .preparing, progress: 0.25)

        XCTAssertEqual(try XCTUnwrap(DownloadPosterCardModel.progress(for: item)), 0.25, accuracy: 0.0001)
    }

    func test_queuedOrUnknownLengthTransferDrawsNoProgress() {
        XCTAssertNil(DownloadPosterCardModel.progress(for: makeItem(status: .queued, progress: 0)))
        // A live transcode sends no length; the status line shows what has arrived instead.
        XCTAssertNil(
            DownloadPosterCardModel.progress(
                for: makeItem(status: .downloading, progress: 0, bytesWritten: 2_048, totalBytes: 0)
            )
        )
    }

    func test_failedDownloadShowsNeitherBadgeNorProgress() {
        let item = makeItem(status: .failed, progress: 0.6)

        XCTAssertNil(DownloadPosterCardModel.badge(for: item))
        XCTAssertNil(DownloadPosterCardModel.progress(for: item))
    }

    private func makeItem(
        status: DownloadStatus,
        progress: Double,
        bytesWritten: Int64 = 100,
        totalBytes: Int64 = 100
    ) -> DownloadItem {
        DownloadItem(
            id: "movie-1",
            status: status,
            progress: progress,
            bytesWritten: bytesWritten,
            totalBytes: totalBytes,
            taskIdentifier: nil,
            remoteReference: nil,
            trackPreference: nil,
            errorMessage: nil,
            metadata: DownloadedMediaMetadata(
                identity: MediaIdentity(server: server, itemID: "movie-1"),
                guid: "guid://movie-1",
                type: .movie,
                title: "Moonbound",
                summary: nil,
                genres: [],
                year: 2024,
                duration: 3_600,
                viewCount: nil,
                contentRating: "G",
                studio: nil,
                tagline: nil,
                parentRatingKey: nil,
                grandparentRatingKey: nil,
                grandparentTitle: nil,
                parentTitle: nil,
                parentIndex: nil,
                index: nil,
                posterFileName: nil,
                videoFileName: "video.mp4",
                fileSize: nil,
                requestedQuality: .original,
                effectiveQuality: .original,
                audioTitle: nil,
                subtitleTitle: nil,
                createdAt: Date()
            ),
            ownerID: nil
        )
    }
}
