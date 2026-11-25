import SwiftUI
import PlinxUI

struct MediaCarousel: View {
    enum Layout { case portrait, landscape }

    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.railPageMargin) private var pageMargin
    #if os(tvOS)
        @FocusState private var isViewAllFocused: Bool
        @FocusState private var focusedItemID: String?
        @State private var lastFocusedItemID: String?
    #elseif os(macOS)
        @State private var isViewAllFocused = false
    #endif

    let layout: Layout
    let items: [MediaDisplayItem]
    let showsLabels: Bool
    let onViewAll: (() -> Void)?
    let onSelectMedia: (MediaDisplayItem) -> Void

    init(
        layout: Layout,
        items: [MediaDisplayItem],
        showsLabels: Bool,
        onViewAll: (() -> Void)? = nil,
        onSelectMedia: @escaping (MediaDisplayItem) -> Void,
    ) {
        self.layout = layout
        self.items = items
        self.showsLabels = showsLabels
        self.onViewAll = onViewAll
        self.onSelectMedia = onSelectMedia
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: LayoutMetrics.railSpacing(for: layout)) {
                ForEach(items, id: \.id) { item in
                    card(for: item)
                    #if os(tvOS)
                        .focused($focusedItemID, equals: item.id)
                    #endif
                }
                if let onViewAll {
                    viewAllCard(action: onViewAll)
                }
            }
            .padding(.vertical, LayoutMetrics.railVerticalInset)
        }
        #if !os(tvOS)
        // Gives the lifted card room inside the clipping scroll view without moving the rail.
        .padding(.vertical, -LayoutMetrics.railVerticalInset)
        #endif
        .railBleed(pageMargin: pageMargin)
        .mouseDragScrolling()
        #if os(tvOS)
            .scrollClipDisabled()
            .focusSection()
            .onChange(of: focusedItemID) { oldID, newID in
                guard let newID else { return }
                // `defaultFocus` is ignored when entering a focus section with the remote, so redirect by hand.
                if oldID == nil, let target = entryItemID, target != newID {
                    focusedItemID = target
                    return
                }
                lastFocusedItemID = newID
            }
            .onChange(of: isViewAllFocused) { _, isFocused in
                // Moving back from "View all" lands on the last card, which must not be redirected.
                if isFocused {
                    lastFocusedItemID = items.last?.id
                }
            }
        #endif
    }

    #if os(tvOS)
        private var entryItemID: String? {
            if let lastFocusedItemID, items.contains(where: { $0.id == lastFocusedItemID }) {
                return lastFocusedItemID
            }
            return items.first?.id
        }
    #endif

    private func card(for media: MediaDisplayItem) -> some View {
        MediaItemCard(
            media: media,
            shape: layout == .landscape ? .landscape : .poster,
            width: cardSize(for: layout).width,
            showsLabels: showsLabels,
            onTap: { onSelectMedia(media) }
        )
    }

    private func viewAllCard(action: @escaping () -> Void) -> some View {
        let size = cardSize(for: layout)
        let card = viewAllCardContent(size: size)

        #if os(tvOS)
            return card
                .focusable()
                .focused($isViewAllFocused)
                .onPlayPauseCommand(perform: action)
                .onTapGesture(perform: action)
                .frame(width: size.width, alignment: .leading)
        #else
            return Button(action: action) {
                card
            }
            .buttonStyle(.plain)
            #if os(macOS)
                .onHover { isViewAllFocused = $0 }
            #endif
                .frame(width: size.width, alignment: .leading)
        #endif
    }

    private func viewAllCardContent(size: CGSize) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "rectangle.stack.badge.plus")
                .font(.system(size: iconSize(for: layout), weight: .semibold))
            Text("hub.viewAll")
                .font(labelFont)
                .fontWeight(.semibold)
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(.textSecondary)
        .frame(width: size.width, height: size.height)
        .background(.surfaceSubtle)
        .mediaArtworkStyle(borderColor: .strokeSubtle)
        #if os(tvOS) || os(macOS)
            .plinxCardFocus(isFocused: isViewAllFocused, cornerRadius: Radius.card)
        #endif
    }

    private func cardSize(for layout: Layout) -> CGSize {
        LayoutMetrics.cardSize(for: layout, sizeClass: sizeClass)
    }

    private func iconSize(for layout: Layout) -> CGFloat {
        switch layout {
        case .portrait:
            #if os(tvOS)
                56
            #else
                34
            #endif
        case .landscape:
            #if os(tvOS)
                44
            #else
                28
            #endif
        }
    }

    private var labelFont: Font {
        #if os(tvOS)
            .headline
        #else
            .subheadline
        #endif
    }
}

// MARK: - Rail metrics

// Rail spacing and card sizes for each `MediaCarousel.Layout`. The generic
// metrics are `LayoutMetrics` in PlinxUI (Tokens/Metrics.swift); these depend
// on the app's media layouts, so they live with the rail.
extension LayoutMetrics {
    /// The card radius under its upstream name, for the Seerr screens; new code reads `Radius.card`.
    static var cardCornerRadius: CGFloat { Radius.card }

    static func railSpacing(for layout: MediaCarousel.Layout) -> CGFloat {
        switch layout {
        case .portrait:
            #if os(tvOS)
                28
            #else
                12
            #endif
        case .landscape:
            #if os(tvOS)
                32
            #else
                16
            #endif
        }
    }

    /// Card height before the poster size setting is applied.
    static func baseCardHeight(for layout: MediaCarousel.Layout, sizeClass: UserInterfaceSizeClass?) -> CGFloat {
        switch layout {
        case .portrait:
            #if os(tvOS)
                320
            #else
                sizeClass == .compact ? 180 : 240
            #endif
        case .landscape:
            #if os(tvOS)
                180
            #else
                sizeClass == .compact ? 90 : 124
            #endif
        }
    }

    /// Card size in a rail. Plinx cards ignore the upstream poster size setting, so only Live TV passes a scale.
    static func cardSize(
        for layout: MediaCarousel.Layout,
        sizeClass: UserInterfaceSizeClass?,
        posterScale: CGFloat = 1,
    ) -> CGSize {
        let height = baseCardHeight(for: layout, sizeClass: sizeClass) * posterScale
        switch layout {
        case .portrait:
            return CGSize(width: height * 2 / 3, height: height)
        case .landscape:
            return CGSize(width: height * 16 / 9, height: height)
        }
    }
}
