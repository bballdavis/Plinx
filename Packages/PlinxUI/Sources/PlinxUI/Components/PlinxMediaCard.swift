import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// PlinxMediaCard — the one media card of Plinx, as presentation only.
//
//   artwork   passed in as a view, clipped to `Radius.card` with a white
//             hairline; `PlinxCardArtworkPlaceholder` while it loads or when
//             there is none, `PlinxCardTitleTile` when only the title is known
//   badge     top trailing, 8 points in: watched, unwatched count, downloaded
//             or downloading
//   rating    the US rating chip, bottom leading on the artwork
//   progress  a capsule 10 points in from the artwork's bottom edge
//   status    one state line under the artwork (Watch, Ask, Asked, On its way,
//             Video), for the Seerr and Youtarr Discover cards
//   labels    the title and up to two metadata lines, one line each, never
//             dimmed on Apple TV
//   focus     `plinxCardFocus` on the artwork only; the label spacing reserves
//             the focus halo so labels never move
//
// The card renders only what it is given: it does no lookups, makes no network
// calls and has no link role. Content reaches it only after the app's safety
// boundary (SafeMediaServices) has filtered it. The app adapter is
// `MediaItemCard` (PlinxApp/Views/Common/MediaItemCard.swift).
// ─────────────────────────────────────────────────────────────────────────────

/// The artwork shape of a card.
public enum PlinxCardShape: Hashable, Sendable {
    /// Movies, shows, seasons and collections: 2:3.
    case poster
    /// Clips, other videos and Continue Watching: 16:9.
    case landscape
    /// A library folder: a 2:3 tile with a folder glyph and its title inside.
    case folder

    /// Width over height of the artwork.
    public var aspectRatio: CGFloat {
        switch self {
        case .poster, .folder: 2 / 3
        case .landscape: 16 / 9
        }
    }

    /// Artwork height for a card of `width`.
    public func artworkHeight(forWidth width: CGFloat) -> CGFloat {
        (width / aspectRatio).rounded()
    }
}

/// The one status mark at the artwork's top-trailing corner.
public enum PlinxCardBadge: Hashable, Sendable {
    /// Fully watched: a checkmark in a circle.
    case watched
    /// Episodes left to watch in a show or season.
    case unwatched(Int)
    /// Kept on this device (iPhone and iPad only).
    case downloaded
    /// Downloading to this device, from 0 to 1 (iPhone and iPad only).
    case downloading(Double)

    /// Identifier UI tests find the badge by.
    public var accessibilityIdentifier: String {
        switch self {
        case .watched: "card.badge.watched"
        case .unwatched: "card.badge.unwatched"
        case .downloaded: "card.badge.downloaded"
        case .downloading: "card.badge.downloading"
        }
    }
}

/// The state line under a Discover card's artwork. Only `.watch` is drawn in the accent.
public enum PlinxCardStatus: Hashable, Sendable, CaseIterable {
    /// In the library: opens its library page.
    case watch
    /// Can be asked for.
    case ask
    /// Asked, waiting for a grown-up.
    case asked
    /// Approved and downloading.
    case onItsWay
    /// A Youtarr video.
    case video

    public var systemImage: String {
        switch self {
        case .watch: "play.fill"
        case .ask: "hand.raised.fill"
        case .asked: "clock.fill"
        case .onItsWay: "arrow.down.circle.fill"
        case .video: "play.rectangle.fill"
        }
    }

    /// Whether the line uses the accent; every other status uses `textSecondary`.
    public var isProminent: Bool {
        self == .watch
    }

    var titleKey: String {
        switch self {
        case .watch: "plinx.card.status.watch"
        case .ask: "plinx.card.status.ask"
        case .asked: "plinx.card.status.asked"
        case .onItsWay: "plinx.card.status.onItsWay"
        case .video: "plinx.card.status.video"
        }
    }

    public var accessibilityIdentifier: String {
        "card.status.\(self)"
    }
}

/// Geometry shared by the card, its placeholder and the rails and grids that hold it.
public enum PlinxCardMetrics {
    /// Corner radius of the artwork.
    public static var cornerRadius: CGFloat { Radius.card }

    /// Opacity of the white hairline around the artwork.
    public static let hairlineOpacity: Double = 0.08

