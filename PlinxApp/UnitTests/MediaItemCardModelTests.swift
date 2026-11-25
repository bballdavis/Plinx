import PlinxUI
import XCTest
@testable import Plinx

/// What the shared media card shows for an app item (`MediaItemCard`, design-system consolidation step 6): the badge
/// rules, progress clamping, Continue Watching and the labels.
final class MediaItemCardModelTests: XCTestCase {
    private let server = ServerIdentity(provider: .plex, id: "card-server")

    // MARK: Badge rules

    func test_watchedItem_showsTheWatchedBadge() {
        let badge = MediaItemCardModel.badge(context: .standard, isWatched: true, remainingUnwatched: nil, download: nil)
        XCTAssertEqual(badge, .watched)
    }

    func test_showWithEpisodesLeft_showsTheCount() {
        let badge = MediaItemCardModel.badge(context: .standard, isWatched: false, remainingUnwatched: 4, download: nil)
        XCTAssertEqual(badge, .unwatched(4))
    }

    func test_zeroEpisodesLeft_showsNoCount() {
        XCTAssertNil(MediaItemCardModel.badge(context: .standard, isWatched: false, remainingUnwatched: 0, download: nil))
    }

    func test_watchStateComesBeforeTheDownloadBadge() {
        let watched = MediaItemCardModel.badge(
            context: .standard,
            isWatched: true,
            remainingUnwatched: nil,
            download: .downloaded
        )
        XCTAssertEqual(watched, .watched)

        let unwatched = MediaItemCardModel.badge(
            context: .standard,
            isWatched: false,
            remainingUnwatched: nil,
            download: .downloading(0.5)
        )
        XCTAssertEqual(unwatched, .downloading(0.5))
    }

    func test_continueWatching_showsNoWatchStateBadge() {
        XCTAssertNil(MediaItemCardModel.badge(
            context: .continueWatching,
            isWatched: true,
            remainingUnwatched: 3,
            download: nil
        ))
        XCTAssertEqual(
            MediaItemCardModel.badge(context: .continueWatching, isWatched: true, remainingUnwatched: nil, download: .downloaded),
            .downloaded
        )
    }

    func test_downloadStates_mapToTheCardBadge() {
        XCTAssertEqual(MediaItemCardModel.downloadBadge(.downloaded), .downloaded)
        XCTAssertEqual(MediaItemCardModel.downloadBadge(.downloading(progress: 0.25)), .downloading(0.25))
        XCTAssertEqual(MediaItemCardModel.downloadBadge(.queued), .downloading(0))
        XCTAssertNil(MediaItemCardModel.downloadBadge(.failed))
        XCTAssertNil(MediaItemCardModel.downloadBadge(.partial(downloaded: 2, total: 10)))
        XCTAssertNil(MediaItemCardModel.downloadBadge(nil))
    }

    func test_watchedOverride_beatsTheItemsOwnState() {
        let movie = MediaDisplayItem.playable(.make(id: "1", server: server, title: "Moana", viewCount: 0))
        XCTAssertNil(MediaItemCardModel(media: movie).badge)
        XCTAssertEqual(MediaItemCardModel(media: movie, isWatched: true).badge, .watched)

        let watched = MediaDisplayItem.playable(.make(id: "2", server: server, title: "Moana", viewCount: 2))
        XCTAssertEqual(MediaItemCardModel(media: watched).badge, .watched)
        XCTAssertNil(MediaItemCardModel(media: watched, isWatched: false).badge)
        XCTAssertNil(MediaItemCardModel(media: watched, context: .continueWatching).badge)
    }

    // MARK: Progress

    func test_progress_isTheServerPercentageAsAFraction() {
        XCTAssertEqual(MediaItemCardModel.progress(percentage: 45) ?? 0, 0.45, accuracy: 0.0001)
    }

    func test_progress_clampsAndDropsEmptyValues() {
        XCTAssertEqual(MediaItemCardModel.progress(percentage: 150), 1)
        XCTAssertNil(MediaItemCardModel.progress(percentage: 0))
        XCTAssertNil(MediaItemCardModel.progress(percentage: -5))
        XCTAssertNil(MediaItemCardModel.progress(percentage: nil))
        XCTAssertNil(MediaItemCardModel.progress(percentage: .nan))
    }

    // MARK: Labels and rating

    func test_episode_showsTheShowThenEpisodeLines() {
        let episode = MediaDisplayItem.playable(.make(
            id: "e1",
            server: server,
            title: "Sleepytime",
            type: .episode,
            seasonNumber: 2,
            episodeNumber: 26,
            seriesTitle: "Bluey"
        ))
        let model = MediaItemCardModel(media: episode)
        XCTAssertEqual(model.title, "Bluey")
        XCTAssertLessThanOrEqual(model.metadata.count, 2)
        XCTAssertFalse(model.metadata.contains(""))
        XCTAssertEqual(model.metadata, [episode.secondaryLabel, episode.tertiaryLabel].compactMap { $0 })
    }

    func test_rating_showsOnlyWhenAskedAndPresent() {
        let rated = MediaDisplayItem.playable(.make(id: "r", server: server, title: "Moana", contentRating: "PG"))
        XCTAssertNil(MediaItemCardModel(media: rated).rating)
        XCTAssertEqual(MediaItemCardModel(media: rated, showsRating: true).rating, "PG")

        let unrated = MediaDisplayItem.playable(.make(id: "u", server: server, title: "Moana", contentRating: "  "))
        XCTAssertNil(MediaItemCardModel(media: unrated, showsRating: true).rating)
    }
}
