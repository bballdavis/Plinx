import PlinxUI
import SwiftUI

#if os(tvOS)
private enum PlinxCollectionFocusTarget: Hashable {
    case back
    case item(String)
}
#endif

/// Plinx collection page on the shared `CollectionDetailViewModel`.
///
/// Collections are containers: `SafeMediaServices` filters their entries one
/// by one, so the grid only ever holds titles the current policy allows.
struct PlinxCollectionDetailView: View {
    @State private var viewModel: CollectionDetailViewModel
    private let onSelectMedia: (MediaDisplayItem) -> Void
    private let onLongPressMedia: (MediaDisplayItem) -> Void
    private let onRequestShellNavigationFocus: () -> Void
    private let contentFocusRequest: Int

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.preferredLandscapeArtworkKind) private var preferredLandscapeArtworkKind
    #if os(tvOS)
    @FocusState private var focusedTarget: PlinxCollectionFocusTarget?
    @State private var contentFocusGeneration = 0
    /// The card focused last, so returning from a title's page lands on it again.
    @State private var lastFocusedItemID: String?
    /// When the first cards, arriving while Back holds the focus, may take it.
    @State private var firstFocus = PlinxTVPageFirstFocus()
    #endif

    init(
        viewModel: CollectionDetailViewModel,
        onSelectMedia: @escaping (MediaDisplayItem) -> Void,
        onLongPressMedia: @escaping (MediaDisplayItem) -> Void = { _ in },
        onRequestShellNavigationFocus: @escaping () -> Void = {},
        contentFocusRequest: Int = 0
    ) {
        _viewModel = State(initialValue: viewModel)
        self.onSelectMedia = onSelectMedia
        self.onLongPressMedia = onLongPressMedia
        self.onRequestShellNavigationFocus = onRequestShellNavigationFocus
        self.contentFocusRequest = contentFocusRequest
    }

    #if !os(tvOS)
    @State private var gridContainerWidth: CGFloat = 0

    /// The library's grid: as many poster columns as fit, widened to fill the width.
    private var gridMetrics: LibraryCardLayoutPolicy.GridMetrics {
        LibraryCardLayoutPolicy.gridMetrics(
            availableWidth: libraryGridAvailableWidth(containerWidth: gridContainerWidth),
            usesLandscapeCards: false
        )
    }

    private var columns: [GridItem] {
        libraryGridColumns(gridMetrics)
    }
    #endif

    var body: some View {
        VStack(spacing: 0) {
            #if os(tvOS)
            contextRow
            #endif

            Group {
                if viewModel.isLoading && viewModel.items.isEmpty {
                    PlinxBrandedLoadingView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if viewModel.errorMessage != nil, viewModel.items.isEmpty {
                    PlinxStateView(.error, onRetry: { Task { await viewModel.reload() } })
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if viewModel.items.isEmpty {
                    PlinxStateView(.empty)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    #if os(tvOS)
                    tvCollectionContent
                    #else
                    ScrollView {
                        if let years = viewModel.yearsText ?? viewModel.elementsCountText {
                            Text(years)
                                .font(.subheadline)
                                .foregroundStyle(.textSecondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 16)
                                .padding(.top, 8)
                        }
                        LazyVGrid(columns: columns, spacing: 16) {
                            ForEach(viewModel.items, id: \.id) { item in
                                collectionItem(item)
                            }
                        }
                        .padding(libraryGridHorizontalPadding)
                    }
                    .libraryGridPageWidth($gridContainerWidth)
                    #endif
                }
            }
        }
        #if !os(tvOS)
        .safeAreaInset(edge: .top, spacing: 0) {
            PlinxPageHeader {
                PlinxChromeButton(systemImage: "chevron.left") {
                    dismiss()
                }
                .accessibilityIdentifier("collection.back")
            } title: {
                PlinxPageTitle(Text(verbatim: viewModel.collection.title), accessibilityIdentifier: "collection.title")
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        #endif
        .toolbarBackground(.hidden, for: .navigationBar)
        .task { await viewModel.load() }
        .onChange(of: ContentSafetyGate.shared.revision) { _, _ in
            // Entries listed under the previous policy are replaced, never merged.
            Task { await viewModel.reload() }
        }
        .onChange(of: scenePhase) { _, newValue in
            guard newValue == .active else { return }
            Task { await viewModel.refreshIfNeeded() }
        }
        #if os(tvOS)
        // When the system places the focus itself (as the page is pushed), it takes the page's target, not Back.
        .defaultFocus($focusedTarget, contentFocusTarget)
        .onAppear {
            // The first card (or the card left last), or Back while the cards load.
            firstFocus.pageAppeared()
            restoreContentFocus(forceTransfer: true)
            Task { await viewModel.refreshIfNeeded() }
        }
        .onChange(of: contentFocusRequest) { _, _ in
            restoreContentFocus(forceTransfer: true)
        }
        .onChange(of: focusedTarget) { _, target in
            switch target {
            case let .item(id):
                lastFocusedItemID = id
                firstFocus.contentFocused()
            case .back, nil:
                break
            }
        }
        .onChange(of: viewModel.items.map(\.id)) { oldIDs, newIDs in
            switch focusedTarget {
            case let .item(currentID):
                let resolved = PlinxTVFocusCoordinator.resolvedContentID(
                    currentID: currentID,
                    previousIDs: oldIDs,
                    availableIDs: newIDs
                )
                focusedTarget = resolved.map(PlinxCollectionFocusTarget.item) ?? .back
            case .back:
                // The first cards arrived just after the page appeared, while Back held the focus it was given: the
                // first card takes it. Later cards leave Back focused (`PlinxTVPageFirstFocus`).
                guard !newIDs.isEmpty, firstFocus.allowsHandOff(isBackFocused: true) else { return }
                restoreContentFocus(forceTransfer: true)
            case nil:
                break
            }
        }
        #else
        .onAppear {
            Task { await viewModel.refreshIfNeeded() }
        }
        #endif
    }

    #if os(tvOS)
    private var contextRow: some View {
        PlinxTVPageContextRow(title: viewModel.collection.title) {
            Button {
                dismiss()
            } label: {
                PlinxTVBackButtonLabel()
            }
            .buttonStyle(.plinx(.secondary, width: .fit))
            .focusEffectDisabled()
            .focused($focusedTarget, equals: .back)
            .accessibilityIdentifier("collection.back")
            .onMoveCommand { direction in
                switch direction {
                case .up:
                    contentFocusGeneration &+= 1
                    onRequestShellNavigationFocus()
                case .down:
                    restoreContentFocus()
                default:
                    break
                }
            }
        }
    }

    private var tvCollectionContent: some View {
        PlinxTVPageScrollView {
            if let years = viewModel.yearsText ?? viewModel.elementsCountText {
                Text(years)
                    .font(.facts)
                    .foregroundStyle(.textSecondary)
            }
            PlinxTVPageGrid(layout: usesLandscapeCollectionGrid ? .landscape : .portrait) { cardWidth in
                ForEach(viewModel.items, id: \.id) { item in
                    collectionItem(item, width: cardWidth)
                }
            }
        }
    }

    private var usesLandscapeCollectionGrid: Bool {
        preferredLandscapeArtworkKind != nil || viewModel.items.contains { $0.type == .clip }
    }

    private func collectionItem(_ item: MediaDisplayItem, width: CGFloat) -> some View {
        MediaItemCard(
            media: item,
            shape: usesLandscapeCollectionGrid ? .landscape : .poster,
            width: width,
            // The collection's own thumbnails, as the grid has always shown.
            artworkKind: .thumb,
            // The collection page has no hero to point at the focused card.
            reportsFocus: false,
            onTap: { onSelectMedia(item) },
            onLongPress: { onLongPressMedia(item) }
        )
        .focused($focusedTarget, equals: .item(item.id))
    }

    /// Focuses the card left last, else the first card, else Back. `forceTransfer` waits a turn so the target is in
    /// the view tree (on appearing, when the cards arrive, or on a Down from the shell).
    private func restoreContentFocus(forceTransfer: Bool = false) {
        guard forceTransfer else {
            focusedTarget = contentFocusTarget
            return
        }

        contentFocusGeneration &+= 1
        let generation = contentFocusGeneration
        Task { @MainActor in
            await Task.yield()
            guard generation == contentFocusGeneration else { return }
            focusedTarget = contentFocusTarget
        }
    }

    private var contentFocusTarget: PlinxCollectionFocusTarget {
        PlinxTVFocusCoordinator.resolvedContentID(
            currentID: lastFocusedItemID,
            availableIDs: viewModel.items.map(\.id)
        ).map(PlinxCollectionFocusTarget.item) ?? .back
    }
    #else
    private func collectionItem(_ item: MediaDisplayItem) -> some View {
        MediaItemCard(
            media: item,
            shape: .poster,
            width: gridMetrics.cardWidth,
            artworkKind: .thumb,
            onTap: { onSelectMedia(item) },
            onLongPress: { onLongPressMedia(item) }
        )
    }
    #endif
}
