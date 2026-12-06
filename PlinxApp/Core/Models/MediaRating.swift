import Foundation

enum MediaRatingSource: Hashable, Codable {
    case imdb
    case rottenTomatoesCritic
    case rottenTomatoesAudience
    case tmdb
    case jellyfinCommunity
    case jellyfinCritics

    /// The source of a Plex rating image. Rotten Tomatoes names its verdict in the image (ripe or rotten, upright or
    /// spilled); the mark follows the score instead (`MediaRating.isRottenTomatoesFresh`), so every server reads alike.
    init?(imageIdentifier: String) {
        switch imageIdentifier {
        case "imdb://image.rating":
            self = .imdb
        case "rottentomatoes://image.rating.ripe", "rottentomatoes://image.rating.rotten":
            self = .rottenTomatoesCritic
        case "rottentomatoes://image.rating.upright", "rottentomatoes://image.rating.spilled":
            self = .rottenTomatoesAudience
        case "themoviedb://image.rating":
            self = .tmdb
        default:
            return nil
        }
    }

    /// Where a source's score stands among a title's ratings: Rotten Tomatoes critics, then its audience, IMDb, TMDB
    /// and Jellyfin's community score. Every title surface and the playlist row show them in this order.
    var displayRank: Int {
        switch self {
        case .rottenTomatoesCritic, .jellyfinCritics: 0
        case .rottenTomatoesAudience: 1
        case .imdb: 2
        case .tmdb: 3
        case .jellyfinCommunity: 4
        }
    }

    var accessibilityName: String {
        switch self {
        case .imdb:
            String(localized: "media.rating.imdb")
        case .rottenTomatoesCritic:
            String(localized: "media.rating.rottenTomatoesCritic")
        case .rottenTomatoesAudience:
            String(localized: "media.rating.rottenTomatoesAudience")
        case .tmdb:
            String(localized: "media.rating.tmdb")
        case .jellyfinCommunity:
            String(localized: "media.rating.jellyfinCommunity")
        case .jellyfinCritics:
            String(localized: "media.rating.jellyfinCritics")
        }
    }
}

struct MediaRating: Hashable, Codable {
    let source: MediaRatingSource
    let value: Double

    init?(imageIdentifier: String, value: Double) {
        guard let source = MediaRatingSource(imageIdentifier: imageIdentifier) else {
            return nil
        }

        self.source = source
        self.value = value
    }

    init(source: MediaRatingSource, value: Double) {
        self.source = source
        self.value = value
    }

    /// A Rotten Tomatoes score as the whole percentage Rotten Tomatoes shows: Plex and Seerr scores are kept out of
    /// ten, Jellyfin's critic score is already one. `nil` for other sources. A server's value outside 0–100% (or not a
    /// number at all) is held to that range, so drawing it never traps.
    var rottenTomatoesPercentage: Int? {
        let percentage: Double
        switch source {
        case .rottenTomatoesCritic, .rottenTomatoesAudience:
            percentage = value * 10
        case .jellyfinCritics:
            percentage = value
        default:
            return nil
        }
        guard percentage.isFinite else { return 0 }
        return Int(min(max(percentage.rounded(), 0), 100))
    }

    /// Whether a Rotten Tomatoes score is fresh (critics) or upright (audience): 60% and above, as Rotten Tomatoes
    /// marks it. Below that it is rotten or spilled. `nil` for other sources.
    var isRottenTomatoesFresh: Bool? {
        rottenTomatoesPercentage.map { $0 >= 60 }
    }

    /// How every title surface shows the score (`MediaRatingsLine`): Rotten Tomatoes scores as their percentages,
    /// others out of ten.
    var formattedValue: String {
        if let percentage = rottenTomatoesPercentage {
            return "\(percentage)%"
        }
        return String(format: "%.1f", value)
    }

    var accessibilityLabel: String {
        "\(source.accessibilityName), \(formattedValue)"
    }
}

extension [MediaRating] {
    /// A title's ratings in the order every surface shows them (`MediaRatingSource.displayRank`); ratings of one rank
    /// keep their server's order.
    var inDisplayOrder: [MediaRating] {
        enumerated()
            .sorted { ($0.element.source.displayRank, $0.offset) < ($1.element.source.displayRank, $1.offset) }
            .map(\.element)
    }
}