    /// Inset of the badge and the rating chip from the artwork's edges.
    public static let badgeInset: CGFloat = 8

    /// Inset of the progress capsule from the artwork's sides and bottom edge.
    public static let progressInset: CGFloat = 10

    /// Height of the progress capsule.
    public static var progressHeight: CGFloat {
        #if os(tvOS)
            6
        #else
            4
        #endif
    }

    /// Gap between the artwork and the labels. On Apple TV it reserves the focus halo (the 1.08 scale and the 4-point
    /// ring of `plinxCardFocus`), so a focused card never covers its labels and the labels never move.
    public static var labelSpacing: CGFloat {
        #if os(tvOS)
            tvLabelSpacing
        #else
            8
        #endif
    }

    public static let tvLabelSpacing: CGFloat = 20

    /// The tallest artwork `tvLabelSpacing` keeps clear of its labels when focused.
    public static let tvLargestClearedArtworkHeight: CGFloat = 390

    /// Room a focused card needs below its artwork: half the scale growth plus the ring.
    public static func focusClearance(forArtworkHeight height: CGFloat) -> CGFloat {
        PlinxCardFocus.labelOffset(cardHeight: height, isFocused: true, reduceMotion: false) + PlinxCardFocus.ringWidth
    }

    /// Room a rail or grid leaves around its cards for the focus ring, glow and scale: 14 points on Apple TV, none
    /// elsewhere. Containers add it to their own padding and spacing; the card itself does not.
    public static var focusHalo: CGFloat {
        #if os(tvOS)
            14
        #else
            0
        #endif
    }

    /// Gap between the title and each metadata line.
    public static let lineSpacing: CGFloat = 4

    /// Clamps a watch progress to 0...1, and drops a missing, non-finite or zero one so no empty bar draws.
    public static func clampedProgress(_ value: Double?) -> Double? {
        guard let value, value.isFinite, value > 0 else { return nil }
        return min(value, 1)
    }

    /// Up to two metadata lines, without empty ones.
    public static func metadataLines(_ lines: [String?]) -> [String] {
        Array(lines.compactMap { line in
            guard let line, !line.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
            return line
        }.prefix(2))
    }
}

/// The shared media card. See the file header for its parts; `MediaItemCard` builds it from an app item.
public struct PlinxMediaCard<Artwork: View>: View {
    public let shape: PlinxCardShape
    public let width: CGFloat
    /// Overrides the shape's height, for a folder in a grid of landscape cards.
    public let artworkHeight: CGFloat?
    public let title: String
    public let metadata: [String]
    public let showsLabels: Bool
    public let badge: PlinxCardBadge?
    /// Watch progress from 0 to 1. Clamped when drawn; `nil` or 0 draws no bar.
    public let progress: Double?
    /// The US rating chip, such as "PG" or "TV-Y7".
    public let rating: String?
    public let status: PlinxCardStatus?
    public let isFocused: Bool
    /// On Apple TV, fades the labels with the artwork's position in the vertical scroll view, so they never float
    /// behind a scrolled-away card (Home's shelf).
    public let fadesLabelsWithScroll: Bool
    public let thumbnailIdentifier: String?
    private let artwork: Artwork

    public init(
        shape: PlinxCardShape,
        width: CGFloat,
        artworkHeight: CGFloat? = nil,
        title: String,
        metadata: [String] = [],
        showsLabels: Bool = true,
        badge: PlinxCardBadge? = nil,
        progress: Double? = nil,
        rating: String? = nil,
        status: PlinxCardStatus? = nil,
        isFocused: Bool = false,
        fadesLabelsWithScroll: Bool = false,
        thumbnailIdentifier: String? = nil,
        @ViewBuilder artwork: () -> Artwork
    ) {
        self.shape = shape
        self.width = width
        self.artworkHeight = artworkHeight
        self.title = title
        self.metadata = PlinxCardMetrics.metadataLines(metadata)
        self.showsLabels = showsLabels
        self.badge = badge
        self.progress = progress
        self.rating = rating
        self.status = status
        self.isFocused = isFocused
        self.fadesLabelsWithScroll = fadesLabelsWithScroll
        self.thumbnailIdentifier = thumbnailIdentifier
        self.artwork = artwork()
    }

