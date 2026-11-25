// ─────────────────────────────────────────────────────────────────────────────
// PlinxUITests.swift — Swift Testing logic tests for PlinxUI components
// ─────────────────────────────────────────────────────────────────────────────
//
// These tests verify component properties and configuration invariants without
// requiring a simulator or UIKit. They run as part of `swift test` on any
// macOS machine.
//
// References: docs/development/ui-testing.md — "Logic" layer
// ─────────────────────────────────────────────────────────────────────────────

#if canImport(Testing)
import Testing
import SwiftUI
#if canImport(AppKit)
import AppKit
#endif
@testable import PlinxUI

// MARK: - Brand and glass

@MainActor
struct PlinxBrandAndGlassTests {

    @Test func standardGlassCornerRadiusIsTheGlassToken() {
        #expect(PlinxGlassVariant.standard.cornerRadius == Radius.glass)
        #expect(PlinxGlassVariant.compact.cornerRadius == Radius.compact)
        #expect(PlinxGlassVariant.hero.cornerRadius == Radius.hero)
    }

    @Test func standardGlassOpacitiesAreInRange() {
        let glass = PlinxGlassVariant.standard
        #expect(glass.highlightOpacity >= 0 && glass.highlightOpacity <= 1)
        #expect(glass.shadowOpacity >= 0 && glass.shadowOpacity <= 1)
    }

    @Test func standardGlassOffsetsCreateDepth() {
        // Highlight and shadow must be offset in opposite-ish directions to
        // create the Liquid Glass depth illusion.
        let glass = PlinxGlassVariant.standard
        let highlightMag = abs(glass.highlightOffset.width) + abs(glass.highlightOffset.height)
        let shadowMag    = abs(glass.shadowOffset.width)    + abs(glass.shadowOffset.height)
        #expect(highlightMag > 0)
        #expect(shadowMag > 0)
    }

    #if canImport(AppKit)
    @Test func canonicalBrandColorsUseExactSRGBComponents() throws {
        let lime = try #require(NSColor(PlinxBrand.lime).usingColorSpace(.sRGB))
        let teal = try #require(NSColor(PlinxBrand.teal).usingColorSpace(.sRGB))
        let shell = try #require(NSColor(PlinxBrand.shell).usingColorSpace(.sRGB))

        #expect(abs(lime.redComponent - 158.0 / 255.0) < 0.0001)
        #expect(abs(lime.greenComponent - 238.0 / 255.0) < 0.0001)
        #expect(abs(lime.blueComponent - 115.0 / 255.0) < 0.0001)
        #expect(abs(teal.redComponent - 57.0 / 255.0) < 0.0001)
        #expect(abs(teal.greenComponent - 158.0 / 255.0) < 0.0001)
        #expect(abs(teal.blueComponent - 145.0 / 255.0) < 0.0001)
        #expect(abs(shell.redComponent - 11.0 / 255.0) < 0.0001)
        #expect(abs(shell.greenComponent - 18.0 / 255.0) < 0.0001)
        #expect(abs(shell.blueComponent - 14.0 / 255.0) < 0.0001)
    }
    #endif

    @Test func ambientBrandTokensStayWithinRestrainedOpacityBudget() {
        #expect(PlinxBrand.Ambient.restrainedLimeOpacity == 0.04)
        #expect(PlinxBrand.Ambient.restrainedTealOpacity == 0.06)
        #expect(PlinxBrand.Ambient.heroLimeOpacity == 0.06)
        #expect(PlinxBrand.Ambient.heroTealOpacity == 0.08)
        #expect(PlinxBrand.Ambient.limeCenter == UnitPoint(x: 0.08, y: 0.02))
        #expect(PlinxBrand.Ambient.tealCenter == UnitPoint(x: 0.94, y: 0.96))
    }
}

// MARK: - PlinxMediaCard

@MainActor
struct PlinxMediaCardTests {

