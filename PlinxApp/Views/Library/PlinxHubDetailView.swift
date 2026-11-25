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

#if !os(tvOS)
/// Plinx's "see all" page for a recommendation row, on iPhone and iPad: a
/// library row's page and a related row's page on a title's details.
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

    @State private var gridContainerWidth: CGFloat = 0

    private var gridMetrics: LibraryCardLayoutPolicy.GridMetrics {
        LibraryCardLayoutPolicy.gridMetrics(
            availableWidth: libraryGridAvailableWidth(containerWidth: gridContainerWidth),
            usesLandscapeCards: usesLandscapeCards
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                PlinxLibraryHeaderRow(
                    title: hub.title,
                    tabs: [],
                    selectedTab: .constant(.recommended),
                    onBack: { dismiss() }
                )
                .padding(.top, 4)

                LazyVGrid(columns: libraryGridColumns(gridMetrics), spacing: 16) {
                    ForEach(viewModel.items) { media in
                        card(media)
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
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .padding(.horizontal, libraryGridHorizontalPadding)
            .padding(.top, 16)
            .padding(.bottom, 20)
        }
        .accessibilityIdentifier("library.hubDetail.scroll")
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { gridContainerWidth = $0 }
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
        .toolbarBackground(.hidden, for: .navigationBar)
        .task {
            await viewModel.load()
        }
    }

    private func card(_ media: MediaDisplayItem) -> some View {
        MediaItemCard(
            media: media,
            shape: usesLandscapeCards ? .landscape : .poster,
            width: gridMetrics.cardWidth,
            onTap: { onSelectMedia(media) },
            onLongPress: onLongPressMedia.map { action in { action(media) } }
        )
    }
}
#endif