    /// Height the artwork draws at.
    public var resolvedArtworkHeight: CGFloat {
        artworkHeight ?? shape.artworkHeight(forWidth: width)
    }

    /// The drawn progress, clamped.
    public var resolvedProgress: Double? {
        PlinxCardMetrics.clampedProgress(progress)
    }

    public var body: some View {
        let height = resolvedArtworkHeight

        VStack(alignment: .leading, spacing: PlinxCardMetrics.labelSpacing) {
            artworkLayer(height: height)
                .frame(width: width, height: height)
                .plinxCardFocus(isFocused: isFocused, cornerRadius: PlinxCardMetrics.cornerRadius)

            if shape != .folder, showsLabels || status != nil {
                labels
                    .frame(width: width, alignment: .leading)
                    .modifier(PlinxCardLabelScrollFade(
                        isEnabled: fadesLabelsWithScroll,
                        artworkToLabels: PlinxCardMetrics.labelSpacing
                    ))
            }
        }
        .frame(width: width, alignment: .leading)
    }

    @ViewBuilder
    private func artworkLayer(height: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: PlinxCardMetrics.cornerRadius, style: .continuous)

        Group {
            if self.shape == .folder {
                PlinxCardFolderTile(title: title)
            } else {
                artwork
            }
        }
        .frame(width: width, height: height)
        .clipped()
        .clipShape(shape)
        // Clipping does not limit hit testing: a scaled-to-fill image would take taps meant for its neighbors.
        .contentShape(shape)
        .modifier(PlinxOptionalAccessibilityIdentifier(identifier: thumbnailIdentifier))
        .overlay {
            shape.strokeBorder(Color.strokeHairline, lineWidth: 1)
        }
        .overlay(alignment: .topTrailing) {
            if let badge {
                PlinxCardBadgeView(badge: badge)
                    .padding(PlinxCardMetrics.badgeInset)
            }
        }
        .overlay(alignment: .bottom) {
            if let progress = resolvedProgress {
                PlinxCardProgress(value: progress)
                    .padding(.horizontal, PlinxCardMetrics.progressInset)
                    .padding(.bottom, PlinxCardMetrics.progressInset)
            }
        }
        .overlay(alignment: .bottomLeading) {
            if let rating, !rating.isEmpty {
                PlinxRatingChip(rating: rating)
                    .padding(PlinxCardMetrics.badgeInset)
                    // Sits above the progress capsule when both show.
                    .padding(.bottom, resolvedProgress == nil ? 0 : PlinxCardMetrics.progressHeight + 6)
            }
        }
    }

    private var labels: some View {
        VStack(alignment: .leading, spacing: PlinxCardMetrics.lineSpacing) {
            if let status {
                PlinxCardStatusLine(status: status)
            }
            if showsLabels {
                Text(verbatim: title)
                    .font(.cardTitle)
                    .foregroundStyle(.textPrimary)
                    .lineLimit(1)
                ForEach(Array(metadata.enumerated()), id: \.offset) { _, line in
                    Text(verbatim: line)
                        .font(.cardMetadata)
                        .foregroundStyle(.textSecondary)
                        .lineLimit(1)
                }
            }
        }
    }
}

public extension PlinxMediaCard where Artwork == EmptyView {
    /// A library folder tile: the folder glyph and the title inside the artwork, no labels below.
    static func folder(
        title: String,
        width: CGFloat,
        height: CGFloat? = nil,
        isFocused: Bool = false
    ) -> PlinxMediaCard<EmptyView> {
        PlinxMediaCard(
            shape: .folder,
            width: width,
            artworkHeight: height,
            title: title,
            showsLabels: false,
            isFocused: isFocused
        ) {
            EmptyView()
        }
    }

    /// The card's footprint while its page loads: the artwork block and label bars in `surfaceSubtle`.
    /// `artworkHeight` overrides the shape's height, as it does on the card (a square channel tile, say).
    /// `showsStatus` and `metadataLineCount` match the label lines the loaded card draws (a Discover card's state
    /// line, a second metadata line), so the placeholder is as tall as the card; the defaults draw a title bar and one
    /// metadata bar.
    static func placeholder(
        shape: PlinxCardShape,
        width: CGFloat,
        artworkHeight: CGFloat? = nil,
        showsLabels: Bool = true,
        showsStatus: Bool = false,
        metadataLineCount: Int = 1
    ) -> PlinxMediaCardPlaceholder {
        PlinxMediaCardPlaceholder(
            shape: shape,
            width: width,
            artworkHeight: artworkHeight,
            showsLabels: showsLabels,
            showsStatus: showsStatus,
            metadataLineCount: metadataLineCount
        )
    }
}

