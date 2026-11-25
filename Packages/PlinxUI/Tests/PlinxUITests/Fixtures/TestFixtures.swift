// ─────────────────────────────────────────────────────────────────────────────
// TestFixtures.swift — Realistic simulation data for PlinxUI component tests
// ─────────────────────────────────────────────────────────────────────────────
//
// Factories for the shared PlinxMediaCard, shaped like the cards the app draws
// through MediaItemCard (docs/product/design-system-consolidation.md, step 6):
//
//   ContentTypeFixtures.movieCards    → poster 2:3, title + year
//   ContentTypeFixtures.tvShowCards   → poster 2:3, title + season count
//   ContentTypeFixtures.episodeCards  → poster 2:3, show + episode + progress
//   ContentTypeFixtures.clipCards     → LANDSCAPE 16:9, title + source
//
// Artwork is the card's own placeholder (no network): the tests check the
// card's geometry, badge, progress, chips and labels, not the pictures.
//
// SimulatedSectionRow mirrors Home's row on iPhone: a bold section title over
// a horizontal strip of cards 110 (poster) or 200 (landscape) points wide.
// CardSnapshotHost puts a view on the dark shell, as the app shows it.
//
// ─────────────────────────────────────────────────────────────────────────────

import SwiftUI
@testable import PlinxUI

// MARK: - Aspect ratio constants (match PlinxCardShape)

extension CGFloat {
    /// Portrait aspect ratio used by movie / TV show / episode cards.
    static let portraitCard: CGFloat = 2.0 / 3.0
    /// Landscape 16:9 aspect ratio used by clip / YouTube / "Other Videos" cards.
    static let landscapeCard: CGFloat = 16.0 / 9.0
}

/// The card the fixtures build: placeholder artwork, as while artwork loads.
typealias FixtureCard = PlinxMediaCard<PlinxCardArtworkPlaceholder>

// MARK: - Card factory
//
// @MainActor because PlinxMediaCard is a SwiftUI View. Static computed
// properties (not stored constants) so each access runs on the main actor.

@MainActor
enum ContentTypeFixtures {

    static func card(
        _ shape: PlinxCardShape,
        title: String,
        metadata: [String] = [],
        width: CGFloat? = nil,
        badge: PlinxCardBadge? = nil,
        progress: Double? = nil,
        rating: String? = nil,
        status: PlinxCardStatus? = nil,
        isFocused: Bool = false
    ) -> FixtureCard {
        PlinxMediaCard(
            shape: shape,
            width: width ?? (shape == .landscape ? 200 : 110),
            title: title,
            metadata: metadata,
            badge: badge,
            progress: progress,
            rating: rating,
            status: status,
            isFocused: isFocused
        ) {
            PlinxCardArtworkPlaceholder(systemImage: shape == .landscape ? "play.rectangle.fill" : "film.stack.fill")
        }
    }

    // ────────────────────────────────────────────────────────────────────────
    // MOVIES — poster cards, metadata = release year
    // ────────────────────────────────────────────────────────────────────────

    static var movieCards: [FixtureCard] {[
        card(.poster, title: "Encanto", metadata: ["2021"]),
        card(.poster, title: "Inside Out 2", metadata: ["2024"], badge: .watched),
        card(.poster, title: "The Lion King", metadata: ["1994"]),
        card(.poster, title: "Moana 2", metadata: ["2024"]),
        card(.poster, title: "Brave", metadata: ["2012"]),
    ]}

    static func movieCard(
        title: String = "Encanto",
        subtitle: String? = "2021",
        progress: Double? = nil,
        badge: PlinxCardBadge? = nil,
        rating: String? = nil
    ) -> FixtureCard {
        card(.poster, title: title, metadata: [subtitle].compactMap { $0 }, badge: badge, progress: progress, rating: rating)
    }

    // ────────────────────────────────────────────────────────────────────────
    // TV SHOWS — poster cards, metadata = season count, unwatched badge
    // ────────────────────────────────────────────────────────────────────────

    static var tvShowCards: [FixtureCard] {[
        card(.poster, title: "Bluey", metadata: ["3 Seasons"], badge: .unwatched(12)),
        card(.poster, title: "Sesame Street", metadata: ["54 Seasons"]),
        card(.poster, title: "PAW Patrol", metadata: ["10 Seasons"], badge: .unwatched(3)),
        card(.poster, title: "Peppa Pig", metadata: ["7 Seasons"], badge: .watched),
        card(.poster, title: "Pokémon", metadata: ["22 Seasons"]),
    ]}

