// ─────────────────────────────────────────────────────────────────────────────
// CardPlaceholder_LogicTests.swift — the card's loading footprint
// (PlinxMediaCardPlaceholder, docs/product/branding.md): a bar for each label
// line the loaded card draws, in the card's order, so a rail or grid keeps its
// height when its cards arrive. The defaults draw a title bar and one metadata
// bar, as the placeholder always has.
// ─────────────────────────────────────────────────────────────────────────────

#if canImport(Testing)
import Testing
import SwiftUI
@testable import PlinxUI

@MainActor
private func renderedSize(_ view: some View) -> CGSize {
    let renderer = ImageRenderer(content: view)
    renderer.scale = 1
    return renderer.cgImage.map { CGSize(width: $0.width, height: $0.height) } ?? .zero
}

struct CardPlaceholderTests {
    @Test func `the defaults draw a title bar and one metadata bar`() {
        #expect(PlinxMediaCard.placeholder(shape: .poster, width: 120).labelLines == [.title, .metadata])
        #expect(PlinxMediaCard.placeholder(shape: .landscape, width: 200).labelLines == [.title, .metadata])
        #expect(PlinxMediaCard.placeholder(shape: .poster, width: 120, showsLabels: false).labelLines.isEmpty)
    }

    @Test func `a Discover card's state line and metadata lines each get a bar`() {
        // A Seerr title: its state, its name and its year.
        #expect(
            PlinxMediaCard.placeholder(shape: .poster, width: 120, showsStatus: true).labelLines
                == [.status, .title, .metadata]
        )
        // A Youtarr video: its state, its title, its channel and its length.
        #expect(
            PlinxMediaCard.placeholder(shape: .landscape, width: 200, showsStatus: true, metadataLineCount: 2)
                .labelLines == [.status, .title, .metadata, .metadata]
        )
        // A Youtarr channel: its name and its video count, on a square tile.
        #expect(
            PlinxMediaCard.placeholder(shape: .poster, width: 120, artworkHeight: 120).labelLines
                == [.title, .metadata]
        )
        #expect(PlinxMediaCard.placeholder(shape: .poster, width: 120, metadataLineCount: 0).labelLines == [.title])
        #expect(PlinxMediaCard.placeholder(shape: .poster, width: 120, metadataLineCount: -1).labelLines == [.title])
    }

    @Test func `the state line shows without the labels, and a folder has none`() {
        // As on the card, which draws its state line even when its title and metadata are off.
        #expect(
            PlinxMediaCard.placeholder(shape: .poster, width: 120, showsLabels: false, showsStatus: true).labelLines
                == [.status]
        )
        #expect(PlinxMediaCard.placeholder(shape: .folder, width: 120, showsStatus: true).labelLines.isEmpty)
    }

    @MainActor
    @Test(arguments: [(false, 1), (false, 2), (true, 1), (true, 2)])
    func `the placeholder is as tall as the card it stands in for`(showsStatus: Bool, metadataLineCount: Int) {
        let placeholder = PlinxMediaCard.placeholder(
            shape: .poster,
            width: 120,
            showsStatus: showsStatus,
            metadataLineCount: metadataLineCount
        )
        let statuses: [PlinxCardStatus?] = showsStatus ? PlinxCardStatus.allCases : [nil]
        let cardHeights = statuses.map { status in
            renderedSize(card(status: status, metadataLineCount: metadataLineCount)).height
        }
        // As tall as the tallest card, whose state line's glyph may stand taller than its text, and never shorter
        // than any: a rail is as tall as its tallest card.
        #expect(renderedSize(placeholder).width == 120)
        #expect(renderedSize(placeholder).height == cardHeights.max())
    }

    private func card(status: PlinxCardStatus?, metadataLineCount: Int) -> some View {
        PlinxMediaCard(
            shape: .poster,
            width: 120,
            title: "Moana",
            metadata: Array(["2016", "1h 47m"].prefix(metadataLineCount)),
            status: status
        ) {
            Color.clear
        }
    }
}
#endif