/// The card's footprint while its page loads: its artwork block, then a bar for each label line the card draws, in
/// that line's type role and in the card's order, so it is as tall as the card. Replaces the upstream skeleton cards.
public struct PlinxMediaCardPlaceholder: View {
    public let shape: PlinxCardShape
    public let width: CGFloat
    /// Overrides the shape's height, as `PlinxMediaCard.artworkHeight` does.
    public let artworkHeight: CGFloat?
    /// Draws the title and metadata bars, as `PlinxMediaCard.showsLabels` draws the title and metadata.
    public let showsLabels: Bool
    /// Draws the state line's bar above the title, as a card with a `status` does (the Discover cards).
    public let showsStatus: Bool
    /// Metadata bars under the title bar, one for each metadata line the card draws.
    public let metadataLineCount: Int

    public init(
        shape: PlinxCardShape,
        width: CGFloat,
        artworkHeight: CGFloat? = nil,
        showsLabels: Bool = true,
        showsStatus: Bool = false,
        metadataLineCount: Int = 1
    ) {
        self.shape = shape
        self.width = width
        self.artworkHeight = artworkHeight
        self.showsLabels = showsLabels
        self.showsStatus = showsStatus
        self.metadataLineCount = max(0, metadataLineCount)
    }

    /// A label line of the card, drawn as a bar.
    enum LabelLine: Hashable {
        /// The state line (`PlinxCardStatusLine`).
        case status
        case title
        case metadata
    }

    /// The bars under the artwork, top to bottom. A folder draws its title inside its tile, so it has none; as on the
    /// card, the state line shows even without the title and metadata.
    var labelLines: [LabelLine] {
        guard shape != .folder else { return [] }
        var lines: [LabelLine] = showsStatus ? [.status] : []
        if showsLabels {
            lines.append(.title)
            lines += Array(repeating: .metadata, count: metadataLineCount)
        }
        return lines
    }

    public var body: some View {
        let lines = labelLines

        VStack(alignment: .leading, spacing: PlinxCardMetrics.labelSpacing) {
            RoundedRectangle(cornerRadius: PlinxCardMetrics.cornerRadius, style: .continuous)
                .fill(.surfaceSubtle)
                .frame(width: width, height: artworkHeight ?? shape.artworkHeight(forWidth: width))

            if !lines.isEmpty {
                VStack(alignment: .leading, spacing: PlinxCardMetrics.lineSpacing) {
                    ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                        bar(line)
                    }
                }
            }
        }
        .frame(width: width, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("plinx.loading.default", bundle: .module))
    }

    private func bar(_ line: LabelLine) -> PlinxSkeletonLine {
        switch line {
        // `PlinxCardStatusLine`'s role and glyphs, so the bar is as tall as the tallest state line.
        case .status:
            PlinxSkeletonLine(
                font: .cardMetadata.weight(.semibold),
                fraction: 0.35,
                leadingSymbols: PlinxCardStatus.allCases.map(\.systemImage)
            )
        case .title: PlinxSkeletonLine(font: .cardTitle, fraction: 0.8)
        case .metadata: PlinxSkeletonLine(font: .cardMetadata, fraction: 0.5)
        }
    }
}

/// A bar as tall as one line of `font`, so a placeholder matches the height of the text it stands in for.
public struct PlinxSkeletonLine: View {
    public let font: Font
    public let fraction: CGFloat
    /// SF Symbols that lead the line it stands in for (the state line's glyphs), measured with it: a glyph can stand
    /// taller than the line's text.
    let leadingSymbols: [String]

    public init(font: Font, fraction: CGFloat) {
        self.init(font: font, fraction: fraction, leadingSymbols: [])
    }

    init(font: Font, fraction: CGFloat, leadingSymbols: [String]) {
        self.font = font
        self.fraction = fraction
        self.leadingSymbols = leadingSymbols
    }