    @Test func shapesHaveTheirAspectRatios() {
        #expect(abs(PlinxCardShape.poster.aspectRatio - 2.0 / 3.0) < 0.0001)
        #expect(abs(PlinxCardShape.landscape.aspectRatio - 16.0 / 9.0) < 0.0001)
        #expect(abs(PlinxCardShape.folder.aspectRatio - 2.0 / 3.0) < 0.0001)
    }

    @Test func artworkHeightFollowsTheShape() {
        #expect(PlinxCardShape.poster.artworkHeight(forWidth: 110) == 165)
        #expect(PlinxCardShape.landscape.artworkHeight(forWidth: 320) == 180)
    }

    @Test func folderTakesAnExplicitHeight() {
        let folder = PlinxMediaCard.folder(title: "Holiday Specials", width: 320, height: 180)
        #expect(folder.resolvedArtworkHeight == 180)
        #expect(folder.showsLabels == false)
        #expect(PlinxMediaCard.folder(title: "T", width: 120).resolvedArtworkHeight == 180)
    }

    @Test func optionalPartsDefaultToNil() {
        let card = ContentTypeFixtures.card(.poster, title: "Test")
        #expect(card.metadata.isEmpty)
        #expect(card.badge == nil)
        #expect(card.progress == nil)
        #expect(card.rating == nil)
        #expect(card.status == nil)
        #expect(card.isFocused == false)
        #expect(card.thumbnailIdentifier == nil)
    }

    @Test func titleIsPropagated() {
        #expect(ContentTypeFixtures.card(.poster, title: "Adventure Time").title == "Adventure Time")
    }

    @Test func badgesExposeStableIdentifiers() {
        #expect(PlinxCardBadge.watched.accessibilityIdentifier == "card.badge.watched")
        #expect(PlinxCardBadge.unwatched(3).accessibilityIdentifier == "card.badge.unwatched")
        #expect(PlinxCardBadge.downloaded.accessibilityIdentifier == "card.badge.downloaded")
        #expect(PlinxCardBadge.downloading(0.4).accessibilityIdentifier == "card.badge.downloading")
    }

    @Test func onlyWatchStatusUsesTheAccent() {
        for status in PlinxCardStatus.allCases {
            #expect(status.isProminent == (status == .watch))
        }
    }

    @Test func requestStatusBadgeUsesTheAccentOnlyWhenProminent() {
        let waiting = PlinxRequestStatusBadge("Waiting", systemImage: "clock.fill")
        let ready = PlinxRequestStatusBadge("Ready", systemImage: "play.circle.fill", isProminent: true)
        #expect(waiting.isProminent == false)
        #expect(waiting.foreground == .textPrimary)
        #expect(ready.foreground == .selectionAccent)
    }

    @Test func cardInsetsMatchTheSpecification() {
        #expect(PlinxCardMetrics.badgeInset == 8)
        #expect(PlinxCardMetrics.progressInset == 10)
        #expect(PlinxCardMetrics.hairlineOpacity == 0.08)
        #expect(PlinxCardMetrics.cornerRadius == Radius.card)
        #if os(tvOS)
            #expect(PlinxCardMetrics.progressHeight == 6)
        #else
            #expect(PlinxCardMetrics.progressHeight == 4)
        #endif
    }

    @Test func appleTVLabelSpacingClearsTheFocusedCard() {
        // The label gap on Apple TV reserves the focus halo: half the 1.08 scale growth plus the 4-point ring, for
        // artwork up to 390 points tall (Library posters are 300, the tallest grid cards about 375).
        let needed = PlinxCardMetrics.focusClearance(forArtworkHeight: PlinxCardMetrics.tvLargestClearedArtworkHeight)
        #expect(PlinxCardMetrics.tvLabelSpacing >= needed)
        #expect(abs(PlinxCardMetrics.focusClearance(forArtworkHeight: 300) - 16) < 0.0001)
    }
}

// MARK: - PlinxStateView

@MainActor
struct PlinxStateViewTests {

