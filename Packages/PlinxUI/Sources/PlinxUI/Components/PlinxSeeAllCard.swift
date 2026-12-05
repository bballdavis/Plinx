import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// PlinxSeeAllCard — the last stop of a rail that opens the page of everything
// in it, where a section title takes no focus (Apple TV).
//
// It stands where the rail's next card would: a tile as large as the rail's
// artwork (poster, landscape or square, from the rail's own card metrics) on
// `surfaceSolid` with the card's hairline, a chevron (`IconSize.tile`) on a
// `surfaceRaised` circle centered over the label (`rowTitle`). It focuses and
// presses like the cards beside it: the card focus (`plinxCardFocus`) on the
// tile, read from the button's focus as `PlinxMediaCard` does, and the card
// press (`PlinkButtonStyle`). The tile has no labels under it; a card's labels
// hang below the artwork, so the rail keeps its height.
//
// `PlinxSeeAllCard` is the button. A caller that needs another control, such
// as a navigation link, puts `PlinxSeeAllCardFace` in it and styles it with
// `plinxSeeAllCardStyle()`.
// ─────────────────────────────────────────────────────────────────────────────

/// A See all card that runs an action.
public struct PlinxSeeAllCard: View {
    public let artworkSize: CGSize
    public let title: Text
    public let accessibilityIdentifier: String?
    private let action: () -> Void

    /// - Parameters:
    ///   - artworkSize: The size of the rail's card artwork (`PlinxSeeAllCard.artworkSize(shape:width:artworkHeight:)`).
    ///   - title: The label, such as "See all".
    ///   - accessibilityIdentifier: The button's identifier.
    ///   - action: Opens the page of everything in the rail.
    public init(
        artworkSize: CGSize,
        title: Text,
        accessibilityIdentifier: String? = nil,
        action: @escaping () -> Void
    ) {
        self.artworkSize = artworkSize
        self.title = title
        self.accessibilityIdentifier = accessibilityIdentifier
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            PlinxSeeAllCardFace(artworkSize: artworkSize, title: title)
        }
        .plinxSeeAllCardStyle()
        .modifier(PlinxOptionalAccessibilityIdentifier(identifier: accessibilityIdentifier))
    }

    /// The artwork size of a rail's cards: `width` wide and as tall as the card draws its artwork, the shape's height
    /// unless `artworkHeight` overrides it, as `PlinxMediaCard` does.
    public nonisolated static func artworkSize(
        shape: PlinxCardShape,
        width: CGFloat,
        artworkHeight: CGFloat? = nil
    ) -> CGSize {
        CGSize(width: width, height: artworkHeight ?? shape.artworkHeight(forWidth: width))
    }
}

/// The face of a See all card, for a control `PlinxSeeAllCard` does not cover (a navigation link). Style the control
/// with `plinxSeeAllCardStyle()`.
public struct PlinxSeeAllCardFace: View {
    public let artworkSize: CGSize
    public let title: Text

    #if os(tvOS)
        /// The focus of the button or link the face is the label of.
        @Environment(\.isFocused) private var isFocused
    #else
        private let isFocused = false
    #endif

    public init(artworkSize: CGSize, title: Text) {
        self.artworkSize = artworkSize
        self.title = title
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: PlinxCardMetrics.cornerRadius, style: .continuous)

        VStack(spacing: Metrics.spacing) {
            Image(systemName: "chevron.right")
                .font(.system(size: IconSize.tile, weight: .bold))
                .foregroundStyle(.textPrimary)
                .frame(width: glyphCircleSide, height: glyphCircleSide)
                .background(.surfaceRaised, in: Circle())
                .accessibilityHidden(true)

            title
                .font(.rowTitle)
                .foregroundStyle(.textPrimary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.75)
        }
        .padding(Metrics.padding)
        .frame(width: artworkSize.width, height: artworkSize.height)
        .background(.surfaceSolid, in: shape)
        .overlay {
            shape.strokeBorder(Color.strokeHairline, lineWidth: 1)
        }
        .contentShape(shape)
        // The tile is the card's artwork, so it takes the card focus as the artwork does.
        .plinxCardFocus(isFocused: isFocused, cornerRadius: PlinxCardMetrics.cornerRadius)
    }

    /// Twice the glyph, so the chevron reads as a control; smaller only on a tile too short to hold it with its label.
    private var glyphCircleSide: CGFloat {
        min(IconSize.tile * 2, max(IconSize.tile, artworkSize.height * 0.4))
    }

    enum Metrics {
        static var spacing: CGFloat {
            #if os(tvOS)
                16
            #else
                8
            #endif
        }

        /// The folder tile's inset, the other text tile in a rail.
        static var padding: CGFloat {
            #if os(tvOS)
                18
            #else
                12
            #endif
        }
    }
}

public extension View {
    /// Styles a button or navigation link whose label is a `PlinxSeeAllCardFace` as the media cards are: the card press
    /// (`PlinkButtonStyle`), and on Apple TV no system focus plate, so the face's card focus is the only one.
    func plinxSeeAllCardStyle() -> some View {
        buttonStyle(PlinkButtonStyle())
        #if os(tvOS)
            .focusEffectDisabled()
        #endif
    }
}
