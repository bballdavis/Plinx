// ─────────────────────────────────────────────────────────────────────────────
// ContentTypeLayout_LogicTests.swift — Logic invariants for card layouts
// ─────────────────────────────────────────────────────────────────────────────
//
// These tests run as pure Swift Testing (@Test) without a simulator — they
// verify layout constants and card property invariants without rendering pixels.
//
// Invariants tested:
//   - Portrait (movie / TV) aspect ratio is < 1.0 (taller than wide)
//   - Landscape (clip / YouTube) aspect ratio is > 1.0 (wider than tall)
//   - 16:9 and 2:3 constants match expected floating-point values
//   - Fixture factories produce the correct aspect ratios
//   - Progress clamping logic: values > 1.0 render at max (1.0)
//   - nil progress → no bar; 0.0 progress → no bar
//   - At most two metadata lines, without empty ones
//
// ─────────────────────────────────────────────────────────────────────────────

#if canImport(Testing)
import Testing
import SwiftUI
@testable import PlinxUI

// MARK: - Aspect ratio constants

struct AspectRatioConstantTests {

    @Test func portraitCardRatioIsLessThanOne() {
        // Portrait cards (movies / TV shows / episodes) must be taller than wide.
        #expect(CGFloat.portraitCard < 1.0)
    }

    @Test func landscapeCardRatioIsGreaterThanOne() {
        // Landscape cards (clips / YouTube) must be wider than tall.
        #expect(CGFloat.landscapeCard > 1.0)
    }

    @Test func portraitRatioIsTwoThirds() {
        let expected = 2.0 / 3.0
        #expect(abs(CGFloat.portraitCard - expected) < 0.0001)
    }

    @Test func landscapeRatioIsSixteenNinths() {
        let expected = 16.0 / 9.0
        #expect(abs(CGFloat.landscapeCard - expected) < 0.001)
    }

    @Test func landscapeIsSignificantlyWiderThanPortrait() {
        // 16:9 is roughly 2.4× wider relative to portrait 2:3.
        // Any accidental swap of these values would be caught here.
        #expect(CGFloat.landscapeCard > CGFloat.portraitCard * 2)
    }
}

// MARK: - Fixture factory correctness

@MainActor
struct ContentTypeFixtureTests {

    // ── Movies ───────────────────────────────────────────────────────────────

    @Test func movieCardHasPortraitRatio() {
        let card = ContentTypeFixtures.movieCard()
        #expect(card.shape.aspectRatio == .portraitCard)
    }

    @Test func movieCardHasYearSubtitle() {
        let card = ContentTypeFixtures.movieCard(title: "Encanto", subtitle: "2021")
        #expect(card.metadata.first == "2021")
    }

    @Test func movieCardTitleIsPropagated() {
        let card = ContentTypeFixtures.movieCard(title: "Moana 2")
        #expect(card.title == "Moana 2")
    }

    @Test func movieCardHasNoProgressByDefault() {
        #expect(ContentTypeFixtures.movieCard().progress == nil)
    }

    // ── TV Shows ─────────────────────────────────────────────────────────────

    @Test func tvCardHasPortraitRatio() {
        let card = ContentTypeFixtures.tvCard()
        #expect(card.shape.aspectRatio == .portraitCard)
    }

    @Test func tvCardHasSeasonCountSubtitle() {
        let card = ContentTypeFixtures.tvCard(title: "Bluey", subtitle: "3 Seasons")
        #expect(card.metadata.first == "3 Seasons")
    }

    @Test func tvCardHasNoProgress() {
        #expect(ContentTypeFixtures.tvCard().progress == nil)
    }

    // ── Episodes ─────────────────────────────────────────────────────────────

    @Test func episodeCardHasPortraitRatio() {
        let card = ContentTypeFixtures.episodeCard()
        #expect(card.shape.aspectRatio == .portraitCard)
    }

    @Test func episodeCardHasProgress() {
        let card = ContentTypeFixtures.episodeCard(progress: 0.45)
        #expect(card.progress == 0.45)
    }

    @Test func episodeCardEpisodeInfoInSubtitle() {
        let card = ContentTypeFixtures.episodeCard(show: "Bluey", episodeInfo: "S3 • E12")
        #expect(card.metadata.first == "S3 • E12")
    }

    // ── Clips / YouTube ───────────────────────────────────────────────────────

    @Test func clipCardHasLandscapeRatio() {
        let card = ContentTypeFixtures.clipCard()
        #expect(card.shape.aspectRatio == .landscapeCard)
    }

    @Test func clipCardRatioIsSixteenNinths() {
        let card = ContentTypeFixtures.clipCard()
        #expect(abs(card.shape.aspectRatio - 16.0 / 9.0) < 0.001)
    }

