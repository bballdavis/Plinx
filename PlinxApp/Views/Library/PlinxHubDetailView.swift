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
                        ProgressView()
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
            } else if let errorMessage = viewModel.errorMessage, viewModel.items.isEmpty {
                ContentUnavailableView(
                    errorMessage,
                    systemImage: "exclamationmark.triangle.fill",
                    description: Text("common.errors.tryAgainLater")
                )
                .symbolRenderingMode(.multicolor)
            } else if viewModel.items.isEmpty {
                ContentUnavailableView(
                    "hub.empty",
                    systemImage: "square.grid.2x2.fill"
                )
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .task {
            await viewModel.load()
        }
    }

    @ViewBuilder
    private func card(_ media: MediaDisplayItem) -> some View {
        if usesLandscapeCards {
            PlinxLibraryLandscapeMediaCard(media: media, width: gridMetrics.cardWidth, showsLabels: true) {
                onSelectMedia(media)
            }
            .modifier(QuickActionLongPress(media: media, action: onLongPressMedia))
        } else {
            PlinxLibraryPortraitMediaCard(media: media, width: gridMetrics.cardWidth, showsLabels: true) {
                onSelectMedia(media)
            }
            .modifier(QuickActionLongPress(media: media, action: onLongPressMedia))
        }
    }
}

private struct QuickActionLongPress: ViewModifier {
    let media: MediaDisplayItem
    let action: ((MediaDisplayItem) -> Void)?

    func body(content: Content) -> some View {
        if let action {
            content.plinxQuickActionLongPress { action(media) }
        } else {
            content
        }
    }
}
#endif
