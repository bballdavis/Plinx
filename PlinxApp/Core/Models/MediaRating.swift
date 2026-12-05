import Foundation

enum MediaRatingSource: Hashable, Codable {
    case imdb
    case rottenTomatoesCritic
    case rottenTomatoesAudience
    case tmdb
    case jellyfinCommunity
    case jellyfinCritics

    init?(imageIdentifier: String) {
        switch imageIdentifier {
        case "imdb://image.rating":
            self = .imdb
        case "rottentomatoes://image.rating.ripe":
            self = .rottenTomatoesCritic
        case "rottentomatoes://image.rating.upright":
            self = .rottenTomatoesAudience
        case "themoviedb://image.rating":
            self = .tmdb
        default:
            return nil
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

    /// How every title surface shows the score (`MediaRatingsLine`). Rotten Tomatoes scores read as the percentages
    /// Rotten Tomatoes itself shows: Plex and Seerr scores are kept out of ten, Jellyfin's critic score is already one.
    var formattedValue: String {
        switch source {
        case .rottenTomatoesCritic, .rottenTomatoesAudience:
            String(format: "%.0f%%", value * 10)
        case .jellyfinCritics:
            String(format: "%.0f%%", value)
        default:
            String(format: "%.1f", value)
        }
    }

    var accessibilityLabel: String {
        "\(source.accessibilityName), \(formattedValue)"
    }
}
