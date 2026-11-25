import PlinxUI
import SwiftUI

struct HubDetailView: View {
    @State var viewModel: HubDetailViewModel
    let onSelectMedia: (MediaDisplayItem) -> Void

    var body: some View {
        ScrollView {
            PosterGrid { cardWidth in
                if viewModel.isLoading, viewModel.items.isEmpty {
                    PosterSkeletonCards(width: cardWidth)
                }
                ForEach(viewModel.items, id: \.id) { item in
                    MediaItemCard(media: item, shape: .poster, width: cardWidth) {
                        onSelectMedia(item)
                    }
                    .task {
                        await viewModel.loadMoreIfNeeded(currentItem: item)
                    }
                }

                if viewModel.isLoadingMore {
                    PlinxLoadingStateView(role: .inline)
                        .frame(width: cardWidth)
                }
            }
            .padding(.horizontal, PosterGridMetrics.horizontalPadding)
            .padding(.vertical, PosterGridMetrics.verticalPadding)
        }
        .navigationTitle(viewModel.hub.title)
        #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
        #endif
            .overlay {
                if viewModel.isLoading, viewModel.items.isEmpty {
                    EmptyView()
                } else if viewModel.errorMessage != nil, viewModel.items.isEmpty {
                    PlinxStateView(.error, onRetry: { Task { await viewModel.reload() } })
                } else if viewModel.items.isEmpty, !viewModel.isLoading {
                    PlinxStateView(.empty)
                }
            }
            .task {
                await viewModel.load()
            }
    }
}
