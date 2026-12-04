// ─────────────────────────────────────────────────────────────────────────────
// TokenTests.swift — pins the shared design tokens to their Plinx values
// (docs/product/branding.md, "Design tokens"). A failing test here means a
// value changed: update branding in the same change, or put the value back.
//
// Fonts compare equal only when built the same way, so the fixed-size glyph
// roles of the touch remote are pinned here; the other font roles are checked
// by the screenshot baselines.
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
    @Test func textRolesHaveFourLevels() {
        #expect(RGBA(.textPrimary).isClose(to: white(1)))
        #expect(RGBA(.textSupporting).isClose(to: RGBA(red: 0.82, green: 0.82, blue: 0.82, opacity: 1)))
        #expect(RGBA(.textSecondary).isClose(to: white(0.65)))
        #expect(RGBA(.textTertiary).isClose(to: white(0.55)))
    }

    @Test func surfacesAndStrokesKeepTheirOpacities() {
        #expect(RGBA(.surfaceSubtle).isClose(to: white(0.08)))
        #expect(RGBA(.surfaceRaised).isClose(to: white(0.14)))
        #expect(RGBA(.strokeSubtle).isClose(to: white(0.18)))
        #expect(RGBA(.strokeHairline).isClose(to: white(Float(PlinxCardMetrics.hairlineOpacity))))
        #expect(RGBA(.surfaceSolid).isClose(to: RGBA(PlinxBrand.surface)))
    }

    @Test func scrimAndBadgeKeepTheirOpacities() {
        #expect(RGBA(.overlayScrim).isClose(to: black(0.6)))
        #expect(RGBA(.badgeBackground).isClose(to: black(0.65)))
    }

    @Test func progressRolesUseTheAccentFill() {
        #expect(RGBA(.progressTrack).isClose(to: white(0.30)))
        #expect(RGBA(.progressBuffered).isClose(to: white(0.55)))
        #expect(RGBA(.progressFill).isClose(to: RGBA(.accentColor)))
    }

    @Test func accentRolesFollowTheEnvironmentAccent() {
        #expect(RGBA(.selectionAccent).isClose(to: RGBA(.accentColor)))
        let accent = RGBA(.accentColor)
        let stroke = RGBA(.strokeAccent)
        #expect(stroke.isClose(to: RGBA(red: accent.red, green: accent.green, blue: accent.blue, opacity: 0.42)))
    }

    @Test func statusRolesAreRedOrangeAndGreen() {
        #expect(RGBA(.destructive).isClose(to: RGBA(.red)))
        #expect(RGBA(.warning).isClose(to: RGBA(.orange)))
        #expect(RGBA(.success).isClose(to: RGBA(.green)))
    }

    @Test func appBackgroundIsThePlinxShell() {
        #expect(RGBA(Color.appBackground).isClose(to: RGBA(PlinxBrand.shell)))
        #expect(RGBA(PlinxBrand.shell).isClose(to: RGBA(red: 11 / 255, green: 18 / 255, blue: 14 / 255, opacity: 1)))
    }
}

struct RadiusTokenTests {
    @Test func radiiMatchBranding() {
        #expect(Radius.badge == 6)
        #expect(Radius.compact == 12)
        #expect(Radius.control == 16)
        #expect(Radius.row == 18)
        #expect(Radius.controlLarge == 20)
        #expect(Radius.glass == 22)
        #expect(Radius.hero == 28)
        #if os(tvOS)
            #expect(Radius.card == 18)
            #expect(Radius.overlay == 28)
        #else
            #expect(Radius.card == 14)
            #expect(Radius.overlay == 24)
        #endif
    }
}

struct IconSizeTokenTests {
    @Test func glyphSizesMatchBranding() {
        #expect(IconSize.notice == 56)
        #expect(IconSize.prompt == 48)
        #expect(IconSize.rowAction == 40)
        #expect(IconSize.placeholder == 36)
        #expect(IconSize.control == 24)
        #expect(IconSize.fact == 12)
        #if os(tvOS)
            #expect(IconSize.state == 88)
            #expect(IconSize.tile == 40)
            #expect(IconSize.badge == 16)
        #else
            #expect(IconSize.state == 64)
            #expect(IconSize.tile == 24)
            #expect(IconSize.badge == 13)
        #endif
    }
}

struct TypeRoleTokenTests {
    @Test func touchRemoteGlyphsKeepTheirSizes() {
        #expect(Font.tileGlyph == .system(size: 30, weight: .bold))
        #expect(Font.tileGlyphProminent == .system(size: 44, weight: .black))
        #expect(Font.tileGlyphLabeled == .system(size: 34, weight: .semibold))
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

    @Test func focusEasesOutOverEighteenHundredths() {
        #expect(Motion.focus == .easeOut(duration: 0.18))
    }

    @Test func pressAndInteractiveAreShortSprings() {
        #expect(Motion.press == .spring(response: 0.25, dampingFraction: 0.8))
        #expect(Motion.interactive == .spring(response: 0.3, dampingFraction: 0.7))
        #expect(Motion.animation(Motion.press, reduceMotion: true) == nil)
        #expect(Motion.animation(Motion.interactive, reduceMotion: true) == nil)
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

    @Test func sideStatusAreaIsAWideInsetOnOneSideOnly() {
        // An open iPhone Duo's status column on either side; vertical insets are never part of it.
        let trailing = LayoutMetrics.sideStatusAreaInsets(EdgeInsets(top: 24, leading: 0, bottom: 20, trailing: 150))
        #expect(trailing == EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 150))
        let leading = LayoutMetrics.sideStatusAreaInsets(EdgeInsets(top: 0, leading: 100, bottom: 20, trailing: 4))
        #expect(leading == EdgeInsets(top: 0, leading: 100, bottom: 0, trailing: 4))
        // A landscape phone's camera housing insets both sides alike; portrait phones and iPads inset neither.
        #expect(LayoutMetrics.sideStatusAreaInsets(EdgeInsets(top: 0, leading: 62, bottom: 21, trailing: 62)) == EdgeInsets())
        #expect(LayoutMetrics.sideStatusAreaInsets(EdgeInsets(top: 62, leading: 0, bottom: 34, trailing: 0)) == EdgeInsets())
        // A narrow one-sided inset is not a status area.
        #expect(LayoutMetrics.sideStatusAreaInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 40)) == EdgeInsets())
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
