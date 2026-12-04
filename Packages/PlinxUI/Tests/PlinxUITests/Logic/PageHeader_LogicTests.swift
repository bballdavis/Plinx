// ─────────────────────────────────────────────────────────────────────────────
// PageHeader_LogicTests.swift — the one iPhone and iPad page header
// (PlinxPageHeader, docs/product/branding.md, "Page header"): its insets and
// spacing, and a row as tall as a chrome button whatever the page puts in it,
// so pages and library tabs never place their headers differently.
// ─────────────────────────────────────────────────────────────────────────────

#if canImport(Testing)
import Testing
import SwiftUI
@testable import PlinxUI

@MainActor
private func renderedSize(_ view: some View, controlSideLength: CGFloat = 52) -> CGSize {
    let renderer = ImageRenderer(
        content: view.environment(\.plinxChromeControlSideLength, controlSideLength)
    )
    renderer.scale = 1
    return renderer.cgImage.map { CGSize(width: $0.width, height: $0.height) } ?? .zero
}

/// A stand-in chrome button of the given side.
private func control(_ side: CGFloat) -> some View {
    Color.clear.frame(width: side, height: side)
}

struct PageHeaderMetricsTests {
    @Test func `the header keeps one inset and spacing on every page`() {
        #expect(PageHeaderMetrics.horizontalPadding == 16)
        #expect(PageHeaderMetrics.topPadding == 8)
        #expect(PageHeaderMetrics.bottomPadding == 10)
        #expect(PageHeaderMetrics.itemSpacing == 12)
        #expect(PageHeaderMetrics.trailingSpacing == 8)
        #expect(PageHeaderMetrics.defaultControlSideLength == 52)
        #expect(PageHeaderMetrics.height(rowHeight: 52) == 70)
    }

    @Test func `the default chrome side is the medium button`() {
        #expect(EnvironmentValues().plinxChromeControlSideLength == 52)
    }

    @Test func `a tab's identity follows the row up to the lockup's cap`() {
        #expect(PageHeaderMetrics.tabIdentityHeight(rowHeight: 39) == 39)
        #expect(PageHeaderMetrics.tabIdentityHeight(rowHeight: 52) == 52)
        #expect(PageHeaderMetrics.tabIdentityHeight(rowHeight: 78) == 56)
    }

    @Test func `a tab's title starts where Home's Plinx mark does`() {
        // The mark sits 47.4 of its 260 canvas units into the lockup.
        let inset = PageHeaderMetrics.tabIdentityLeadingInset(identityHeight: 52)
        #expect(abs(inset - 52 * 47.40579710144927 / 260) < 0.0001)
        #expect(abs(inset - 9.48) < 0.01)
    }

    @Test func `a tab's title is as tall as the wordmark at every button size`() {
        #expect(PageHeaderMetrics.tabTitleFontSize(rowHeight: 39) == 34)
        #expect(PageHeaderMetrics.tabTitleFontSize(rowHeight: 52) == 46)
        #expect(PageHeaderMetrics.tabTitleFontSize(rowHeight: 78) == 49)
    }
}

@MainActor
struct PageHeaderLayoutTests {
    @Test func `a back button alone makes a row as tall as a chrome button`() {
        let size = renderedSize(PlinxPageHeader { control(52) })
        #expect(size.height == PageHeaderMetrics.height(rowHeight: 52))
        // A wider Back button widens the header by exactly the difference: nothing else in the row depends on it.
        let wider = renderedSize(PlinxPageHeader { control(78) })
        let growth: CGFloat = wider.width - size.width
        #expect(growth == 26)
    }

    @Test func `a page without buttons puts its title in the same row height`() {
        let titled = renderedSize(PlinxPageHeader(title: { control(20) }, trailing: { EmptyView() }))
        let withButtons = renderedSize(PlinxPageHeader(title: { control(20) }, trailing: { control(52) }))
        #expect(titled.height == withButtons.height)
        #expect(titled.height == PageHeaderMetrics.height(rowHeight: 52))
    }

    @Test func `a tab's large title keeps the row a button tall`() {
        // Home's lockup and a tab's title share the row: neither makes the top bar taller than the buttons.
        for side: CGFloat in [39, 52, 78] {
            let tab = renderedSize(
                PlinxPageHeader(title: { PlinxPageTitle(Text(verbatim: "Library"), role: .tab) }, trailing: { control(side) }),
                controlSideLength: side
            )
            #expect(tab.height == PageHeaderMetrics.height(rowHeight: side))
        }
    }

    @Test func `a tab's title draws at its full size inside the lockup's box`() {
        // The line is taller than the lockup's 52 points; fitting it to that height would shrink the letters below
        // the wordmark's. Only the width may shrink it, so with room to spare it is as wide as the plain text.
        let fontSize = PageHeaderMetrics.tabTitleFontSize(rowHeight: 52)
        let title = renderedSize(PlinxPageTitle(Text(verbatim: "Library"), role: .tab))
        let plain = renderedSize(Text(verbatim: "Library").font(.system(size: fontSize, weight: .bold)).fixedSize())
        let inset = PageHeaderMetrics.tabIdentityLeadingInset(identityHeight: 52)
        #expect(abs(title.width - inset.rounded(.up) - plain.width) <= 1)
        #expect(title.height == 52)
    }

    @Test func `the row follows the parent's button size`() {
        let large = renderedSize(PlinxPageHeader { control(78) }, controlSideLength: 78)
        let small = renderedSize(PlinxPageHeader { control(39) }, controlSideLength: 39)
        #expect(large.height == PageHeaderMetrics.height(rowHeight: 78))
        #expect(small.height == PageHeaderMetrics.height(rowHeight: 39))
    }

    @Test func `content taller than a button grows the row`() {
        // A large Dynamic Type title: the row grows instead of clipping it.
        let size = renderedSize(PlinxPageHeader(title: { control(64) }, trailing: { EmptyView() }))
        #expect(size.height == PageHeaderMetrics.height(rowHeight: 64))
    }

    @Test func `trailing buttons sit closer together than the row's items`() {
        let one = renderedSize(
            PlinxPageHeader(leading: { control(52) }, title: { control(0) }, trailing: { control(52) })
        )
        let two = renderedSize(
            PlinxPageHeader(
                leading: { control(52) },
                title: { control(0) },
                trailing: {
                    control(52)
                    control(52)
                }
            )
        )
        let none = renderedSize(PlinxPageHeader(leading: { control(52) }, title: { control(0) }))
        // A second trailing button adds its width and the trailing gap; the first adds the item gap too.
        #expect(two.width - one.width == 52 + PageHeaderMetrics.trailingSpacing)
        #expect(one.width - none.width == 52 + PageHeaderMetrics.itemSpacing)
    }
}
#endif
