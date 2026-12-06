import Foundation
@testable import Plinx
import Testing

@MainActor
struct MediaItemMappingTests {
    private let server = ServerIdentity(provider: .plex, id: "server-a")

    @Test func `plex release date maps to utc midnight`() throws {
        let hub = try #require(
            Fixtures.decode(PlexHubMediaContainer.self, from: "plex-continue-watching").mediaContainer.hub?.first,
        )
        let items = (hub.metadata ?? []).map { MediaItem(plexItem: $0, server: server) }

        #expect(items[0].releaseDate == ISO8601DateFormatter().date(from: "2021-06-18T00:00:00Z"))
        #expect(items[1].releaseDate == nil)
    }

    @Test func `plex theme falls back to the series theme`() throws {
        let hub = try #require(
            Fixtures.decode(PlexHubMediaContainer.self, from: "plex-continue-watching").mediaContainer.hub?.first,
        )
        let items = (hub.metadata ?? []).map { MediaItem(plexItem: $0, server: server) }

        #expect(items[0].themePath == nil)
        #expect(items[1].themePath == "/library/metadata/100/theme/1700000000")
    }

    @Test func `plex edition title maps to the item`() throws {
        let items = try (Fixtures.decode(PlexItemMediaContainer.self, from: "plex-section-editions")
            .mediaContainer.metadata ?? []).map { MediaItem(plexItem: $0, server: server) }

        #expect(items[0].editionTitle == nil)
        #expect(items[1].editionTitle == "Black and White")
    }

    @Test func `plex date parser rejects malformed values`() {
        #expect(PlexDate.date(from: "not-a-date") == nil)
        #expect(PlexDate.date(from: "2021-06-18 00:00:00") == ISO8601DateFormatter().date(from: "2021-06-18T00:00:00Z"))
    }

    @Test func `plex logo comes from the clear logo image`() throws {
        let items = try Fixtures.decode(PlexItemMediaContainer.self, from: "plex-metadata-logo")
            .mediaContainer.metadata ?? []
        let movie = MediaItem(plexItem: items[0], server: server)
        let show = MediaItem(plexItem: items[1], server: server)

        #expect(movie.logoPath == "/library/metadata/201/clearLogo/1700000000")
        #expect(movie.preferredLogoPath == movie.logoPath)
        #expect(show.logoPath == nil)
    }

    @Test func `plex episodes in hubs carry no series logo`() throws {
        let hub = try #require(
            Fixtures.decode(PlexHubMediaContainer.self, from: "plex-continue-watching").mediaContainer.hub?.first,
        )
        let episode = try MediaItem(plexItem: #require(hub.metadata?.last), server: server)

        #expect(episode.logoPath == nil)
        #expect(episode.preferredLogoPath == nil)
    }

    @Test func `jellyfin logo comes from the item image tags`() throws {
        let jellyfinServer = ServerIdentity(provider: .jellyfin, id: "server-1")
        let movie = try MediaItem(
            jellyfinItem: Fixtures.decode(JellyfinItem.self, from: "jellyfin-movie"),
            server: jellyfinServer,
        )

        #expect(movie.logoPath == "jellyfin-artwork://movie-1/Logo?tag=logo-tag")
        #expect(movie.grandparentLogoPath == nil)
        #expect(movie.preferredLogoPath == movie.logoPath)
    }

    @Test func `jellyfin episode uses the parent logo`() throws {
        let jellyfinServer = ServerIdentity(provider: .jellyfin, id: "server-1")
        let episode = try MediaItem(
            jellyfinItem: Fixtures.decode(JellyfinItem.self, from: "jellyfin-episode"),
            server: jellyfinServer,
        )

        #expect(episode.logoPath == nil)
        #expect(episode.grandparentLogoPath == "jellyfin-artwork://series-1/Logo?tag=series-logo-tag")
        #expect(episode.preferredLogoPath == episode.grandparentLogoPath)
    }

    // Every title surface draws a score as `formattedValue` gives it (`MediaRatingsLine`), so these are the app's one
    // rating format.

    @Test func `plex scores read out of ten, and rotten tomatoes as its percentages`() throws {
        let imdb = try #require(MediaRating(imageIdentifier: "imdb://image.rating", value: 8.1))
        let critics = try #require(MediaRating(imageIdentifier: "rottentomatoes://image.rating.ripe", value: 9.2))
        let audience = try #require(MediaRating(imageIdentifier: "rottentomatoes://image.rating.upright", value: 8.5))
        let tmdb = try #require(MediaRating(imageIdentifier: "themoviedb://image.rating", value: 7.4))

        #expect(imdb.source == .imdb)
        #expect(imdb.formattedValue == "8.1")
        #expect(critics.source == .rottenTomatoesCritic)
        #expect(critics.formattedValue == "92%")
        #expect(audience.source == .rottenTomatoesAudience)
        #expect(audience.formattedValue == "85%")
        #expect(tmdb.source == .tmdb)
        #expect(tmdb.formattedValue == "7.4")
    }

    @Test func `jellyfin community score reads out of ten and its critic score as a percentage`() {
        #expect(MediaRating(source: .jellyfinCommunity, value: 8.1).formattedValue == "8.1")
        #expect(MediaRating(source: .jellyfinCritics, value: 92).formattedValue == "92%")
    }

    @Test func `a seerr tomatometer kept in tenths reads as the percentage it came from`() {
        #expect(MediaRating(source: .rottenTomatoesCritic, value: 0.5).formattedValue == "5%")
        #expect(MediaRating(source: .rottenTomatoesAudience, value: 10).formattedValue == "100%")
    }

    @Test func `rotten and spilled plex scores keep their rotten tomatoes source`() throws {
        let rotten = try #require(MediaRating(imageIdentifier: "rottentomatoes://image.rating.rotten", value: 3.5))
        let spilled = try #require(MediaRating(imageIdentifier: "rottentomatoes://image.rating.spilled", value: 4.2))

        #expect(rotten.source == .rottenTomatoesCritic)
        #expect(rotten.formattedValue == "35%")
        #expect(spilled.source == .rottenTomatoesAudience)
        #expect(spilled.formattedValue == "42%")
        #expect(MediaRating(imageIdentifier: "thetvdb://image.rating", value: 8) == nil)
    }

    @Test func `a rotten tomatoes score is fresh from sixty percent, as its mark shows`() {
        #expect(MediaRating(source: .rottenTomatoesCritic, value: 6.0).isRottenTomatoesFresh == true)
        #expect(MediaRating(source: .rottenTomatoesCritic, value: 5.9).isRottenTomatoesFresh == false)
        #expect(MediaRating(source: .rottenTomatoesAudience, value: 5.94).isRottenTomatoesFresh == false)
        #expect(MediaRating(source: .rottenTomatoesAudience, value: 5.96).isRottenTomatoesFresh == true)
        #expect(MediaRating(source: .jellyfinCritics, value: 59).isRottenTomatoesFresh == false)
        #expect(MediaRating(source: .jellyfinCritics, value: 60).isRottenTomatoesFresh == true)
        #expect(MediaRating(source: .imdb, value: 9).isRottenTomatoesFresh == nil)
        #expect(MediaRating(source: .jellyfinCommunity, value: 9).isRottenTomatoesFresh == nil)
    }

    @Test func `the mark and the score round a percentage alike`() {
        let rating = MediaRating(source: .rottenTomatoesAudience, value: 5.95)

        #expect(rating.formattedValue == "60%")
        #expect(rating.isRottenTomatoesFresh == true)
    }

    @Test func `plex ratings add the scores its rating images name that the rating list lacks`() throws {
        let item = try plexItem("""
        "rating": 4.1, "ratingImage": "rottentomatoes://image.rating.rotten",
        "audienceRating": 7.8, "audienceRatingImage": "themoviedb://image.rating",
        "Rating": [
            {"image": "imdb://image.rating", "value": 7.0, "type": "audience"},
            {"image": "rottentomatoes://image.rating.rotten", "value": 4.0, "type": "critic"},
            {"image": "rottentomatoes://image.rating.spilled", "value": 5.5, "type": "audience"},
            {"image": "imdb://image.rating", "value": 6.0, "type": "audience"}
        ]
        """)

        #expect(MediaItem(plexItem: item, server: server).ratings == [
            MediaRating(source: .imdb, value: 7.0),
            MediaRating(source: .rottenTomatoesCritic, value: 4.0),
            MediaRating(source: .rottenTomatoesAudience, value: 5.5),
            MediaRating(source: .tmdb, value: 7.8),
        ])
    }

    @Test func `a plex listing without a rating list takes the scores its rating images name`() throws {
        let item = try plexItem("""
        "rating": 9.2, "ratingImage": "rottentomatoes://image.rating.ripe",
        "audienceRating": 8.1, "audienceRatingImage": "imdb://image.rating"
        """)

        #expect(MediaItem(plexItem: item, server: server).ratings == [
            MediaRating(source: .rottenTomatoesCritic, value: 9.2),
            MediaRating(source: .imdb, value: 8.1),
        ])
    }

    @Test func `a plex score whose image names no known source is left out`() throws {
        let item = try plexItem("""
        "rating": 8.1, "audienceRating": 7.2, "audienceRatingImage": "thetvdb://image.rating"
        """)
        let media = MediaItem(plexItem: item, server: server)

        #expect(media.ratings.isEmpty)
        #expect(media.rating == 8.1)
    }

    @Test func `a plex score that isn't a finite number is dropped, and an out-of-range one draws without trapping`() throws {
        let item = try plexItem("""
        "rating": "nan", "ratingImage": "rottentomatoes://image.rating.ripe",
        "audienceRating": "inf", "audienceRatingImage": "rottentomatoes://image.rating.upright",
        "Rating": [{"image": "imdb://image.rating", "value": 1e30, "type": "audience"}]
        """)

        #expect(MediaItem(plexItem: item, server: server).ratings == [MediaRating(source: .imdb, value: 1e30)])
        #expect(MediaRating(source: .rottenTomatoesCritic, value: 1e30).formattedValue == "100%")
        #expect(MediaRating(source: .rottenTomatoesAudience, value: -3).formattedValue == "0%")
        #expect(MediaRating(source: .jellyfinCritics, value: .infinity).formattedValue == "0%")
        #expect(MediaRating(source: .jellyfinCritics, value: .nan).isRottenTomatoesFresh == false)
    }

    @Test func `ratings show rotten tomatoes first, then imdb, tmdb and the jellyfin community score`() {
        let ratings = [
            MediaRating(source: .jellyfinCommunity, value: 7),
            MediaRating(source: .tmdb, value: 7.4),
            MediaRating(source: .imdb, value: 8.1),
            MediaRating(source: .rottenTomatoesAudience, value: 8.5),
            MediaRating(source: .jellyfinCritics, value: 91),
            MediaRating(source: .rottenTomatoesCritic, value: 9.2),
        ]

        #expect(ratings.inDisplayOrder.map(\.source) == [
            .jellyfinCritics, .rottenTomatoesCritic, .rottenTomatoesAudience, .imdb, .tmdb, .jellyfinCommunity,
        ])
    }

    private func plexItem(_ fields: String) throws -> PlexItem {
        let json = """
        {"ratingKey": "1", "key": "/library/metadata/1", "type": "movie", "title": "Title", \(fields)}
        """
        return try JSONDecoder().decode(PlexItem.self, from: Data(json.utf8))
    }

    @Test func `a rating's accessibility label names its source before its score`() {
        #expect(
            MediaRating(source: .imdb, value: 8.1).accessibilityLabel
                == "\(String(localized: "media.rating.imdb")), 8.1"
        )
        #expect(
            MediaRating(source: .jellyfinCritics, value: 92).accessibilityLabel
                == "\(String(localized: "media.rating.jellyfinCritics")), 92%"
        )
    }
}
