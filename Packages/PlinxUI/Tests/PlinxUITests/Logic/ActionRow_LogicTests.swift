// ─────────────────────────────────────────────────────────────────────────────
// ActionRow_LogicTests.swift — how PlinxActionRow wraps the actions under a
// title's Play button: all on one row while each keeps its minimum width,
// otherwise balanced rows (five become 3 + 2, four become 2 × 2).
// ─────────────────────────────────────────────────────────────────────────────

#if canImport(Testing)
import Testing
import SwiftUI
@testable import PlinxUI

struct ActionRowLayoutTests {
    @Test func `every action shares one row while each keeps its minimum width`() {
        // An iPhone 17 Pro's 370-point content width holds five 60-point actions.
        #expect(PlinxActionRow.columnCount(itemCount: 5, width: 370, spacing: 10, minimumItemWidth: 60) == 5)
        #expect(PlinxActionRow.columnCount(itemCount: 4, width: 370, spacing: 10, minimumItemWidth: 60) == 4)
        #expect(PlinxActionRow.columnCount(itemCount: 3, width: 370, spacing: 10, minimumItemWidth: 60) == 3)
    }

    @Test func `narrow rows wrap into balanced rows`() {
        // Large Dynamic Type scales the minimum: five actions become 3 + 2, four become 2 × 2.
        #expect(PlinxActionRow.columnCount(itemCount: 5, width: 370, spacing: 10, minimumItemWidth: 90) == 3)
        #expect(PlinxActionRow.columnCount(itemCount: 4, width: 370, spacing: 10, minimumItemWidth: 120) == 2)
        #expect(PlinxActionRow.rows(itemCount: 5, columns: 3) == [0 ..< 3, 3 ..< 5])
        #expect(PlinxActionRow.rows(itemCount: 4, columns: 2) == [0 ..< 2, 2 ..< 4])
    }

    @Test func `a row too narrow for two actions stacks them`() {
        #expect(PlinxActionRow.columnCount(itemCount: 4, width: 200, spacing: 10, minimumItemWidth: 150) == 1)
        #expect(PlinxActionRow.rows(itemCount: 2, columns: 1) == [0 ..< 1, 1 ..< 2])
    }

    @Test func `no actions and an unbounded width keep a sensible count`() {
        #expect(PlinxActionRow.columnCount(itemCount: 0, width: 370, spacing: 10, minimumItemWidth: 60) == 1)
        #expect(PlinxActionRow.rows(itemCount: 0, columns: 1).isEmpty)
        #expect(PlinxActionRow.columnCount(itemCount: 4, width: .infinity, spacing: 10, minimumItemWidth: 60) == 4)
    }
}
#endif
