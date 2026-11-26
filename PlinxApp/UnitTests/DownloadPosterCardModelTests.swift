import PlinxUI
import XCTest
@testable import Plinx

/// The Downloads poster on the shared card (`PlinxMediaCard`): a kept download shows the downloaded badge, and a
/// running transfer always shows the card's capsule, labeled as a download.
final class DownloadPosterCardModelTests: XCTestCase {
    private let server = ServerIdentity(provider: .plex, id: "server-a")

    func test_completedDownloadShowsTheDownloadedBadgeAndNoProgress() {
        let item = makeItem(status: .completed, progress: 1)

        XCTAssertEqual(DownloadPosterCardModel.badge(for: item), .downloaded)
        XCTAssertNil(DownloadPosterCardModel.transferProgress(for: item))
    }

    func test_runningDownloadShowsItsProgressAndNoBadge() throws {
        let item = makeItem(status: .downloading, progress: 0.4)

        XCTAssertNil(DownloadPosterCardModel.badge(for: item))
        let progress = try XCTUnwrap(DownloadPosterCardModel.transferProgress(for: item))
        XCTAssertEqual(progress.clampedValue, 0.4, accuracy: 0.0001)
    }

    func test_preparingDownloadShowsTheServersPreparationProgress() throws {
        let item = makeItem(status: .preparing, progress: 0.25)

        let progress = try XCTUnwrap(DownloadPosterCardModel.transferProgress(for: item))
        XCTAssertEqual(progress.clampedValue, 0.25, accuracy: 0.0001)
    }

    /// A running transfer with no fraction yet still shows an empty track, as the poster's bar did before the card.
    func test_runningTransferWithoutAFractionShowsAnEmptyTrack() throws {
        let preparing = try XCTUnwrap(
            DownloadPosterCardModel.transferProgress(for: makeItem(status: .preparing, progress: 0))
        )
        XCTAssertEqual(preparing.clampedValue, 0)
        // A live transcode sends no length; the status line shows what has arrived.
        let unknownLength = try XCTUnwrap(
            DownloadPosterCardModel.transferProgress(
                for: makeItem(status: .downloading, progress: 0, bytesWritten: 2_048, totalBytes: 0)
            )
        )
        XCTAssertEqual(unknownLength.clampedValue, 0)
    }

    func test_queuedDownloadDrawsNoProgress() {
        XCTAssertNil(DownloadPosterCardModel.transferProgress(for: makeItem(status: .queued, progress: 0)))
    }

    /// VoiceOver says "Downloading", never the card's "Watched so far", for a title the child may never have watched.
    func test_transferProgressIsSpokenAsADownload() throws {
        let progress = try XCTUnwrap(
            DownloadPosterCardModel.transferProgress(for: makeItem(status: .downloading, progress: 0.4))
        )
        XCTAssertEqual(progress.measure, .downloading)
        XCTAssertEqual(progress.measure.labelKey, "plinx.card.badge.downloading")
        XCTAssertNotEqual(progress.measure.labelKey, PlinxCardProgress.Measure.watched.labelKey)
    }

    func test_failedDownloadShowsNeitherBadgeNorProgress() {
        let item = makeItem(status: .failed, progress: 0.6)

        XCTAssertNil(DownloadPosterCardModel.badge(for: item))
        XCTAssertNil(DownloadPosterCardModel.transferProgress(for: item))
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