    public var body: some View {
        measuredLine
            .font(font)
            .frame(maxWidth: .infinity, alignment: .leading)
            .hidden()
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(.surfaceSubtle)
                        .frame(width: proxy.size.width * fraction, height: proxy.size.height * 0.7)
                        .frame(maxHeight: .infinity)
                }
            }
            .accessibilityHidden(true)
    }

    /// The line the bar measures, laid out but not drawn: a space, after the leading glyphs as a `Label` sets them.
    @ViewBuilder
    private var measuredLine: some View {
        if leadingSymbols.isEmpty {
            Text(verbatim: " ")
        } else {
            Label {
                Text(verbatim: " ")
            } icon: {
                ZStack {
                    ForEach(leadingSymbols, id: \.self) { symbol in
                        Image(systemName: symbol)
                    }
                }
            }
        }
    }
}

// MARK: - Parts

/// Artwork while it loads or when there is none: a `surfaceSubtle` block with a 20% white glyph for the item's type.
public struct PlinxCardArtworkPlaceholder: View {
    public let systemImage: String

    public init(systemImage: String = "film.fill") {
        self.systemImage = systemImage
    }

    public var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let glyphSize = min(max(side * 0.28, 16), 56)
            ZStack {
                Rectangle()
                    .fill(.surfaceSubtle)
                Image(systemName: systemImage)
                    .font(.system(size: glyphSize, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.2))
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .accessibilityHidden(true)
    }
}

/// Artwork when only the title is known, such as a Seerr title while Seerr's image proxy is off.
public struct PlinxCardTitleTile: View {
    public let title: String

    public init(title: String) {
        self.title = title
    }

    public var body: some View {
        ZStack {
            Rectangle()
                .fill(.surfaceRaised)
            Text(verbatim: title)
                .font(.cardTitle)
                .foregroundStyle(.textPrimary)
                .multilineTextAlignment(.center)
                .lineLimit(4)
                .minimumScaleFactor(0.75)
                .padding(12)
        }
        .accessibilityHidden(true)
    }
}

/// A folder tile: glyph top leading, title and chevron at the bottom, on `surfaceRaised`.
struct PlinxCardFolderTile: View {
    let title: String

    var body: some View {
        ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(.surfaceRaised)
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: "folder.fill")
                    .font(.system(size: IconSize.tile, weight: .semibold))
                    .foregroundStyle(.textSecondary)
                Spacer(minLength: 0)
                HStack(alignment: .lastTextBaseline, spacing: 6) {
                    Text(verbatim: title)
                        .font(.rowTitle)
                        .foregroundStyle(.textPrimary)
                        .lineLimit(3)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right")
                        .font(.cardMetadata.weight(.bold))
                        .foregroundStyle(.textSecondary)
                }
            }
            .padding(padding)
        }
    }

    private var padding: CGFloat {
        #if os(tvOS)
            18
        #else
            12
        #endif
    }
}

/// The badge drawn at a card's top-trailing corner.
public struct PlinxCardBadgeView: View {
    public let badge: PlinxCardBadge

    public init(badge: PlinxCardBadge) {
        self.badge = badge
    }

    public var body: some View {
        content
            .font(.badge)
            .foregroundStyle(.textPrimary)
            .shadow(color: .black.opacity(0.25), radius: 8, y: 3)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityLabel)
            .accessibilityIdentifier(badge.accessibilityIdentifier)
    }

    @ViewBuilder
    private var content: some View {
        switch badge {
        case .watched:
            Image(systemName: "checkmark")
                .padding(6)
                .background(.badgeBackground, in: Circle())
        case let .unwatched(count):
            Text(verbatim: "\(count)")
                .monospacedDigit()
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(.badgeBackground, in: Capsule(style: .continuous))
        case .downloaded:
            Image(systemName: "arrow.down.circle.fill")
                .padding(6)
                .background(.badgeBackground, in: Circle())
        case let .downloading(progress):
            ProgressView(value: min(max(progress, 0), 1))
                .progressViewStyle(.circular)
                .controlSize(.mini)
                .tint(.white)
                .padding(5)
                .background(.badgeBackground, in: Circle())
        }
    }

    private var accessibilityLabel: Text {
        switch badge {
        case .watched:
            Text("plinx.card.badge.watched", bundle: .module)
        case let .unwatched(count):
            Text("plinx.card.badge.unwatched \(count)", bundle: .module)
        case .downloaded:
            Text("plinx.card.badge.downloaded", bundle: .module)
        case .downloading:
            Text("plinx.card.badge.downloading", bundle: .module)
        }
    }
}

