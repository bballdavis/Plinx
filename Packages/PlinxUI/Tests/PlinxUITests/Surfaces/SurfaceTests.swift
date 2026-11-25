// ─────────────────────────────────────────────────────────────────────────────
// SurfaceTests.swift — the glass roles and the Apple TV card focus
// (docs/product/design-system-consolidation.md, step 4).
// ─────────────────────────────────────────────────────────────────────────────

#if canImport(Testing)
import Testing
import SwiftUI
@testable import PlinxUI

struct CardFocusTests {
    @Test func focusedCardScalesUnlessReduceMotion() {
        #expect(PlinxCardFocus.resolvedScale(isFocused: true, reduceMotion: false) == 1.08)
        #expect(PlinxCardFocus.resolvedScale(isFocused: true, reduceMotion: true) == 1)
        #expect(PlinxCardFocus.resolvedScale(isFocused: false, reduceMotion: false) == 1)
    }

    @Test func ringSitsOutsideTheArtworkBounds() {
        let lineWidth = PlinxCardFocus.ringWidth
        let outset = PlinxCardFocus.ringOutset(lineWidth: lineWidth)
        // The ring is stroked centred on a path `outset` outside the artwork: its inner edge must not cross the
        // artwork edge, and the whole ring lies outside the artwork.
        let innerEdge = outset - lineWidth / 2
        let outerEdge = outset + lineWidth / 2
        #expect(lineWidth == 4)
        #expect(innerEdge == 0)
        #expect(outerEdge == lineWidth)
    }

    @Test func labelsStayClearOfTheScaledCard() {
        #expect(abs(PlinxCardFocus.labelOffset(cardHeight: 200, isFocused: true, reduceMotion: false) - 8) < 0.0001)
        #expect(PlinxCardFocus.labelOffset(cardHeight: 200, isFocused: true, reduceMotion: true) == 0)
        #expect(PlinxCardFocus.labelOffset(cardHeight: 200, isFocused: false, reduceMotion: false) == 0)
    }
}

struct GlassRoleTests {
    private static let roles: [PlinxGlassRole] = [.chrome(), .chrome(isActive: true), .control(), .panel, .video]

    @Test func everyRoleTurnsOpaqueUnderReduceTransparency() {
        for role in Self.roles {
            #expect(role.drawsOpaque(reduceTransparency: true, prefersOpaqueVideoOverlays: false))
        }
    }

    @Test func onlyVideoGlassTurnsOpaqueOnOldAppleTVs() {
        #expect(PlinxGlassRole.video.drawsOpaque(reduceTransparency: false, prefersOpaqueVideoOverlays: true))
        for role in [PlinxGlassRole.chrome(), .control(), .panel] {
            #expect(!role.drawsOpaque(reduceTransparency: false, prefersOpaqueVideoOverlays: true))
        }
    }

    @Test func glassIsMaterialByDefault() {
        for role in Self.roles {
            #expect(!role.drawsOpaque(reduceTransparency: false, prefersOpaqueVideoOverlays: false))
        }
    }

    /// The frozen player header (`PlayerHeaderButtonChrome` in the app) draws with these constants, so changing one
    /// changes the frozen chrome: they are pinned to the header's original values.
    @Test func chromeConstantsKeepTheFrozenPlayerHeaderValues() {
        #expect(PlinxGlassMetrics.chromeStrokeOpacity == 0.42)
        #expect(PlinxGlassMetrics.chromeActiveStrokeOpacity == 0.85)
        #expect(PlinxGlassMetrics.chromeShadowOpacity == 0.14)
        #expect(PlinxGlassMetrics.chromeShadowRadius == 10)
        #expect(PlinxGlassMetrics.chromeShadowY == 6)
    }

    @Test func panelKeepsUpstreamsLegibleBaseAndShadow() {
        #expect(PlinxGlassMetrics.panelBaseOpacity == 0.5)
        #expect(PlinxGlassMetrics.panelShadowOpacity == 0.35)
        #expect(PlinxGlassMetrics.panelShadowRadius == 30)
        #expect(PlinxGlassMetrics.panelShadowY == 8)
        #expect(PlinxGlassMetrics.opaqueOverlayOpacity == 0.88)
    }

    @Test func controlVariantsUseTheRadiusTokens() {
        #expect(PlinxGlassVariant.standard.cornerRadius == Radius.glass)
        #expect(PlinxGlassVariant.compact.cornerRadius == Radius.compact)
        #expect(PlinxGlassVariant.hero.cornerRadius == Radius.hero)
    }

    @Test func settingsFocusStyleDoesNotScale() {
        let style = PlinxFocusSurfaceStyle.tvSettings(cornerRadius: 16)
        #expect(style.focusedScale == 1)
        #expect(style.cornerRadius == 16)
        #expect(style.focusedFillOpacity == 0.14)
        #expect(style.resolvedScale(isFocused: true, reduceMotion: false) == 1)
    }

    @Test func buttonFocusStyleIsTheCalmDefaultWithALightFill() {
        let style = PlinxFocusSurfaceStyle.tvButton(cornerRadius: 12)
        #expect(style.focusedScale == PlinxFocusSurfaceStyle.calmPremium.focusedScale)
        #expect(style.focusedShadowRadius == PlinxFocusSurfaceStyle.calmPremium.focusedShadowRadius)
        #expect(style.cornerRadius == 12)
        #expect(style.focusedFillOpacity == 0.12)
    }
}

struct RowSurfaceTests {
    /// The Apple TV player's track panel drew these values before the row surface took them over.
    @Test func selectedRowKeepsTheTrackPanelAccent() {
        #expect(PlinxRowSurfaceMetrics.selectedFillOpacity == 0.14)
        #expect(PlinxRowSurfaceMetrics.selectedStrokeOpacity == 0.5)
        #expect(PlinxRowSurfaceMetrics.selectedStrokeWidth == 1.5)
        #expect(PlinxRowSurfaceMetrics.strokeWidth == 1)
    }
}

struct VideoScrimTests {
    /// The controls scrims sit behind the frozen player chrome (`PlayerControlsBackground`), so they keep the values
    /// the chrome was frozen with.
    @Test func controlsScrimsKeepTheFrozenChromeValues() {
        #expect(PlinxVideoScrimMetrics.controlsTopOpacity == 0.55)
        #expect(PlinxVideoScrimMetrics.controlsBottomOpacity == 0.7)
    }

    @Test func panelAndPauseScrimsKeepTheirOpacities() {
        #expect(PlinxVideoScrimMetrics.panelOpacity == 0.75)
        #expect(PlinxVideoScrimMetrics.panelEndOpacity == 0.9)
        #expect(PlinxVideoScrimMetrics.pauseDimOpacity == 0.35)
        #expect(PlinxVideoScrimMetrics.pauseCornerOpacity == 0.85)
        #expect(PlinxVideoScrimMetrics.pauseCornerMidOpacity == 0.5)
    }

    @Test func pauseDimIsBlack() {
        let resolved = PlinxVideoScrim.pauseDim.resolve(in: EnvironmentValues())
        #expect(resolved.red == 0 && resolved.green == 0 && resolved.blue == 0)
        #expect(abs(Double(resolved.opacity) - 0.35) < 0.004)
    }
}
#endif
