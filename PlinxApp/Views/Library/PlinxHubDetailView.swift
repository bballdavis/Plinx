import PlinxCore
import PlinxUI
import SwiftUI

/// Navigation value for a library recommendation row's "see all" page.
///
/// The library travels with the row so the page can use the same card shape
/// and artwork as the library it was opened from, and the services of the
/// library's server.
struct PlinxHubDetailRoute: Hashable {
    let hub: Hub
    let library: Library
}

#if os(tvOS)
private enum PlinxHubDetailFocusTarget: Hashable {
    case back
    case item(String)
}
#endif

/// Plinx's "see all" page for a recommendation row: a library row's page and
/// a related row's page on a title's details, on every platform.
///
/// Every row pages through `HubDetailViewModel` over its server's
/// `MediaServices`, so `SafeMediaServices` checks each page against the
/// current policy. A row with a server endpoint pages that endpoint; a row
/// Plinx assembled itself (no key) pages the items it already holds.
struct PlinxHubDetailView: View {
    @Environment(\.dismiss) private var dismiss

    let hub: Hub
    let usesLandscapeCards: Bool
    @State var viewModel: HubDetailViewModel
    let onSelectMedia: (MediaDisplayItem) -> Void
    /// Quick actions on a long press; `nil` where the screen offers none.
    var onLongPressMedia: ((MediaDisplayItem) -> Void)?
    /// Apple TV: moves the focus to the shell header, on Up from Back.
    var onRequestShellNavigationFocus: () -> Void = {}
    /// Apple TV: changes when a Down from the shell header asks the page for its focus.
    var contentFocusRequest = 0

    #if os(tvOS)
    @FocusState private var focusedTarget: PlinxHubDetailFocusTarget?
    @State private var contentFocusGeneration = 0
    /// The card focused last, so returning from a title's page lands on it again.
    @State private var lastFocusedItemID: String?
    /// When the first cards, arriving while Back holds the focus, may take it.
    @State private var firstFocus = PlinxTVPageFirstFocus()
    #else
    @State private var gridContainerWidth: CGFloat = 0

    private var gridMetrics: LibraryCardLayoutPolicy.GridMetrics {
        LibraryCardLayoutPolicy.gridMetrics(
            availableWidth: libraryGridAvailableWidth(containerWidth: gridContainerWidth),
            usesLandscapeCards: usesLandscapeCards
        )
    }
    #endif

