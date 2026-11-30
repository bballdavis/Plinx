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

    #if os(tvOS)
    private var cardWidth: CGFloat {
        usesLandscapeCollectionGrid ? 320 : 200
    }

    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: cardWidth, maximum: cardWidth), spacing: 32)]
    }
    #else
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
                    ScrollView {
                        if let years = viewModel.yearsText ?? viewModel.elementsCountText {
                            Text(years)
                                .font(.subheadline)
                                .foregroundStyle(.textSecondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 16)
                                .padding(.top, 8)
                        }
                        LazyVGrid(columns: columns, spacing: gridRowSpacing) {
                            ForEach(viewModel.items, id: \.id) { item in
                                collectionItem(item)
                            }
                        }
                        .padding(collectionGridPadding)
                    }
                    #if !os(tvOS)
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
        .onAppear {
            focusedTarget = .back
            Task { await viewModel.refreshIfNeeded() }
        }
        .onChange(of: contentFocusRequest) { _, _ in
            restoreContentFocus(forceTransfer: true)
        }
        .onChange(of: viewModel.items.map(\.id)) { oldIDs, newIDs in
            guard case let .item(currentID) = focusedTarget else { return }
            let resolved = PlinxTVFocusCoordinator.resolvedContentID(
                currentID: currentID,
                previousIDs: oldIDs,
                availableIDs: newIDs
            )
            focusedTarget = resolved.map(PlinxCollectionFocusTarget.item) ?? .back
        }
        #else
        .onAppear {
            Task { await viewModel.refreshIfNeeded() }
        }
        #endif
    }

    private var collectionGridPadding: CGFloat {
        #if os(tvOS)
        36
        #else
        libraryGridHorizontalPadding
        #endif
    }

    private var gridRowSpacing: CGFloat {
        #if os(tvOS)
        32
        #else
        16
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
            .onMoveCommand { direction in
                switch direction {
                case .up:
                    contentFocusGeneration &+= 1
                    onRequestShellNavigationFocus()
                case .down:
                    restoreContentFocus(preferFirstItem: true)
                default:
                    break
                }
            }
        }
    }

    private var usesLandscapeCollectionGrid: Bool {
        preferredLandscapeArtworkKind != nil || viewModel.items.contains { $0.type == .clip }
    }

    #endif

    @ViewBuilder
    private func collectionItem(_ item: MediaDisplayItem) -> some View {
        #if os(tvOS)
        MediaItemCard(
            media: item,
            shape: usesLandscapeCollectionGrid ? .landscape : .poster,
            width: cardWidth,
            // The collection's own thumbnails, as the grid has always shown.
            artworkKind: .thumb,
            // The collection page has no hero to point at the focused card.
            reportsFocus: false,
            onTap: { onSelectMedia(item) },
            onLongPress: { onLongPressMedia(item) }
        )
        .focused($focusedTarget, equals: .item(item.id))
        .onMoveCommand { direction in
            guard direction == .up,
                  item.id == viewModel.items.first?.id else { return }
            focusedTarget = .back
        }
        #else
        MediaItemCard(
            media: item,
            shape: .poster,
            width: gridMetrics.cardWidth,
            artworkKind: .thumb,
            onTap: { onSelectMedia(item) },
            onLongPress: { onLongPressMedia(item) }
        )
        #endif
    }

    #if os(tvOS)
    private func restoreContentFocus(
        preferFirstItem: Bool = false,
        forceTransfer: Bool = false
    ) {
        let ids = viewModel.items.map(\.id)
        let currentID: String?
        if case let .item(id) = focusedTarget {
            currentID = id
        } else {
            currentID = nil
        }
        let resolved = PlinxTVFocusCoordinator.resolvedContentID(
            currentID: preferFirstItem ? nil : currentID,
            availableIDs: ids
        )
        let target = resolved.map(PlinxCollectionFocusTarget.item) ?? .back
        guard forceTransfer else {
            focusedTarget = target
            return
        }

        contentFocusGeneration &+= 1
        let generation = contentFocusGeneration
        focusedTarget = nil
        Task { @MainActor in
            await Task.yield()
            guard generation == contentFocusGeneration else { return }
            focusedTarget = target
        }
    }
    #endif
}