    @Test func clipCardLandscapeRatioDiffersFromMoviePortraitRatio() {
        let movie = ContentTypeFixtures.movieCard()
        let clip  = ContentTypeFixtures.clipCard()
        #expect(clip.shape.aspectRatio != movie.shape.aspectRatio,
            "Clip and movie cards must have DIFFERENT aspect ratios")
    }

    @Test func clipCardsArrayAllHaveLandscapeRatio() {
        for card in ContentTypeFixtures.clipCards {
            #expect(card.shape.aspectRatio == .landscapeCard,
                "All items in clipCards must be landscape — found portrait in: \(card.title)")
        }
    }

    @Test func movieCardsArrayAllHavePortraitRatio() {
        for card in ContentTypeFixtures.movieCards {
            #expect(card.shape.aspectRatio == .portraitCard,
                "All items in movieCards must be portrait — found landscape in: \(card.title)")
        }
    }

    @Test func tvShowCardsArrayAllHavePortraitRatio() {
        for card in ContentTypeFixtures.tvShowCards {
            #expect(card.shape.aspectRatio == .portraitCard,
                "All items in tvShowCards must be portrait — found landscape in: \(card.title)")
        }
    }
}

// MARK: - Progress bar logic

@MainActor
struct ProgressBarLogicTests {

    private func card(progress: Double?) -> FixtureCard {
        ContentTypeFixtures.card(.poster, title: "T", progress: progress)
    }

    @Test func nilProgressIsHidden() {
        #expect(card(progress: nil).resolvedProgress == nil)
    }

    @Test func positiveProgressIsPropagated() {
        #expect(card(progress: 0.5).resolvedProgress == 0.5)
    }

    @Test func zeroProgressDrawsNoBar() {
        #expect(card(progress: 0.0).resolvedProgress == nil)
    }

    @Test func overFullProgressClampsToAFullBar() {
        let card = card(progress: 1.5)
        #expect(card.progress == 1.5, "The card keeps what it is given")
        #expect(card.resolvedProgress == 1.0, "and draws at most a full bar")
    }

    @Test func nonFiniteOrNegativeProgressDrawsNoBar() {
        #expect(PlinxCardMetrics.clampedProgress(.nan) == nil)
        #expect(PlinxCardMetrics.clampedProgress(.infinity) == nil)
        #expect(PlinxCardMetrics.clampedProgress(-0.2) == nil)
    }

    @Test func progressAtExactlyOneIsFullBar() {
        #expect(card(progress: 1.0).resolvedProgress == 1.0)
    }

    @Test func progressViewClampsItsFill() {
        #expect(PlinxCardProgress(value: 1.4).clampedValue == 1)
        #expect(PlinxCardProgress(value: -1).clampedValue == 0)
        #expect(PlinxCardProgress(value: 0.25).clampedValue == 0.25)
    }

    @Test func progressSaysWhatItMeasures() {
        #expect(PlinxCardProgress(value: 0.5).measure == .watched)
        #expect(PlinxCardProgress.Measure.watched.labelKey == "plinx.card.progress")
        #expect(PlinxCardProgress.Measure.downloading.labelKey == "plinx.card.badge.downloading")
    }
}

// MARK: - Labels

@MainActor
struct CardLabelTests {

    @Test func keepsAtMostTwoMetadataLines() {
        let card = ContentTypeFixtures.card(.poster, title: "T", metadata: ["One", "Two", "Three"])
        #expect(card.metadata == ["One", "Two"])
    }

    @Test func dropsEmptyMetadataLines() {
        #expect(PlinxCardMetrics.metadataLines([nil, "", "  ", "2016", "PG"]) == ["2016", "PG"])
    }
}

// MARK: - Card width constants (layout contract)
//
// SimulatedSectionRow is only compiled on UIKit platforms.

#if canImport(UIKit)
@MainActor
struct CardWidthContractTests {

    /// Portrait cards in section rows are 110pt wide.
    /// Landscape cards are 200pt wide (matching PlinxHomeView.mediaCard).
    /// These values are replicated in SimulatedSectionRow and must stay in sync.

    @Test func portraitCardWidthIs110() {
        #expect(SimulatedSectionRow(title: "T", cards: [], layout: .portrait).cardWidth == 110)
    }

    @Test func landscapeCardWidthIs200() {
        #expect(SimulatedSectionRow(title: "T", cards: [], layout: .landscape).cardWidth == 200)
    }

    @Test func landscapeCardIsWiderThanPortraitCard() {
        let landscape = SimulatedSectionRow(title: "T", cards: [], layout: .landscape).cardWidth
        let portrait  = SimulatedSectionRow(title: "T", cards: [], layout: .portrait).cardWidth
        #expect(landscape > portrait)
    }
}
#endif

// MARK: - Layout type → aspect ratio mapping

@MainActor
struct LayoutTypeRatioMappingTests {

    /// Ensures that the portrait layout produces cards at 2:3 and the
    /// landscape layout produces cards at 16:9 — cross-referencing both.

    @Test func movieFixturesMatchPortraitLayout() {
        // All movie fixtures must match what .portrait layout expects.
        let expectedRatio: CGFloat = .portraitCard
        for card in ContentTypeFixtures.movieCards {
            #expect(card.shape.aspectRatio == expectedRatio)
        }
    }

    @Test func clipFixturesMatchLandscapeLayout() {
        // All clip fixtures must match what .landscape layout expects.
        let expectedRatio: CGFloat = .landscapeCard
        for card in ContentTypeFixtures.clipCards {
            #expect(card.shape.aspectRatio == expectedRatio)
        }
    }

    @Test func episodeFixturesMatchPortraitLayout() {
        let expectedRatio: CGFloat = .portraitCard
        for card in ContentTypeFixtures.episodeCards {
            #expect(card.shape.aspectRatio == expectedRatio)
        }
    }
}
#endif