    static func tvCard(
        title: String = "Bluey",
        subtitle: String? = "3 Seasons",
        badge: PlinxCardBadge? = nil
    ) -> FixtureCard {
        card(.poster, title: title, metadata: [subtitle].compactMap { $0 }, badge: badge)
    }

    // ────────────────────────────────────────────────────────────────────────
    // EPISODES — poster cards with watch progress
    // ────────────────────────────────────────────────────────────────────────

    static var episodeCards: [FixtureCard] {[
        card(.poster, title: "Bluey", metadata: ["Stories", "S3 · E12"], progress: 0.45),
        card(.poster, title: "PAW Patrol", metadata: ["Mission PAW", "S4 · E2"], progress: 0.67),
        card(.poster, title: "Peppa Pig", metadata: ["Camping", "S2 · E6"], progress: 0.15),
        card(.poster, title: "Bluey", metadata: ["Neighbours", "S3 · E13"], progress: 0.90),
    ]}

    static func episodeCard(
        show: String = "Bluey",
        episodeInfo: String? = "S3 · E12",
        progress: Double? = 0.45
    ) -> FixtureCard {
        card(.poster, title: show, metadata: [episodeInfo].compactMap { $0 }, progress: progress)
    }

    // ────────────────────────────────────────────────────────────────────────
    // CLIPS / YOUTUBE ("Other Videos") — LANDSCAPE 16:9 cards
    //
    // Plex "clip" items must render landscape (16:9), never the 2:3 poster.
    // ────────────────────────────────────────────────────────────────────────

    static var clipCards: [FixtureCard] {[
        card(.landscape, title: "How Rainbows Form", metadata: ["Educational"]),
        card(.landscape, title: "Baby Animals Learning", metadata: ["Discovery Kids"]),
        card(.landscape, title: "Science Fun for Kids", metadata: ["Fun Learning"]),
        card(.landscape, title: "Animated Alphabet", metadata: ["ABCs + Animals"]),
        card(.landscape, title: "Space for Young Minds", metadata: ["NASA Jr."]),
    ]}

    static func clipCard(
        title: String = "How Rainbows Form",
        subtitle: String? = "Educational",
        progress: Double? = nil,
        badge: PlinxCardBadge? = nil
    ) -> FixtureCard {
        card(.landscape, title: title, metadata: [subtitle].compactMap { $0 }, badge: badge, progress: progress)
    }

    // ────────────────────────────────────────────────────────────────────────
    // MIXED — poster movies and shows interleaved
    // ────────────────────────────────────────────────────────────────────────

    static var mixedMoviesAndTV: [FixtureCard] {
        Array(zip(movieCards, tvShowCards).flatMap { [$0.0, $0.1] }.prefix(6))
    }
}

// MARK: - SimulatedSectionRow and the snapshot host
//
// UIKit types (UIHostingController) require the UIKit guard.

#if canImport(UIKit)
import UIKit

/// Renders a hub section row as Home does on iPhone: a bold section title over
/// a horizontal strip of cards.
///
/// - `layout: .portrait`  → 110pt-wide cards (movies / TV / episodes)
/// - `layout: .landscape` → 200pt-wide cards (clips / YouTube)
///
/// Uses `HStack` (not `ScrollView`) for deterministic snapshot geometry.
struct SimulatedSectionRow: View {
    enum Layout { case portrait, landscape }

    let title: String
    let cards: [FixtureCard]
    let layout: Layout

    var cardWidth: CGFloat { layout == .landscape ? 200 : 110 }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: title)
                .font(.sectionTitle)
                .foregroundStyle(.textPrimary)
                .padding(.horizontal, 20)

            HStack(alignment: .top, spacing: 12) {
                ForEach(Array(cards.prefix(4).enumerated()), id: \.offset) { _, card in
                    PlinxMediaCard(
                        shape: layout == .landscape ? .landscape : .poster,
                        width: cardWidth,
                        title: card.title,
                        metadata: card.metadata,
                        badge: card.badge,
                        progress: card.progress
                    ) {
                        PlinxCardArtworkPlaceholder(
                            systemImage: layout == .landscape ? "play.rectangle.fill" : "film.stack.fill"
                        )
                    }
                }
            }
            .padding(.horizontal, 20)
        }
        .padding(.vertical, 12)
    }
}

/// Hosts a view on the dark shell at a fixed size, with the teal accent, as the app draws cards.
@MainActor
enum CardSnapshotHost {
    static func controller(_ content: some View, size: CGSize) -> UIViewController {
        let view = content
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .background(PlinxBrand.shell)
            .tint(PlinxBrand.teal)
            .environment(\.colorScheme, .dark)
        let controller = UIHostingController(rootView: view)
        controller.view.frame = CGRect(origin: .zero, size: size)
        return controller
    }
}
#endif