/// Progress on a card: a capsule, `progressFill` on `progressTrack`. It measures watch progress unless told
/// otherwise; VoiceOver says which, then a percentage.
public struct PlinxCardProgress: View {
    /// What the capsule measures, which is what VoiceOver calls it.
    public enum Measure: Sendable, Equatable {
        /// How much of the title has been watched: "Watched so far".
        case watched
        /// How much of a download has reached this device: "Downloading".
        case downloading

        /// The key of the spoken label, in PlinxUI's strings.
        public var labelKey: String {
            switch self {
            case .watched: "plinx.card.progress"
            case .downloading: "plinx.card.badge.downloading"
            }
        }
    }

    public let value: Double
    public let measure: Measure

    public init(value: Double, measure: Measure = .watched) {
        self.value = value
        self.measure = measure
    }

    /// The fraction drawn: `value` clamped to 0...1.
    public var clampedValue: Double {
        guard value.isFinite else { return 0 }
        return min(max(value, 0), 1)
    }

    public var body: some View {
        Capsule(style: .continuous)
            .fill(.progressTrack)
            .frame(height: PlinxCardMetrics.progressHeight)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule(style: .continuous)
                        .fill(.progressFill)
                        .frame(width: proxy.size.width * clampedValue)
                }
            }
            .accessibilityElement()
            .accessibilityLabel(Text(LocalizedStringKey(measure.labelKey), bundle: .module))
            .accessibilityValue(Text(clampedValue, format: .percent.precision(.fractionLength(0))))
            .accessibilityIdentifier("card.progress")
    }
}

/// The US rating chip on a card's artwork, so a kid can always see the rating that let a title through.
public struct PlinxRatingChip: View {
    public let rating: String

    public init(rating: String) {
        self.rating = rating
    }

    public var body: some View {
        Text(verbatim: rating)
            .font(.badge)
            .foregroundStyle(.textPrimary)
            .lineLimit(1)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(.badgeBackground, in: Capsule(style: .continuous))
            .accessibilityLabel(Text("plinx.card.rating \(rating)", bundle: .module))
            .accessibilityIdentifier("card.rating")
    }
}

/// The state line under a Discover card's artwork.
public struct PlinxCardStatusLine: View {
    public let status: PlinxCardStatus

    public init(status: PlinxCardStatus) {
        self.status = status
    }

    public var body: some View {
        Label {
            Text(LocalizedStringKey(status.titleKey), bundle: .module)
        } icon: {
            Image(systemName: status.systemImage)
        }
        .font(.cardMetadata.weight(.semibold))
        .foregroundStyle(status.isProminent ? Color.accentColor : Color.textSecondary)
        .lineLimit(1)
        .accessibilityIdentifier(status.accessibilityIdentifier)
    }
}

/// Sets an accessibility identifier only when there is one, so an empty one never hides an outer identifier.
struct PlinxOptionalAccessibilityIdentifier: ViewModifier {
    let identifier: String?

    func body(content: Content) -> some View {
        if let identifier {
            content.accessibilityIdentifier(identifier)
        } else {
            content
        }
    }
}

/// Fades a card's labels on Apple TV as the artwork above them leaves the vertical scroll view.
private struct PlinxCardLabelScrollFade: ViewModifier {
    let isEnabled: Bool
    let artworkToLabels: CGFloat

    func body(content: Content) -> some View {
        #if os(tvOS)
            if isEnabled {
                content.visualEffect { content, geometry in
                    // The labels start `artworkToLabels` below the artwork, so this is the artwork's bottom edge in
                    // the outer vertical scroll viewport.
                    let artworkBottom = geometry.frame(in: .scrollView(axis: .vertical)).minY - artworkToLabels
                    let fadeDistance: CGFloat = 18
                    return content.opacity(Double(min(max(artworkBottom / fadeDistance, 0), 1)))
                }
            } else {
                content
            }
        #else
            content
        #endif
    }
}
