// ─────────────────────────────────────────────────────────────────────────────
// SeeAllCard_LogicTests.swift — the See all card at the end of an Apple TV
// rail (PlinxSeeAllCard, docs/product/branding.md): as large as the rail's own
// card artwork, so it stands exactly where the next card would.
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

struct SeeAllCardTests {
    @Test func `the artwork size follows the rail's card shape`() {
        #expect(PlinxSeeAllCard.artworkSize(shape: .poster, width: 200) == CGSize(width: 200, height: 300))
        #expect(PlinxSeeAllCard.artworkSize(shape: .landscape, width: 320) == CGSize(width: 320, height: 180))
        // A height override, as Youtarr's square channel tiles pass to the card.
        #expect(
            PlinxSeeAllCard.artworkSize(shape: .poster, width: 220, artworkHeight: 220)
                == CGSize(width: 220, height: 220)
        )
    }

    @Test func `the artwork size matches the card's own artwork height`() {
        for (shape, width) in [(PlinxCardShape.poster, CGFloat(640) / 3), (.landscape, 420), (.landscape, 360)] {
            #expect(PlinxSeeAllCard.artworkSize(shape: shape, width: width).height == shape.artworkHeight(forWidth: width))
        }
    }

    @MainActor
    @Test(arguments: [CGSize(width: 200, height: 300), CGSize(width: 320, height: 180), CGSize(width: 220, height: 220)])
    func `the face is exactly as large as the artwork it stands beside`(size: CGSize) {
        let face = PlinxSeeAllCardFace(artworkSize: size, title: Text(verbatim: "See all"))
        #expect(renderedSize(face) == size)
    }
}
#endif
