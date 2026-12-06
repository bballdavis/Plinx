import PlinxCore
import PlinxUI
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// Youtarr's See all pages on Discover (docs/product/seerr-discover.md)
// ─────────────────────────────────────────────────────────────────────────────
//
// New Videos and All Videos open `YoutarrVideosPage`, every video the profile
// may see in a paged grid; Browse Channels opens `YoutarrChannelsPage`. Each
// page reads Youtarr through its own `YoutarrExploreViewModel`, so it applies
// the same server and local safety policies as the Discover page.
//
// ─────────────────────────────────────────────────────────────────────────────

/// Every Youtarr video the profile may see, in a paged grid (`DiscoverRoute.youtarrVideos`).
struct YoutarrVideosPage: View {
    @StateObject private var viewModel: YoutarrExploreViewModel
    @State private var selectedVideo: YoutarrVideo?
    @State private var requestTasks: [String: Task<Void, Never>] = [:]
    /// The grid's width inside its padding, for `YoutarrCardMetrics.videoGrid`.
    @State private var videoGridWidth: CGFloat = 0
    #if !os(tvOS)
        @Environment(\.horizontalSizeClass) private var sizeClass
    #else
        private let sizeClass: UserInterfaceSizeClass? = nil
    #endif
    /// Apple TV: Up from Back returns to the shell header's tab.
    private let onRequestShellNavigationFocus: () -> Void

    init(
        configuration: YoutarrConfiguration,
        safetyPolicy: SafetyPolicy,
        client: YoutarrClient? = nil,
        onRequestShellNavigationFocus: @escaping () -> Void = {}
    ) {
        _viewModel = StateObject(
            wrappedValue: YoutarrExploreViewModel(
                configuration: configuration,
                localSafetyPolicy: safetyPolicy,
                client: client,
                includesChannels: false
            )
        )
        self.onRequestShellNavigationFocus = onRequestShellNavigationFocus
    }