    @Test func eachKindHasItsGlyph() {
        #expect(PlinxStateView.Kind.empty.systemImage == "sparkles.tv")
        #expect(PlinxStateView.Kind.error.systemImage == "wifi.exclamationmark")
        #expect(PlinxStateView.Kind.offline.systemImage == "wifi.slash")
        #expect(PlinxStateView.Kind.unavailable.systemImage == "eye.slash")
    }

    @Test func retryDrawsOnlyOnErrors() {
        for kind in PlinxStateView.Kind.allCases {
            #expect(PlinxStateView(kind, onRetry: {}).showsRetry == (kind == .error))
        }
        #expect(PlinxStateView(.error).showsRetry == false)
    }

    @Test func downloadsActionDrawsOnlyOffline() {
        for kind in PlinxStateView.Kind.allCases {
            #expect(PlinxStateView(kind, onGoToDownloads: {}).showsDownloads == (kind == .offline))
        }
        #expect(PlinxStateView(.offline).showsDownloads == false)
    }

    @Test func unavailableNeverShowsCallerCopy() {
        // The unavailable state must never name a title the safety boundary refused, so it ignores any title or
        // message it is given.
        let view = PlinxStateView(.unavailable, title: "Secret Movie", message: "Secret Movie is hidden")
        #expect(view.resolvedTitle.key == "plinx.state.unavailable.title")
        #expect(view.resolvedMessage == nil)
        #expect(PlinxStateView(.unavailable, verbatimMessage: "Secret Movie").resolvedMessage == nil)
    }

    @Test func otherKindsTakeCallerCopy() {
        let view = PlinxStateView(.empty, title: "No Requests Yet")
        #expect(view.resolvedTitle.key == "No Requests Yet")
        #expect(PlinxStateView(.error).resolvedTitle.key == "plinx.state.error.title")
        #expect(PlinxStateView(.error, verbatimMessage: "Server said no").resolvedMessage != nil)
    }

    @Test func messageFallsBackToTheDefaultUnlessTheCallerSaysNone() {
        #expect(PlinxStateView(.empty).resolvedMessage != nil)
        #expect(PlinxStateView(.empty, title: "No Images Available", verbatimMessage: nil).resolvedMessage == nil)
    }

    @Test func kindsExposeStableIdentifiers() {
        #expect(PlinxStateView.Kind.empty.accessibilityIdentifier == "state.empty")
        #expect(PlinxStateView.Kind.unavailable.accessibilityIdentifier == "state.unavailable")
    }
}

// MARK: - Plinx loading system

@MainActor
struct PlinxLoadingIndicatorTests {

    @Test func defaultsToCompactTransparentIndicator() {
        let indicator = PlinxLoadingIndicator()
        #expect(indicator.size == .compact)
        #expect(indicator.surface == .transparent)
        #expect(indicator.accessibilityIdentifier == "plinx.loading.indicator")
    }

    @Test func supportsCompactRegularAndHeroGeometry() {
        #expect(PlinxLoadingSize.compact.dimension < PlinxLoadingSize.regular.dimension)
        #expect(PlinxLoadingSize.regular.dimension < PlinxLoadingSize.hero.dimension)
        #expect(PlinxLoadingSize.compact.cornerRadius > 0)
        #expect(PlinxLoadingSize.regular.cornerRadius > 0)
        #expect(PlinxLoadingSize.hero.cornerRadius > 0)
    }

    @Test func videoVariantKeepsSelectedPublicConfiguration() {
        let indicator = PlinxLoadingIndicator(
            size: .hero,
            surface: .video,
            label: "Buffering…",
            accessibilityIdentifier: "player.buffering.plinx"
        )
        #expect(indicator.size == .hero)
        #expect(indicator.surface == .video)
        #expect(indicator.accessibilityIdentifier == "player.buffering.plinx")
    }

