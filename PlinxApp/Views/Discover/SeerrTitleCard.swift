import PlinxUI
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// SeerrTitleCard — the Seerr adapter over PlinxUI's `PlinxMediaCard`
// ─────────────────────────────────────────────────────────────────────────────
//
// A Seerr title draws as the one shared media card: a 2:3 poster through
// Seerr's image proxy (a plain title tile while image caching is off), the US
// rating chip that let it through, and one state line under the artwork
// (Watch, Ask, Asked, On its way). It only shows titles that passed
// `SafeSeerrCatalogService`; a hidden title has no card.
//
// ─────────────────────────────────────────────────────────────────────────────

/// What a Seerr card shows. Pure, so the rules are unit-tested.
struct SeerrTitleCardModel: Equatable {
    let title: String
    let metadata: [String]
    let rating: String?
    let status: PlinxCardStatus?
    /// The proxy URL of the poster; `nil` draws the title tile.
    let artworkURL: URL?
    let accessibilityIdentifier: String

    init(title: SeerrTitle, state: SeerrKidTitleState, rating: String?, artworkURL: URL?) {
        self.title = title.name
        metadata = PlinxCardMetrics.metadataLines([title.year.map(String.init)])
        let trimmedRating = rating?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.rating = trimmedRating?.isEmpty == false ? trimmedRating : nil
        status = state.cardStatus
        self.artworkURL = artworkURL
        accessibilityIdentifier = Self.identifier(for: title.ref)
    }

    /// `discover.seerr.movie.<TMDB ID>` or `discover.seerr.tv.<TMDB ID>`.
    static func identifier(for ref: SeerrTitleRef) -> String {
        "discover.seerr.\(ref.kind.rawValue).\(ref.tmdbID)"
    }

    /// The accessibility label: title, year, rating and state.
    var accessibilityLabel: String {
        var parts = [title] + metadata
        if let rating {
            parts.append(rating)
        }
        if let status {
            parts.append(Self.statusText(status))
        }
        return parts.joined(separator: ", ")
    }

    static func statusText(_ status: PlinxCardStatus) -> String {
        let key = switch status {
        case .watch: "discover.card.status.watch"
        case .ask: "discover.card.status.ask"
        case .asked: "discover.card.status.asked"
        case .onItsWay: "discover.card.status.onItsWay"
        case .video: "discover.card.status.video"
        }
        return NSLocalizedString(key, tableName: "Plinx", bundle: .main, comment: "")
    }
}

/// A Seerr title as the shared media card, with the card's touch contract and, on Apple TV, the Plinx card focus.
struct SeerrTitleCard: View {
    let model: SeerrTitleCardModel
    let width: CGFloat
    let onTap: () -> Void

    var body: some View {
        #if os(tvOS)
            Button(action: onTap) {
                SeerrTitleCardBody(model: model, width: width)
            }
            .buttonStyle(PlinkButtonStyle())
            .focusEffectDisabled()
            .onPlayPauseCommand(perform: onTap)
            .accessibilityLabel(Text(verbatim: model.accessibilityLabel))
            .accessibilityIdentifier(model.accessibilityIdentifier)
        #else
            SeerrTitleCardBody(model: model, width: width)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: model.accessibilityLabel))
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier(model.accessibilityIdentifier)
                .plinxMediaCardInteraction(onTap: onTap, onLongPress: nil)
        #endif
    }
}

private struct SeerrTitleCardBody: View {
    #if os(tvOS)
        @Environment(\.isFocused) private var isFocused
    #else
        private let isFocused = false
    #endif

    let model: SeerrTitleCardModel
    let width: CGFloat

    var body: some View {
        PlinxMediaCard(
            shape: .poster,
            width: width,
            title: model.title,
            metadata: model.metadata,
            rating: model.rating,
            status: model.status,
            isFocused: isFocused
        ) {
            SeerrArtworkImage(url: model.artworkURL, title: model.title)
        }
    }
}
