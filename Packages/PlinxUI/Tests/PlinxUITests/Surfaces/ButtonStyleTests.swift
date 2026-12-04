// ─────────────────────────────────────────────────────────────────────────────
// ButtonStyleTests.swift — PlinxButtonStyle's roles and defaults
// (docs/product/design-system-consolidation.md, step 5).
// ─────────────────────────────────────────────────────────────────────────────

#if canImport(Testing)
import Testing
import SwiftUI
@testable import PlinxUI

struct ButtonStyleTests {
    @Test func defaultsToAFullWidthPrimary() {
        let style = PlinxButtonStyle()
        #expect(style.role == .primary)
        #expect(style.width == .fill)
        #expect(style.minHeight == nil)
    }

    @Test func shorthandKeepsRoleWidthAndHeight() {
        let style: PlinxButtonStyle = .plinx(.secondary, width: .fit, minHeight: 64)
        #expect(style.role == .secondary)
        #expect(style.width == .fit)
        #expect(style.minHeight == 64)
    }

    @Test func plinkPressSqueezesOnlyWithoutReduceMotion() {
        #expect(PlinkButtonStyle.scale(isPressed: true, reduceMotion: false) == 0.92)
        #expect(PlinkButtonStyle.scale(isPressed: true, reduceMotion: true) == 1)
        #expect(PlinkButtonStyle.scale(isPressed: false, reduceMotion: false) == 1)
    }

    @Test func chipAndTileRolesCarryTheirState() {
        #expect(PlinxButtonStyle.Role.chip(isSelected: true) != .chip(isSelected: false))
        #expect(PlinxButtonStyle.Role.tile(isProminent: true) != .tile(isProminent: false))
    }
}
#endif
