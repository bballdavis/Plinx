import PlinxCore
import PlinxUI
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// MediaItemCard — the app adapter over PlinxUI's `PlinxMediaCard`
// (docs/product/design-system-consolidation.md, step 6). Every kid-facing media
// card goes through it: Home, Library, collections, playlists, the "see all"
// pages, detail Extras and Related rails, and hub and person pages.
//
// It turns a `MediaDisplayItem` into the card's title, metadata, badge and
// progress, loads the artwork through the item's server, and owns the touch
// contract: a tap opens, a completed long press opens quick actions and never
// also opens the item. On Apple TV the card is a button with the Plinx card
// focus and no native focus plate, and reports focus to `MediaFocusModel`.
//
// It ignores the stored upstream interface settings (poster size, watch
// badges, card labels, spoiler protection), which no Plinx screen exposes.
// ─────────────────────────────────────────────────────────────────────────────

extension EnvironmentValues {
    /// Artwork a library's landscape cards prefer; Other Videos libraries ask
    /// for each item's own thumbnail instead of its backdrop art.
    @Entry var preferredLandscapeArtworkKind: MediaImageViewModel.ArtworkKind?
}

/// What a card shows for an item: labels, badge, progress and rating. Pure, so the rules are unit-tested.
struct MediaItemCardModel: Equatable {
    enum Context: Equatable {
        case standard
        /// Home's Continue Watching row: the progress says it all, so no watch-state badge.
        case continueWatching
    }

    let title: String
    let metadata: [String]
    let badge: PlinxCardBadge?
    let progress: Double?
    let rating: String?

    init(
        media: MediaDisplayItem,
        context: Context = .standard,
        isWatched: Bool? = nil,
        download: PlinxCardBadge? = nil,
        showsRating: Bool = false
    ) {
        title = media.primaryLabel
        metadata = PlinxCardMetrics.metadataLines([media.secondaryLabel, media.tertiaryLabel])
        badge = Self.badge(
            context: context,
            isWatched: isWatched ?? media.isFullyWatched,
            remainingUnwatched: media.remainingUnwatchedLeaves,
            download: download
        )
        progress = Self.progress(percentage: media.viewProgressPercentage)
        rating = showsRating ? Self.rating(media.playableItem?.contentRating) : nil
    }

    /// One badge per card. Watch state comes first; the download badge shows only when there is none, and
    /// Continue Watching shows no watch state.
    static func badge(
        context: Context,
        isWatched: Bool,
        remainingUnwatched: Int?,
        download: PlinxCardBadge?
    ) -> PlinxCardBadge? {
        if context == .standard {
            if isWatched {
                return .watched
            }
            if let remainingUnwatched, remainingUnwatched > 0 {
                return .unwatched(remainingUnwatched)
            }
        }
        return download
    }

    #if !os(tvOS)
        /// The card badge for a download: kept, or downloading (queued counts as just started). Failed and partial
        /// downloads show no card badge; Downloads shows them.
        static func downloadBadge(_ state: DownloadBadgeState?) -> PlinxCardBadge? {
            switch state {
            case .downloaded:
                .downloaded
            case let .downloading(progress):
                .downloading(progress)
            case .queued:
                .downloading(0)
            case .failed, .partial, nil:
                nil
            }
        }
    #endif

    /// The server's 0...100 watch percentage as the card's 0...1 progress, clamped; none at zero.
    static func progress(percentage: Double?) -> Double? {
        PlinxCardMetrics.clampedProgress(percentage.map { $0 / 100 })
    }

    static func rating(_ contentRating: String?) -> String? {
        guard let rating = contentRating?.trimmingCharacters(in: .whitespacesAndNewlines), !rating.isEmpty else {
            return nil
        }
        return rating
    }
}

/// The shared media card for an app item.
struct MediaItemCard: View {
    let media: MediaDisplayItem
    let shape: PlinxCardShape
    let width: CGFloat
    var artworkKind: MediaImageViewModel.ArtworkKind?
    var context: MediaItemCardModel.Context = .standard
    var showsLabels = true
    var showsRating = false
    /// Overrides the item's own watched state, for rows that know it better (Home's watch status store).
    var isWatched: Bool?
    var cardIdentifier: String?
    var thumbnailIdentifier: String?
    /// On Apple TV, fades the labels as the artwork scrolls out of the page (Home's shelf).
    var fadesLabelsWithScroll = false
    /// On Apple TV, points the library hero at the focused card. Home drives its own hero.
    var reportsFocus = true
    let onTap: () -> Void
    /// Quick actions on a long press; `nil` where the screen offers none.
    var onLongPress: (() -> Void)?

    var body: some View {
        #if os(tvOS)
            Button(action: onTap) {
                MediaItemCardBody(card: self)
            }
            .buttonStyle(PlinkButtonStyle())
            .focusEffectDisabled()
            .onPlayPauseCommand(perform: onTap)
            .modifier(OptionalQuickActionLongPress(action: onLongPress))
            .modifier(OptionalCardIdentifier(identifier: cardIdentifier))
        #else
            MediaItemCardBody(card: self)
                .offlineAvailability(of: media)
                .modifier(OptionalCardIdentifier(identifier: cardIdentifier))
                .plinxMediaCardInteraction(onTap: onTap, onLongPress: onLongPress)
        #endif
    }
}

/// The drawn card. On Apple TV it sits inside the card's button and reads that button's focus.
private struct MediaItemCardBody: View {
    @Environment(ServerRegistry.self) private var registry
    @Environment(MediaServices.self) private var scopedServices: MediaServices?
    @Environment(\.preferredLandscapeArtworkKind) private var preferredLandscapeArtworkKind
    #if os(tvOS)
        @Environment(\.isFocused) private var isFocused
        @Environment(MediaFocusModel.self) private var focusModel
    #else
        @Environment(DownloadManager.self) private var downloadManager
        private let isFocused = false
    #endif