    var body: some View {
        DiscoverSectionPage(
            title: Text("youtarr.explore.allVideos", tableName: "Plinx"),
            screenIdentifier: "youtarr.videos.screen",
            backIdentifier: "youtarr.videos.back",
            refresh: { [viewModel] in await viewModel.reload() },
            onRequestShellNavigationFocus: onRequestShellNavigationFocus
        ) {
            content
        }
        .task {
            await viewModel.load()
        }
        .sheet(item: $selectedVideo) { video in
            YoutarrVideoDetailSheet(
                video: video,
                configuration: viewModel.configuration,
                requestState: viewModel.requestState(for: video),
                requestAction: {
                    startRequest(video)
                }
            )
            #if os(iOS)
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            #endif
        }
        .onDisappear {
            requestTasks.values.forEach { $0.cancel() }
            requestTasks = [:]
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.phase {
        case .idle, .loading:
            PlinxLoadingStateView(
                role: .content,
                label: LocalizedStringResource("youtarr.explore.loadingVideos", table: "Plinx"),
                accessibilityIdentifier: "youtarr.loading"
            )
            .frame(maxWidth: .infinity, minHeight: 320)
        case .unavailable:
            YoutarrUnavailableState()
        case let .failed(message):
            PlinxStateView(
                .error,
                title: LocalizedStringResource("youtarr.explore.error", table: "Plinx"),
                verbatimMessage: message,
                titleIdentifier: "youtarr.explore.error",
                actionIdentifier: "youtarr.explore.retry",
                onRetry: reload
            )
        case .ready:
            if viewModel.videos.isEmpty {
                PlinxStateView(
                    .empty,
                    title: LocalizedStringResource("youtarr.explore.emptyVideos", table: "Plinx"),
                    message: LocalizedStringResource("youtarr.explore.emptyVideos.help", table: "Plinx"),
                    titleIdentifier: "youtarr.explore.emptyVideos"
                )
                .frame(minHeight: 320)
            } else {
                videoGrid
            }
        }
    }

    private var videoGrid: some View {
        let grid = YoutarrCardMetrics.videoGrid(availableWidth: videoGridWidth, sizeClass: sizeClass)
        return VStack(spacing: 14) {
            LazyVGrid(
                columns: grid.columns,
                alignment: .leading,
                spacing: YoutarrCardMetrics.spacing + PlinxCardMetrics.focusHalo
            ) {
                ForEach(viewModel.videos) { video in
                    YoutarrVideoCard(
                        video: video,
                        configuration: viewModel.configuration,
                        width: grid.cardWidth,
                        requestState: viewModel.requestState(for: video),
                        selectionAction: {
                            selectedVideo = video
                        },
                        longPressAction: {
                            selectedVideo = video
                        }
                    )
                    .plinxTVPageFirstItem(video.id == viewModel.videos.first?.id)
                    .task {
                        // Reaching the last card reads the next page.
                        await viewModel.loadMoreVideosIfNeeded(after: video)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { videoGridWidth = $0 }
            #if os(tvOS)
            // The page lays its content on the content edge and leaves room for the focus scale.
            .focusSection()
            #else
            .padding(.horizontal, LayoutMetrics.pageMargin)
            .padding(.vertical, PlinxCardMetrics.focusHalo)
            #endif

            if viewModel.isLoadingMoreVideos {
                PlinxLoadingStateView(
                    role: .inline,
                    accessibilityLabel: LocalizedStringResource("youtarr.explore.loadingMore", table: "Plinx")
                )
                .frame(maxWidth: .infinity)
                .padding()
            }
        }
        .accessibilityIdentifier("youtarr.videos.grid")
    }

    private func reload() {
        Task { @MainActor in
            await viewModel.reload()
        }
    }

    private func startRequest(_ video: YoutarrVideo) {
        guard requestTasks[video.youtubeId] == nil else { return }
        requestTasks[video.youtubeId] = Task { @MainActor in
            await viewModel.requestVideo(video)
            requestTasks[video.youtubeId] = nil
        }
    }
}

/// Every Youtarr channel the profile may see, in a grid (`DiscoverRoute.youtarrChannels`).
struct YoutarrChannelsPage: View {
    @StateObject private var viewModel: YoutarrExploreViewModel
    #if !os(tvOS)
        @Environment(\.horizontalSizeClass) private var sizeClass
    #else
        private let sizeClass: UserInterfaceSizeClass? = nil
        /// The grid's width between the content edges, for its columns.
        @State private var channelGridWidth: CGFloat = 0
    #endif
    /// Apple TV: Up from Back returns to the shell header's tab.
    private let onRequestShellNavigationFocus: () -> Void

    init(
        configuration: YoutarrConfiguration,
        safetyPolicy: SafetyPolicy,
        client: YoutarrClient? = nil,
        onRequestShellNavigationFocus: @escaping () -> Void = {}
    ) {
        _viewModel = StateObject(
            wrappedValue: YoutarrExploreViewModel(
                configuration: configuration,
                localSafetyPolicy: safetyPolicy,
                client: client
            )
        )
        self.onRequestShellNavigationFocus = onRequestShellNavigationFocus
    }

    var body: some View {
        DiscoverSectionPage(
            title: Text("youtarr.explore.browseChannels", tableName: "Plinx"),
            screenIdentifier: "youtarr.channels.screen",
            backIdentifier: "youtarr.channels.back",
            refresh: { [viewModel] in await viewModel.reload() },
            onRequestShellNavigationFocus: onRequestShellNavigationFocus
        ) {
            content
        }
        .task {
            await viewModel.load()
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.phase {
        case .idle, .loading:
            PlinxLoadingStateView(
                role: .content,
                label: LocalizedStringResource("youtarr.explore.loading", table: "Plinx"),
                accessibilityIdentifier: "youtarr.loading"
            )
            .frame(maxWidth: .infinity, minHeight: 320)
        case .unavailable:
            YoutarrUnavailableState()
        case let .failed(message):
            errorState(message)
        case .ready:
            if !viewModel.channels.isEmpty {
                channelGrid
            } else if let message = viewModel.channelsErrorMessage {
                errorState(message)
            } else {
                PlinxStateView(
                    .empty,
                    title: LocalizedStringResource("youtarr.explore.noApprovedChannels", table: "Plinx"),
                    message: LocalizedStringResource("youtarr.explore.noApprovedChannels.help", table: "Plinx"),
                    titleIdentifier: "youtarr.explore.empty.noApprovedChannels"
                )
                .frame(minHeight: 320)
            }
        }
    }

    private var channelGrid: some View {
        #if os(tvOS)
        // The Apple TV card grid's columns, of the channel card's width, between the content edges.
        let grid = PlinxTVPageGridLayout(
            availableWidth: channelGridWidth,
            targetWidth: YoutarrCardMetrics.channelWidth(sizeClass: sizeClass),
            spacing: YoutarrCardMetrics.spacing
        )
        let width = grid.cardWidth
        let columns = grid.columns
        let rowSpacing = grid.rowSpacing
        #else
        let width = YoutarrCardMetrics.channelWidth(sizeClass: sizeClass)
        let columns = [GridItem(.adaptive(minimum: width, maximum: width), spacing: YoutarrCardMetrics.spacing)]
        let rowSpacing = YoutarrCardMetrics.spacing + PlinxCardMetrics.focusHalo
        #endif
        return LazyVGrid(columns: columns, alignment: .leading, spacing: rowSpacing) {
            ForEach(viewModel.channels) { channel in
                YoutarrChannelLink(
                    channel: channel,
                    configuration: viewModel.configuration,
                    capabilities: viewModel.capabilities,
                    width: width
                )
                .plinxTVPageFirstItem(channel.id == viewModel.channels.first?.id)
            }
        }
        #if os(tvOS)
        // The page lays its content on the content edge and leaves room for the focus scale.
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { channelGridWidth = $0 }
        .accessibilityIdentifier("youtarr.channels.grid")
        .focusSection()
        #else
        .padding(.horizontal, LayoutMetrics.pageMargin)
        .padding(.vertical, PlinxCardMetrics.focusHalo)
        .accessibilityIdentifier("youtarr.channels.grid")
        #endif
    }

    private func errorState(_ message: String) -> some View {
        PlinxStateView(
            .error,
            title: LocalizedStringResource("youtarr.explore.error", table: "Plinx"),
            verbatimMessage: message,
            titleIdentifier: "youtarr.explore.error",
            actionIdentifier: "youtarr.explore.retry",
            onRetry: {
                Task { @MainActor in
                    await viewModel.reload()
                }
            }
        )
    }
}

/// A Youtarr channel card that opens the channel's page (`DiscoverRoute.youtarrChannel`), once Youtarr's permissions
/// are read.
struct YoutarrChannelLink: View {
    let channel: YoutarrChannel
    let configuration: YoutarrConfiguration
    let capabilities: YoutarrCapabilities?
    let width: CGFloat

    var body: some View {
        NavigationLink(value: capabilities.map { DiscoverRoute.youtarrChannel(channel, $0) }) {
            YoutarrChannelCard(
                channel: channel,
                configuration: configuration,
                width: width
            )
        }
        .buttonStyle(PlinkButtonStyle())
        #if os(tvOS)
        .focusEffectDisabled()
        #endif
        .accessibilityIdentifier("youtarr.explore.channel.\(channel.id)")
    }
}

/// Youtarr's key has no catalog access: nothing to show, and the help says who can fix it.
private struct YoutarrUnavailableState: View {
    var body: some View {
        PlinxStateView(
            .empty,
            title: LocalizedStringResource("youtarr.explore.unavailable", table: "Plinx"),
            message: LocalizedStringResource("youtarr.explore.unavailable.help", table: "Plinx"),
            titleIdentifier: "youtarr.explore.unavailable"
        )
        .frame(minHeight: 320)
    }
}
