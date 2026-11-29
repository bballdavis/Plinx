import SwiftUI
import PlinxCore
import PlinxUI

struct YoutarrChannelView: View {
    let channel: YoutarrChannel
    @StateObject private var viewModel: YoutarrChannelViewModel
    @State private var actionTask: Task<Void, Never>?
    @State private var requestTasks: [String: Task<Void, Never>] = [:]
    @State private var selectedVideo: YoutarrVideo?
    /// The video grid's width inside its padding, for `YoutarrCardMetrics.videoGrid`.
    @State private var videoGridWidth: CGFloat = 0
    #if !os(tvOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    #else
    private let sizeClass: UserInterfaceSizeClass? = nil
    #endif

    init(
        channel: YoutarrChannel,
        configuration: YoutarrConfiguration,
        capabilities: YoutarrCapabilities,
        safetyPolicy: SafetyPolicy
    ) {
        self.channel = channel
        _viewModel = StateObject(
            wrappedValue: YoutarrChannelViewModel(
                channel: channel,
                configuration: configuration,
                capabilities: capabilities,
                localSafetyPolicy: safetyPolicy
            )
        )
    }

    #if os(tvOS)
    @Environment(\.dismiss) private var dismiss
    #endif

    var body: some View {
        #if os(tvOS)
            // Apple TV: the page band (Back and the channel) and a Plinx search field under the shell header, never
            // the system search keyboard, which would cover the shell.
            VStack(alignment: .leading, spacing: 0) {
                PlinxTVPageContextRow(title: channel.title) {
                    Button {
                        dismiss()
                    } label: {
                        PlinxTVBackButtonLabel()
                    }
                    .buttonStyle(.plinx(.secondary, width: .fit))
                    .focusEffectDisabled()
                    .accessibilityIdentifier("youtarr.channel.back")
                }
                PlinxTVTextEntry(
                    text: $viewModel.searchText,
                    placeholder: String(localized: "youtarr.explore.searchVideos", table: "Plinx"),
                    submitKind: .search,
                    showsSurface: true,
                    onSubmit: startReload
                )
                .accessibilityIdentifier("youtarr.channel.search")
                .padding(.horizontal, PlinxPageHeaderMetrics.horizontalPadding)
                .padding(.vertical, 12)
                pageContent
            }
            .navigationBarBackButtonHidden(true)
            .toolbar(.hidden, for: .navigationBar)
            .onExitCommand { dismiss() }
        #else
            pageContent
                .navigationTitle(channel.title)
                .youtarrInlineNavigationTitle()
                .searchable(
                    text: $viewModel.searchText,
                    prompt: Text("youtarr.explore.searchVideos", tableName: "Plinx")
                )
                .onSubmit(of: .search) {
                    startReload()
                }
        #endif
    }

    private var pageContent: some View {
        Group {
            switch viewModel.phase {
            case .idle, .loading:
                PlinxLoadingStateView(
                    role: .content,
                    label: LocalizedStringResource("youtarr.explore.loadingVideos", table: "Plinx"),
                    accessibilityIdentifier: "youtarr.loading"
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .failed(let message):
                PlinxStateView(
                    .error,
                    title: LocalizedStringResource("youtarr.explore.error", table: "Plinx"),
                    verbatimMessage: message,
                    titleIdentifier: "youtarr.explore.error",
                    actionIdentifier: "youtarr.explore.retry",
                    onRetry: startReload
                )
            case .ready:
                videoGrid
            }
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
            actionTask?.cancel()
            actionTask = nil
            requestTasks.values.forEach { $0.cancel() }
            requestTasks = [:]
        }
        .accessibilityIdentifier("youtarr.explore.channelDetail")
    }

    private var videoGrid: some View {
        ScrollView {
            VStack(spacing: 14) {
                if !viewModel.isFullyIndexed {
                    Label {
                        Text("youtarr.explore.partialCatalog", tableName: "Plinx")
                    } icon: {
                        Image(systemName: "clock.arrow.circlepath")
                    }
                    .font(.facts)
                    .foregroundStyle(.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .accessibilityIdentifier("youtarr.explore.partialCatalog")
                }

                if viewModel.videos.isEmpty {
                    PlinxStateView(
                        .empty,
                        title: LocalizedStringResource("youtarr.explore.emptyVideos", table: "Plinx"),
                        message: LocalizedStringResource("youtarr.explore.emptyVideos.help", table: "Plinx"),
                        titleIdentifier: "youtarr.explore.emptyVideos"
                    )
                    .frame(minHeight: 320)
                } else {
                    let grid = YoutarrCardMetrics.videoGrid(availableWidth: videoGridWidth, sizeClass: sizeClass)
                    LazyVGrid(
                        columns: grid.columns,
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
                            .task {
                                await viewModel.loadNextPageIfNeeded(after: video)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { videoGridWidth = $0 }
                    .padding(.horizontal, 16)
                }

                if viewModel.isLoadingNextPage {
                    PlinxLoadingStateView(
                        role: .inline,
                        accessibilityLabel: LocalizedStringResource("youtarr.explore.loadingMore", table: "Plinx")
                    )
                    .frame(maxWidth: .infinity)
                    .padding()
                }
            }
            .padding(.vertical, 16)
        }
        .plinxRefreshable {
            await viewModel.reload()
        }
    }

    private func startReload() {
        actionTask?.cancel()
        actionTask = Task { @MainActor in
            await viewModel.submitSearch()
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

private extension View {
    @ViewBuilder
    func youtarrInlineNavigationTitle() -> some View {
#if os(iOS)
        navigationBarTitleDisplayMode(.inline)
#else
        self
#endif
    }

    @ViewBuilder
    func youtarrSearchable(text: Binding<String>, prompt: Text) -> some View {
#if os(iOS)
        searchable(
            text: text,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: prompt
        )
#else
        searchable(text: text, prompt: prompt)
#endif
    }
}
