import PlinxUI
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// Expected sections of the Discover page
// ─────────────────────────────────────────────────────────────────────────────
//
// A section Discover expects to fill (a Seerr row, or Youtarr's New Videos,
// Browse Channels and All Videos under All) holds its place while its source
// still reads: the section's title over card placeholders the size of the
// cards it will show (`DiscoverRailSkeleton`). When the source answers, the
// rail takes the placeholder's place; when it finishes with too little to
// show (a Seerr row with fewer than four titles, an empty or failed read), the
// section is dropped. Each section settles on its own, and the page scrolls
// the whole time.
//
// ─────────────────────────────────────────────────────────────────────────────

/// Whether an expected Discover section shows its placeholder, its content, or nothing.
enum DiscoverSectionPresence: Equatable {
    /// Its source still reads: the placeholder holds the section's place.
    case loading
    /// It has enough to show.
    case shown
    /// Its source finished with too little to show: the section is dropped.
    case hidden

    init(hasContent: Bool, isLoading: Bool) {
        if hasContent {
            self = .shown
        } else {
            self = isLoading ? .loading : .hidden
        }
    }
}

/// The cards a placeholder rail stands in for.
struct DiscoverRailPlaceholder {
    let titleKey: String
    let shape: PlinxCardShape
    let cardWidth: CGFloat
    /// Overrides the shape's height, as the card does (Youtarr's square channel tiles).
    var artworkHeight: CGFloat?
    let spacing: CGFloat
    /// Enough to run past the widest screen's edge, as a loaded rail does.
    var count = 8
}

/// A section's place while its source reads: its title, then a rail of card placeholders that does not scroll, laid out
/// as the loaded rail is, so the rail takes its place without moving the page.
struct DiscoverRailSkeleton: View {
    let placeholder: DiscoverRailPlaceholder
    let accessibilityIdentifier: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            DiscoverSectionHeader(titleKey: placeholder.titleKey)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: placeholder.spacing) {
                    ForEach(0 ..< placeholder.count, id: \.self) { _ in
                        PlinxMediaCard.placeholder(
                            shape: placeholder.shape,
                            width: placeholder.cardWidth,
                            artworkHeight: placeholder.artworkHeight
                        )
                    }
                }
                .padding(.horizontal, LayoutMetrics.pageMargin)
                .padding(.vertical, PlinxCardMetrics.focusHalo)
            }
            .scrollDisabled(true)
            .scrollClipDisabled()
            // One element that says the section is loading; the title above stays its own heading.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("common.status.loading", tableName: "Plinx"))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(accessibilityIdentifier)
    }
}

/// An expected section: `DiscoverRailSkeleton` while it loads, then its content, or nothing once it is dropped.
struct DiscoverExpectedSection<Content: View>: View {
    let presence: DiscoverSectionPresence
    let placeholder: DiscoverRailPlaceholder
    let placeholderIdentifier: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        switch presence {
        case .loading:
            DiscoverRailSkeleton(placeholder: placeholder, accessibilityIdentifier: placeholderIdentifier)
        case .shown:
            content()
        case .hidden:
            EmptyView()
        }
    }
}

extension View {
    /// Fades sections in and out as they settle (`Motion.crossfade`, which Reduce Motion keeps).
    func discoverSectionsSettle(_ value: some Equatable) -> some View {
        modifier(DiscoverSectionsSettle(value: value))
    }
}

private struct DiscoverSectionsSettle<Value: Equatable>: ViewModifier {
    let value: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(Motion.animation(Motion.crossfade, reduceMotion: reduceMotion), value: value)
    }
}