    #if os(tvOS)
    var body: some View {
        VStack(spacing: 0) {
            PlinxTVPageContextRow(title: hub.title) {
                Button {
                    dismiss()
                } label: {
                    PlinxTVBackButtonLabel()
                }
                .buttonStyle(.plinx(.secondary, width: .fit))
                .focusEffectDisabled()
                .focused($focusedTarget, equals: .back)
                .accessibilityIdentifier("library.hubDetail.back")
                .onMoveCommand { direction in
                    switch direction {
                    case .up:
                        contentFocusGeneration &+= 1
                        onRequestShellNavigationFocus()
                    case .down:
                        focusedTarget = contentFocusTarget
                    default:
                        break
                    }
                }
            }

            Group {
                if viewModel.isLoading, viewModel.items.isEmpty {
                    PlinxLoadingStateView(
                        role: .content,
                        label: LocalizedStringResource("library.browse.loading", table: "Plinx")
                    )
                } else if viewModel.errorMessage != nil, viewModel.items.isEmpty {
                    PlinxStateView(.error, onRetry: { Task { await viewModel.reload() } })
                } else if viewModel.items.isEmpty {
                    PlinxStateView(.empty)
                } else {
                    PlinxTVPageScrollView {
                        PlinxTVPageGrid(layout: usesLandscapeCards ? .landscape : .portrait) { cardWidth in
                            ForEach(viewModel.items) { media in
                                card(media, width: cardWidth)
                                    .focused($focusedTarget, equals: .item(media.id))
                                    .task {
                                        await viewModel.loadMoreIfNeeded(currentItem: media)
                                    }
                            }
                        }

                        if viewModel.isLoadingMore {
                            PlinxLoadingStateView(role: .inline)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .accessibilityIdentifier("library.hubDetail.scroll")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .task {
            await viewModel.load()
        }
        // When the system places the focus itself (as the page is pushed), it takes the page's target, not Back.
        .defaultFocus($focusedTarget, contentFocusTarget)
        .onAppear {
            // The first card (or the card left last), or Back while the cards load.
            firstFocus.pageAppeared()
            restoreContentFocus()
        }
        .onChange(of: contentFocusRequest) { _, _ in
            restoreContentFocus()
        }
        .onChange(of: focusedTarget) { _, target in
            guard case let .item(id) = target else { return }
            lastFocusedItemID = id
            firstFocus.contentFocused()
        }
        .onChange(of: viewModel.items.isEmpty) { _, isEmpty in
            // The first cards arrived just after the page appeared, while Back held the focus it was given: the first
            // card takes it. Later cards leave Back focused (`PlinxTVPageFirstFocus`).
            guard !isEmpty, firstFocus.allowsHandOff(isBackFocused: focusedTarget == .back) else { return }
            restoreContentFocus()
        }
    }

    /// Focuses the card left last, else the first card, else Back. It waits a turn so the target is in the view tree
    /// (on appearing, when the cards arrive, or on a Down from the shell).
    private func restoreContentFocus() {
        contentFocusGeneration &+= 1
        let generation = contentFocusGeneration
        Task { @MainActor in
            await Task.yield()
            guard generation == contentFocusGeneration else { return }
            focusedTarget = contentFocusTarget
        }
    }

    private var contentFocusTarget: PlinxHubDetailFocusTarget {
        PlinxTVFocusCoordinator.resolvedContentID(
            currentID: lastFocusedItemID,
            availableIDs: viewModel.items.map(\.id)
        ).map(PlinxHubDetailFocusTarget.item) ?? .back
    }
    #else
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                PlinxLibraryHeaderRow(
                    title: hub.title,
                    tabs: [],
                    selectedTab: .constant(.recommended),
                    onBack: { dismiss() }
                )

                LazyVGrid(columns: libraryGridColumns(gridMetrics), spacing: 16) {
                    ForEach(viewModel.items) { media in
                        card(media, width: gridMetrics.cardWidth)
                            .task {
                                await viewModel.loadMoreIfNeeded(currentItem: media)
                            }
                    }

                    if viewModel.isLoadingMore {
                        PlinxLoadingStateView(role: .inline)
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(width: gridMetrics.contentWidth)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, libraryGridHorizontalPadding)
                .padding(.top, libraryContentTopInset)
                .padding(.bottom, 20)
            }
        }
        .accessibilityIdentifier("library.hubDetail.scroll")
        .libraryGridPageWidth($gridContainerWidth)
        .overlay {
            if viewModel.isLoading, viewModel.items.isEmpty {
                PlinxLoadingStateView(
                    role: .content,
                    label: LocalizedStringResource(
                        "library.browse.loading",
                        table: "Plinx"
                    )
                )
            } else if viewModel.errorMessage != nil, viewModel.items.isEmpty {
                PlinxStateView(.error, onRetry: { Task { await viewModel.reload() } })
            } else if viewModel.items.isEmpty {
                PlinxStateView(.empty)
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .task {
            await viewModel.load()
        }
    }
    #endif

    private func card(_ media: MediaDisplayItem, width: CGFloat) -> some View {
        MediaItemCard(
            media: media,
            shape: usesLandscapeCards ? .landscape : .poster,
            width: width,
            // The page has no hero to point at the focused card (only Apple TV reports focus).
            reportsFocus: false,
            onTap: { onSelectMedia(media) },
            onLongPress: onLongPressMedia.map { action in { action(media) } }
        )
    }
}
