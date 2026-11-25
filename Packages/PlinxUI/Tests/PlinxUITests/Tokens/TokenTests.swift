// ─────────────────────────────────────────────────────────────────────────────
// TokenTests.swift — pins the shared design tokens to their step 2 values.
//
// Design-system consolidation step 2 moved these tokens into PlinxUI without
// changing a value. These tests fail if a value drifts before step 3 gives the
// tokens their Plinx values on purpose.
//
// Font roles are SwiftUI-opaque and are checked by the screenshot baselines,
// not here.
// ─────────────────────────────────────────────────────────────────────────────

#if canImport(Testing)
import Testing
import SwiftUI
@testable import PlinxUI

private struct RGBA: Equatable {
    let red: Float
    let green: Float
    let blue: Float
    let opacity: Float

    init(_ color: Color) {
        let resolved = color.resolve(in: EnvironmentValues())
        red = resolved.red
        green = resolved.green
        blue = resolved.blue
        opacity = resolved.opacity
    }

    func isClose(to other: RGBA, tolerance: Float = 0.004) -> Bool {
        abs(red - other.red) <= tolerance
            && abs(green - other.green) <= tolerance
            && abs(blue - other.blue) <= tolerance
            && abs(opacity - other.opacity) <= tolerance
    }
}

private func white(_ opacity: Float) -> RGBA {
    RGBA(red: 1, green: 1, blue: 1, opacity: opacity)
}

private func black(_ opacity: Float) -> RGBA {
    RGBA(red: 0, green: 0, blue: 0, opacity: opacity)
}

private extension RGBA {
    init(red: Float, green: Float, blue: Float, opacity: Float) {
        self.red = red
        self.green = green
        self.blue = blue
        self.opacity = opacity
    }
}

struct ColorTokenTests {
    @Test func textRolesKeepTheirLevels() {
        #expect(RGBA(.textPrimary).isClose(to: white(1)))
        #expect(RGBA(.textSecondary).isClose(to: white(0.65)))
        #expect(RGBA(.textTertiary).isClose(to: white(0.45)))
    }

    @Test func surfacesAndStrokesKeepTheirOpacities() {
        #expect(RGBA(.surfaceSubtle).isClose(to: white(0.09)))
        #expect(RGBA(.surfaceRaised).isClose(to: white(0.14)))
        #expect(RGBA(.strokeSubtle).isClose(to: white(0.18)))
    }

    @Test func scrimAndBadgeKeepTheirOpacities() {
        #expect(RGBA(.overlayScrim).isClose(to: black(0.6)))
        #expect(RGBA(.badgeBackground).isClose(to: black(0.65)))
    }

    @Test func progressRolesKeepTheirValues() {
        #expect(RGBA(.progressTrack).isClose(to: white(0.25)))
        #expect(RGBA(.progressBuffered).isClose(to: white(0.55)))
        #expect(RGBA(.progressFill).isClose(to: white(1)))
    }

    @Test func brandSecondaryIsNeutralLightGray() {
        #expect(RGBA(.brandSecondary).isClose(to: RGBA(red: 0.82, green: 0.82, blue: 0.82, opacity: 1)))
        #expect(RGBA(Color.brandSecondaryForeground).isClose(to: white(1)))
    }

    @Test func appBackgroundIsThePlinxShell() {
        #expect(RGBA(Color.appBackground).isClose(to: RGBA(PlinxBrand.shell)))
        #expect(RGBA(PlinxBrand.shell).isClose(to: RGBA(red: 11 / 255, green: 18 / 255, blue: 14 / 255, opacity: 1)))
    }
}

struct MotionTokenTests {
    @Test func fadesSurviveReduceMotion() {
        #expect(Motion.animation(Motion.crossfade, reduceMotion: true) == Motion.crossfade)
        #expect(Motion.animation(Motion.hero, reduceMotion: true) == Motion.hero)
        #expect(Motion.animation(Motion.ambient, reduceMotion: true) == Motion.ambient)
        #expect(Motion.animation(Motion.controls, reduceMotion: true) == Motion.controls)
    }

    @Test func movementIsDroppedUnderReduceMotion() {
        #expect(Motion.animation(Motion.focus, reduceMotion: true) == nil)
        #expect(Motion.animation(Motion.focusScale, reduceMotion: true) == nil)
        #expect(Motion.animation(Motion.panel, reduceMotion: true) == nil)
        #expect(Motion.animation(Motion.showcase, reduceMotion: true) == nil)
    }

    @Test func everyAnimationPassesThroughWithoutReduceMotion() {
        #expect(Motion.animation(Motion.focus, reduceMotion: false) == Motion.focus)
        #expect(Motion.animation(Motion.panel, reduceMotion: false) == Motion.panel)
    }

    @Test func heroFocusDelayIsOneHundredFiftyMilliseconds() {
        #expect(Motion.heroFocusDelay == .milliseconds(150))
    }
}

struct LayoutMetricTokenTests {
    @Test func pageMarginMatchesThePlatform() {
        #if os(tvOS)
            #expect(LayoutMetrics.pageMargin == 24)
            #expect(LayoutMetrics.detailSectionMargin == 0)
        #else
            #expect(LayoutMetrics.pageMargin == 16)
            #expect(LayoutMetrics.detailSectionMargin == 16)
        #endif
    }

    @Test func controlHeightsKeepTheirValues() {
        #expect(LayoutMetrics.actionButtonHeight == 50)
        #expect(LayoutMetrics.smallActionButtonHeight == 40)
    }

    @Test func cornerRadiiKeepTheirValues() {
        #expect(LayoutMetrics.tileCornerRadius == 18)
        #if os(tvOS)
            #expect(LayoutMetrics.overlayCornerRadius == 28)
        #else
            #expect(LayoutMetrics.overlayCornerRadius == 24)
        #endif
    }

    @Test func cardLabelAndChipSpacingKeepTheirValues() {
        #if os(tvOS)
            #expect(LayoutMetrics.cardLabelSpacing == 20)
            #expect(LayoutMetrics.chipSpacing == 16)
            #expect(LayoutMetrics.railVerticalInset == 20)
            #expect(LayoutMetrics.libraryTileSpacing == 48)
        #else
            #expect(LayoutMetrics.cardLabelSpacing == 8)
            #expect(LayoutMetrics.chipSpacing == 8)
            #expect(LayoutMetrics.railVerticalInset == 0)
            #expect(LayoutMetrics.libraryTileSpacing == 16)
        #endif
    }

    @Test func castCardIsWiderThanItsAvatar() {
        #expect(LayoutMetrics.castCardWidth == LayoutMetrics.castAvatarSize + 24)
    }

    @Test func detailHeroHeightFollowsSixteenByNine() {
        let wide = LayoutMetrics.detailHeroHeight(for: CGSize(width: 800, height: 2000))
        #expect(wide == 450)
        let capped = LayoutMetrics.detailHeroHeight(for: CGSize(width: 1000, height: 600))
        #expect(capped == 330)
        let floored = LayoutMetrics.detailHeroHeight(for: CGSize(width: 300, height: 300))
        #expect(floored == 320)
    }
}
#endif
