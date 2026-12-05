import Observation
import SwiftUI
import PlinxUI

struct RelatedHubsSection: View {
    @Environment(MediaServices.self) private var mediaServices
    #if os(tvOS)
        @EnvironmentObject private var coordinator: MainCoordinator
    #endif
    @Bindable var viewModel: MediaDetailViewModel
    #if !os(tvOS)
        @State private var selectedHub: Hub?
    #endif
    let onSelectMedia: (MediaDisplayItem) -> Void

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                Divider()

                relatedContent
            }
            .padding(.horizontal, LayoutMetrics.detailSectionMargin)
            .environment(\.railPageMargin, LayoutMetrics.detailSectionMargin)
            .padding(.bottom, 32)
        }
        .textCase(nil)
        #if !os(tvOS)
            // The same "see all" page as a library's rows (iPhone and iPad have one). Its Back button closes the
            // sheet, and a tap does what it does in the row: it opens the title's details.
            .sheet(item: $selectedHub) { hub in
                PlinxHubDetailView(
                    hub: hub,
                    usesLandscapeCards: false,
                    viewModel: HubDetailViewModel(hub: hub, services: mediaServices),
                    onSelectMedia: { media in
                        selectedHub = nil
                        onSelectMedia(media)
                    },
                )
                .environment(mediaServices)
            }
        #endif
    }

    @ViewBuilder
    private var relatedContent: some View {
        if let errorMessage = viewModel.relatedHubsErrorMessage {
            Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.destructive)
                .font(.facts)
        } else if viewModel.isLoadingRelatedHubs, viewModel.relatedHubs.isEmpty {
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                Text("media.detail.loadingRelated")
                    .font(.facts)
                    .foregroundStyle(.textSecondary)
            }
        } else if viewModel.relatedHubs.isEmpty {
            Text("media.detail.noRelated")
                .font(.facts)
                .foregroundStyle(.textSecondary)
        } else {
            VStack(alignment: .leading, spacing: 20) {
                ForEach(viewModel.relatedHubs) { hub in
                    MediaHubSection(
                        title: hub.title,
                        onViewAll: headerViewAllAction(for: hub),
                    ) {
                        MediaCarousel(
                            layout: .portrait,
                            items: hub.items,
                            showsLabels: true,
                            onViewAll: carouselViewAllAction(for: hub),
                            viewAllRowTitle: hub.title,
                            onSelectMedia: onSelectMedia,
                        )
                    }
                }
            }
        }
    }

    private func headerViewAllAction(for hub: Hub) -> (() -> Void)? {
        #if !os(tvOS)
            guard hub.canOpenDetail else { return nil }
            return { selectedHub = hub }
        #else
            return nil
        #endif
    }

    private func carouselViewAllAction(for hub: Hub) -> (() -> Void)? {
        guard hub.canShowViewAll else { return nil }
        #if os(tvOS)
            return { coordinator.showHubDetail(hub) }
        #else
            return nil
        #endif
    }
}