    @Test func fixedPhaseSupportIsInternalAndDoesNotChangeHeroGeometry() {
        let firstPhase = PlinxLoadingIndicator(
            size: .hero,
            surface: .glass,
            fixedAnimationPhase: 0.125
        )
        let laterPhase = PlinxLoadingIndicator(
            size: .hero,
            surface: .glass,
            fixedAnimationPhase: 0.875
        )

        #expect(firstPhase.fixedAnimationPhase == 0.125)
        #expect(laterPhase.fixedAnimationPhase == 0.875)
        #expect(firstPhase.size == laterPhase.size)
        #expect(firstPhase.size.dimension == laterPhase.size.dimension)
        #expect(firstPhase.size.cornerRadius == laterPhase.size.cornerRadius)
    }

    @Test func perimeterPolicyNormalizesWrapsAndResolvesReduceMotion() {
        #expect(PlinxLoadingPerimeterPolicy.normalizedPhase(-0.25) == 0.75)
        #expect(PlinxLoadingPerimeterPolicy.normalizedPhase(1.25) == 0.25)
        #expect(PlinxLoadingPerimeterPolicy.normalizedPhase(.nan) == 0)
        #expect(PlinxLoadingPerimeterPolicy.normalizedPhase(.infinity) == 0)
        #expect(PlinxLoadingPerimeterPolicy.normalizedPhase(-.infinity) == 0)
        #expect(PlinxLoadingPerimeterPolicy.presentation(reduceMotion: true, phase: 0.5) == .staticGradient)
        let result = PlinxLoadingPerimeterPolicy.presentation(reduceMotion: false, phase: 1.25)
        #expect(result == .animated(startAngle: 90, endAngle: 450))
    }

    @Test func progressStyleCanBeInstalledAtTheAppRoot() {
        _ = PlinxProgressViewStyle()
    }

    @Test func loadingRolesMapToTheirPrescribedBeaconConfigurations() {
        #expect(PlinxLoadingRole.appTransition.indicatorSize == .hero)
        #expect(PlinxLoadingRole.appTransition.indicatorSurface == .glass)
        #expect(PlinxLoadingRole.appTransition.usesFullLockup)
        #expect(PlinxLoadingRole.content.indicatorSize == .regular)
        #expect(PlinxLoadingRole.content.indicatorSurface == .glass)
        #expect(PlinxLoadingRole.inline.indicatorSize == .compact)
        #expect(PlinxLoadingRole.inline.indicatorSurface == .transparent)
        #expect(PlinxLoadingRole.playback.indicatorSize == .playback)
        #expect(PlinxLoadingRole.playback.indicatorSurface == .video)
    }

    @Test func loadingStatePreservesCallerOwnedLocalizationResources() {
        let label = LocalizedStringResource("Please wait")
        let state = PlinxLoadingStateView(role: .content, label: label)
        #expect(state.role == .content)
        #expect(state.label != nil)
    }

    @Test func calmPremiumFocusStyleKeepsSelectionAndFocusPoliciesDistinct() {
        let style = PlinxFocusSurfaceStyle.calmPremium
        #expect(style.selectionOpacity < style.focusRingOpacity)
        #expect(style.focusedScale > 1)
        #expect(style.focusedScale < 1.1)
        #expect(style.focusedShadowRadius > 0)
        #expect(style.cornerRadius == 18)
        #expect(style.focusedFillOpacity == nil)
    }

    @Test func focusSurfaceStyleSupportsPerShapeGeometryAndFocusedFill() {
        let style = PlinxFocusSurfaceStyle(
            cornerRadius: 20,
            focusedFillOpacity: 0.14
        )

        #expect(style.cornerRadius == 20)
        #expect(style.focusedFillOpacity == 0.14)
    }

    @Test func reduceMotionSuppressesScaleWithoutChangingFocusConfiguration() {
        let style = PlinxFocusSurfaceStyle(
            focusRingOpacity: 0.91,
            focusedScale: 1.08,
            focusedFillOpacity: 0.14
        )

        #expect(style.resolvedScale(isFocused: true, reduceMotion: false) == 1.08)
        #expect(style.resolvedScale(isFocused: true, reduceMotion: true) == 1)
        #expect(style.focusRingOpacity == 0.91)
        #expect(style.focusedFillOpacity == 0.14)
    }
}
#endif
