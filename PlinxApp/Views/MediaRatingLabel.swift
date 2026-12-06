import SwiftUI
import PlinxUI

/// A title's ratings, Rotten Tomatoes first (`inDisplayOrder`), each with its source's mark (`MediaRatingLabel`). Every
/// title surface draws them with it: the title page on iPhone, iPad and Apple TV under the facts, the Apple TV hero
/// after them, and the player's info; a playlist row shows the first of them (`MediaDisplayItem.listLeadRating`). Each
/// score reads as `MediaRating.formattedValue` gives it, and a title without ratings draws nothing: a score with no
/// source (`MediaItem.rating`) is never shown, since none could say whose it is.
struct MediaRatingsLine: View {
    /// Between two ratings. On Apple TV the hero draws the ratings on the facts line, so they space like the facts
    /// (`MediaFactsLine.itemSpacing`); on iPhone and iPad they are a row of their own under the facts.
    nonisolated static var defaultSpacing: CGFloat {
        #if os(tvOS)
            MediaFactsLine.itemSpacing
        #else
            12
        #endif
    }

    /// The height of a source's mark.
    nonisolated static var defaultIconHeight: CGFloat {
        #if os(tvOS)
            22
        #else
            16
        #endif
    }

    let ratings: [MediaRating]
    var spacing: CGFloat = MediaRatingsLine.defaultSpacing
    var iconHeight: CGFloat = MediaRatingsLine.defaultIconHeight
    /// The scores' color. The player's info, whose other text is `textPrimary`, keeps its scores in it.
    var style: Color = .textSecondary

    var body: some View {
        if !ratings.isEmpty {
            HStack(spacing: spacing) {
                ForEach(Array(ratings.inDisplayOrder.enumerated()), id: \.offset) { _, rating in
                    MediaRatingLabel(rating: rating, iconHeight: iconHeight)
                }
            }
            .font(.facts)
            .foregroundStyle(style)
        }
    }
}

/// Renders the absorbed rating model with Plinx-owned artwork.
///
/// The rating logos live in the Plinx asset catalog under `rating.*` names, so
/// no upstream branding assets are bundled. A Rotten Tomatoes score under 60% takes the rotten splat or the spilled
/// popcorn (`MediaRating.isRottenTomatoesFresh`), as Rotten Tomatoes marks it.
struct MediaRatingLabel: View {
    let rating: MediaRating
    var iconHeight: CGFloat = 18

    var body: some View {
        HStack(spacing: 6) {
            icon

            Text(verbatim: rating.formattedValue)
                .fontWeight(.medium)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: rating.accessibilityLabel))
    }

    @ViewBuilder
    private var icon: some View {
        switch rating.source {
        case .imdb:
            asset("rating.imdb")
        case .rottenTomatoesCritic, .jellyfinCritics:
            asset(rating.isRottenTomatoesFresh == false ? "rating.rt.rotten" : "rating.rt")
        case .rottenTomatoesAudience:
            asset(rating.isRottenTomatoesFresh == false ? "rating.rt.spilled" : "rating.rt.audience")
        case .tmdb:
            asset("rating.tmdb")
        case .jellyfinCommunity:
            Image(systemName: "star.fill")
                .foregroundStyle(.yellow)
                .font(.system(size: iconHeight))
        }
    }

    private func asset(_ name: String) -> some View {
        Image(name)
            .resizable()
            .scaledToFit()
            .frame(height: iconHeight)
    }
}
