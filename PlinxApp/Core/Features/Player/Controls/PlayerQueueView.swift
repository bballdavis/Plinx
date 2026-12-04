import SwiftUI
import PlinxUI

@MainActor
struct PlayerQueueView: View {
    let items: [PlaybackQueueItem]
    let currentIndex: Int
    let services: MediaServices
    let onSelect: (Int) -> Void
    var showsCarouselHeader = true
    var focusesCurrentItemOnAppear = true

    #if os(tvOS)
        @FocusState private var focusedItemID: UUID?
    #endif

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if showsCarouselHeader {
                HStack(spacing: 10) {
                    Label("player.queue.title", systemImage: "list.bullet.rectangle")
                        .font(.sectionTitle)
                        .foregroundStyle(.textPrimary)

                    Spacer()

                    Text(String(localized: "player.queue.count \(items.count)"))
                        .font(.cardMetadata)
                        .foregroundStyle(.textSecondary)
                }
            }

            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: carouselItemSpacing) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                            queueItemButton(item: item, index: index)
                        }
                    }
                    .padding(.horizontal, carouselContentHorizontalPadding)
                    .padding(.vertical, carouselContentVerticalPadding)
                }
                .onAppear {
                    scrollToCurrentItem(with: proxy, anchor: .leading)
                }
            }
            #if os(iOS) || os(tvOS)
            .scrollClipDisabled()
            #endif
            #if os(tvOS)
            .focusSection()
            .defaultFocus($focusedItemID, currentItem?.id)
            #endif
        }
        .padding(.horizontal, 28)
        .padding(.top, 22)
        .padding(.bottom, carouselBottomPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        #if os(tvOS)
            .onAppear {
                guard focusesCurrentItemOnAppear else { return }
                focusedItemID = currentItem?.id
            }
        #endif
    }

    @ViewBuilder
    private func queueItemButton(item: PlaybackQueueItem, index: Int) -> some View {
        #if os(tvOS)
            itemView(item: item, index: index, isFocused: focusedItemID == item.id)
                .focusable()
                .focused($focusedItemID, equals: item.id)
                .onTapGesture {
                    onSelect(index)
                }
                .accessibilityAddTraits(.isButton)
        #else
            Button {
                onSelect(index)
            } label: {
                itemView(item: item, index: index, isFocused: false)
            }
            .buttonStyle(.plinxCard(cornerRadius: Radius.card))
        #endif
    }

    private func itemView(item: PlaybackQueueItem, index: Int, isFocused: Bool) -> some View {
        PlayerQueueItemView(
            item: item,
            position: index + 1,
            totalCount: items.count,
            isCurrent: index == currentIndex,
            isPlayed: index < currentIndex,
            isFocused: isFocused,
            services: services,
        )
    }

    private func scrollToCurrentItem(with proxy: ScrollViewProxy, anchor: UnitPoint) {
        guard let currentItem else { return }
        proxy.scrollTo(currentItem.id, anchor: anchor)
    }

    private var currentItem: PlaybackQueueItem? {
        guard items.indices.contains(currentIndex) else { return nil }
        return items[currentIndex]
    }

    private var carouselItemSpacing: CGFloat {
        #if os(tvOS)
            40
        #else
            16
        #endif
    }

    private var carouselContentHorizontalPadding: CGFloat {
        #if os(tvOS)
            36
        #else
            2
        #endif
    }

    private var carouselContentVerticalPadding: CGFloat {
        #if os(tvOS)
            28
        #else
            4
        #endif
    }

    private var carouselBottomPadding: CGFloat {
        #if os(iOS)
            8
        #else
            26
        #endif
    }
}

@MainActor
struct PlayerQueueItemView: View {
    @Environment(SettingsManager.self) private var settingsManager
    let item: PlaybackQueueItem
    let position: Int
    let totalCount: Int
    let isCurrent: Bool
    let isPlayed: Bool
    let isFocused: Bool
    let services: MediaServices

    private var media: MediaItem {
        item.media
    }

    private var cardWidth: CGFloat {
        #if os(iOS)
            190
        #elseif os(tvOS)
            280
        #else
            220
        #endif
    }

    private var artworkWidth: CGFloat {
        cardWidth
    }

    private var artworkHeight: CGFloat {
        artworkWidth * 9 / 16
    }

    private var accessibilityTitle: String {
        if media.type == .episode {
            return "\(media.primaryLabel), \(episodeTitle)"
        }
        return media.primaryLabel
    }

    /// The playing episode keeps its title; the ones ahead may hide it against spoilers.
    private var episodeTitle: String {
        isCurrent ? media.title : media.spoilerSafeTitle(at: settingsManager.interface.spoilerProtection)
    }

    var body: some View {
        content
            .opacity(isPlayed && !isFocused ? 0.5 : 1)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(
                String(
                    localized: "player.queue.item.accessibility \(position) \(totalCount) \(accessibilityTitle)",
                ),
            )
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: LayoutMetrics.cardLabelSpacing) {
            artwork
                .plinxCardFocus(isFocused: isFocused, cornerRadius: Radius.card)
            details
        }
        .frame(width: cardWidth, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 3) {
            if media.type == .episode {
                Text(media.primaryLabel)
                    .font(.cardMetadata)
                    .foregroundStyle(.textSecondary)
                    .lineLimit(1)

                Text(episodeTitle)
                    .font(.cardTitle)
                    .lineLimit(2)

                if let episodeLabel = media.tertiaryLabel {
                    Text(episodeLabel)
                        .font(.cardMetadata)
                        .foregroundStyle(.textSecondary)
                        .lineLimit(1)
                }
            } else {
                Text(media.primaryLabel)
                    .font(.cardTitle)
                    .lineLimit(2)

                if let secondaryLabel = media.secondaryLabel {
                    Text(secondaryLabel)
                        .font(.cardMetadata)
                        .foregroundStyle(.textSecondary)
                        .lineLimit(1)
                }
            }

            if let duration = media.duration {
                Text(duration.mediaDurationText())
                    .font(.cardMetadata.monospacedDigit())
                    .foregroundStyle(.textSecondary)
            }
        }
        .foregroundStyle(.textPrimary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var artwork: some View {
        MediaImageView(
            viewModel: MediaImageViewModel(
                services: services,
                artworkKind: .art,
                media: .playable(media),
            ),
        )
        .frame(width: artworkWidth, height: artworkHeight)
        .mediaArtworkStyle(.standard)
        .overlay(alignment: .topLeading) {
            if isCurrent {
                PlayerQueueCurrentBadge()
                    .padding(PlinxCardMetrics.badgeInset)
            }
        }
    }
}

/// The queue's Now Playing mark on the current item's artwork: a card badge. Its label is `textPrimary`, which reads on
/// the `badgeBackground` pill over any artwork; the accent shows as a dot beside it, so the badge stays legible over
/// bright thumbnails and with any accent a parent picks.
struct PlayerQueueCurrentBadge: View {
    static let labelColor: Color = .textPrimary
    static let markColor: Color = .selectionAccent

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(Self.markColor)
                .frame(width: 6, height: 6)
                .accessibilityHidden(true)
            Text("player.queue.current")
        }
        .font(.badge)
        .foregroundStyle(Self.labelColor)
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(.badgeBackground, in: Capsule(style: .continuous))
    }
}
