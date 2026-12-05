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

/// The cards a placeholder rail stands in for: the loaded rail's card size and spacing, and the label lines its cards
/// draw, so nothing moves when the rail takes the placeholder's place.
struct DiscoverRailPlaceholder {
    let titleKey: String
    let shape: PlinxCardShape
    let cardWidth: CGFloat
    /// Overrides the shape's height, as the card does (Youtarr's square channel tiles).
    var artworkHeight: CGFloat?
    let spacing: CGFloat
    /// The label lines under each loaded card (drawn as bars on Apple TV).
    let labels: CardLabels
    /// Enough to run past the widest screen's edge, as a loaded rail does.
    var count = 8

    /// The label lines a rail's cards draw under their artwork (`PlinxMediaCard`).
    struct CardLabels: Equatable {
        /// The state line above the title (Watch, Ask, Asked, On its way, Video).
        let showsStatus: Bool
        /// The metadata lines under the title.
        let metadataLineCount: Int

        /// A Seerr title: its state, its name and its year.
        static let seerrTitle = CardLabels(showsStatus: true, metadataLineCount: 1)
        /// A Youtarr video: its state, its title, its channel and its length.
        static let youtarrVideo = CardLabels(showsStatus: true, metadataLineCount: 2)
        /// A Youtarr channel: its name and its video count.
        static let youtarrChannel = CardLabels(showsStatus: false, metadataLineCount: 1)

        /// The placeholder of a card with these label lines (`PlinxMediaCard.placeholder`). On Apple TV it draws a bar
        /// for each line, so a rail or grid is as tall while its cards load as after; iPhone and iPad keep the
        /// placeholder's own title and metadata bars.
        func cardPlaceholder(
            shape: PlinxCardShape,
            width: CGFloat,
            artworkHeight: CGFloat? = nil
        ) -> PlinxMediaCardPlaceholder {
            #if os(tvOS)
                PlinxMediaCard.placeholder(
                    shape: shape,
                    width: width,
                    artworkHeight: artworkHeight,
                    showsStatus: showsStatus,
                    metadataLineCount: metadataLineCount
                )
            #else
                PlinxMediaCard.placeholder(shape: shape, width: width, artworkHeight: artworkHeight)
            #endif
        }
    }
}

/// A section's place while its source reads: its title, then a rail of card placeholders that does not scroll, laid out
/// as the loaded rail is (the same title, card size, spacing and content edge), so the rail takes its place without
/// moving the page.
struct DiscoverRailSkeleton: View {
    let placeholder: DiscoverRailPlaceholder
    let accessibilityIdentifier: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            DiscoverSectionHeader(titleKey: placeholder.titleKey)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: placeholder.spacing) {
                    ForEach(0 ..< placeholder.count, id: \.self) { _ in
                        placeholder.labels.cardPlaceholder(
                            shape: placeholder.shape,
                            width: placeholder.cardWidth,
                            artworkHeight: placeholder.artworkHeight
                        )
                    }
                }
                .discoverContentInsets()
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