    let card: MediaItemCard

    private var model: MediaItemCardModel {
        #if os(tvOS)
            let download: PlinxCardBadge? = nil
        #else
            let download = MediaItemCardModel.downloadBadge(downloadManager.badgeState(for: card.media))
        #endif
        return MediaItemCardModel(
            media: card.media,
            context: card.context,
            isWatched: card.isWatched,
            download: download,
            showsRating: card.showsRating
        )
    }

    private var artworkKind: MediaImageViewModel.ArtworkKind {
        if let kind = card.artworkKind {
            return kind
        }
        switch card.shape {
        case .landscape:
            return ArtworkSelectionPolicy.landscapeCardArtworkKind(preferredArtworkKind: preferredLandscapeArtworkKind)
        case .poster, .folder:
            return .thumb
        }
    }

    var body: some View {
        let model = model
        PlinxMediaCard(
            shape: card.shape,
            width: card.width,
            title: model.title,
            metadata: model.metadata,
            showsLabels: card.showsLabels,
            badge: model.badge,
            progress: model.progress,
            rating: model.rating,
            isFocused: isFocused,
            fadesLabelsWithScroll: card.fadesLabelsWithScroll,
            thumbnailIdentifier: card.thumbnailIdentifier
        ) {
            ItemArtworkView(
                services: registry.services(for: card.media, scoped: scopedServices),
                kind: artworkKind,
                media: card.media
            )
        }
        #if os(tvOS)
        .onChange(of: isFocused) { _, focused in
            if focused, card.reportsFocus, let playableItem = card.media.playableItem {
                focusModel.focus(playableItem)
            }
        }
        #endif
    }
}

/// A library folder: the card's folder tile, with the card's touch contract and focus.
struct MediaFolderCard: View {
    let title: String
    let width: CGFloat
    /// The grid's artwork height, so a folder lines up with landscape cards.
    var height: CGFloat?
    let onTap: () -> Void

    var body: some View {
        #if os(tvOS)
            Button(action: onTap) {
                FolderBody(title: title, width: width, height: height)
            }
            .buttonStyle(PlinkButtonStyle())
            .focusEffectDisabled()
            .onPlayPauseCommand(perform: onTap)
        #else
            FolderBody(title: title, width: width, height: height)
                .accessibilityElement(children: .combine)
                .plinxMediaCardInteraction(onTap: onTap, onLongPress: nil)
        #endif
    }

    private struct FolderBody: View {
        #if os(tvOS)
            @Environment(\.isFocused) private var isFocused
        #else
            private let isFocused = false
        #endif

        let title: String
        let width: CGFloat
        let height: CGFloat?

        var body: some View {
            PlinxMediaCard.folder(title: title, width: width, height: height, isFocused: isFocused)
        }
    }
}

private struct OptionalCardIdentifier: ViewModifier {
    let identifier: String?

    func body(content: Content) -> some View {
        if let identifier {
            content.accessibilityIdentifier(identifier)
        } else {
            content
        }
    }
}

private struct OptionalQuickActionLongPress: ViewModifier {
    let action: (() -> Void)?

    func body(content: Content) -> some View {
        if let action {
            content.plinxQuickActionLongPress(action)
        } else {
            content
        }
    }
}

// MARK: - Touch contract

/// Gives media cards one deterministic touch contract. A completed long press
/// wins over a tap, so opening quick actions never also starts playback or
/// navigation when the finger is released.
private struct PlinxMediaCardInteractionModifier: ViewModifier {
    let onTap: () -> Void
    let onLongPress: (() -> Void)?

    @ViewBuilder
    func body(content: Content) -> some View {
        #if os(tvOS)
            content
                .contentShape(Rectangle())
                .onTapGesture(perform: onTap)
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { onTap() }
        #else
            if let onLongPress {
                content
                    .contentShape(Rectangle())
                    .gesture(
                        LongPressGesture(minimumDuration: 0.5, maximumDistance: 24)
                            .exclusively(before: TapGesture())
                            .onEnded { value in
                                switch value {
                                case .first:
                                    onLongPress()
                                case .second:
                                    onTap()
                                }
                            },
                        including: .gesture
                    )
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { onTap() }
            } else {
                content
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onTap)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { onTap() }
            }
        #endif
    }
}

extension View {
    func plinxMediaCardInteraction(
        onTap: @escaping () -> Void,
        onLongPress: (() -> Void)?
    ) -> some View {
        modifier(PlinxMediaCardInteractionModifier(onTap: onTap, onLongPress: onLongPress))
    }

    /// Use when a control owns its normal Button action. The high-priority
    /// recognizer prevents that Button from winning a long press.
    @ViewBuilder
    func plinxQuickActionLongPress(_ action: @escaping () -> Void) -> some View {
        #if os(tvOS)
            highPriorityGesture(
                LongPressGesture(minimumDuration: 0.5)
                    .onEnded { _ in action() }
            )
        #else
            highPriorityGesture(
                LongPressGesture(minimumDuration: 0.5, maximumDistance: 24)
                    .onEnded { _ in action() }
            )
        #endif
    }
}

/// The card's watch-state badge, for artwork drawn outside a card (episode stills, playlist rows).
struct MediaWatchBadge: View {
    let media: MediaDisplayItem

    var body: some View {
        if let badge = MediaItemCardModel.badge(
            context: .standard,
            isWatched: media.isFullyWatched,
            remainingUnwatched: media.remainingUnwatchedLeaves,
            download: nil
        ) {
            PlinxCardBadgeView(badge: badge)
                .padding(PlinxCardMetrics.badgeInset)
        }
    }
}
