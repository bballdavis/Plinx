import SwiftUI
import PlinxUI

// Loading placeholders for rails and grids, drawn with the shared card's placeholder
// (`PlinxMediaCard.placeholder`) so a loading page keeps the footprint of the cards it is waiting for.

struct CarouselSkeleton: View {
    let layout: MediaCarousel.Layout
    var count = 6
    var showsLabels = true

    @Environment(\.railPageMargin) private var pageMargin
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: LayoutMetrics.railSpacing(for: layout)) {
                ForEach(0 ..< count, id: \.self) { _ in
                    PlinxMediaCard.placeholder(
                        shape: layout == .landscape ? .landscape : .poster,
                        width: LayoutMetrics.cardSize(for: layout, sizeClass: sizeClass).width,
                        showsLabels: showsLabels
                    )
                }
            }
            #if os(tvOS)
            .padding(.vertical, LayoutMetrics.railVerticalInset)
            #endif
        }
        .scrollDisabled(true)
        .railBleed(pageMargin: pageMargin)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("common.loading"))
    }
}

struct SectionSkeleton: View {
    var layout: MediaCarousel.Layout = .portrait
    var count = 6
    var showsLabels = true

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PlinxSkeletonLine(font: .sectionTitle, fraction: 1)
                .frame(width: sectionTitleWidth)
            CarouselSkeleton(layout: layout, count: count, showsLabels: showsLabels)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("common.loading"))
    }

    private var sectionTitleWidth: CGFloat {
        #if os(tvOS)
            320
        #else
            160
        #endif
    }
}

/// Placeholder for a page of rails while its first rows load.
struct RailsSkeleton: View {
    var showsLabels = true

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            SectionSkeleton(layout: .landscape, count: 4, showsLabels: showsLabels)
            SectionSkeleton(layout: .portrait, showsLabels: showsLabels)
            SectionSkeleton(layout: .portrait, showsLabels: showsLabels)
        }
    }
}

/// Poster placeholders to drop into a `PosterGrid` while its first page loads.
struct PosterSkeletonCards: View {
    let width: CGFloat
    var count = 12
    var showsLabels = true

    var body: some View {
        ForEach(0 ..< count, id: \.self) { _ in
            PlinxMediaCard.placeholder(shape: .poster, width: width, showsLabels: showsLabels)
        }
    }
}
