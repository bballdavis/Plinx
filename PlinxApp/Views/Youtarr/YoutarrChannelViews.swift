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
    /// Apple TV: Up from Back returns to the shell header's tab.
    private let onRequestShellNavigationFocus: () -> Void

    init(
        channel: YoutarrChannel,
        configuration: YoutarrConfiguration,
        capabilities: YoutarrCapabilities,
        safetyPolicy: SafetyPolicy,
        onRequestShellNavigationFocus: @escaping () -> Void = {}
    ) {
        self.channel = channel
        self.onRequestShellNavigationFocus = onRequestShellNavigationFocus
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
    private enum FocusTarget: Hashable {
        case back
        case video(String)
    }

    @Environment(\.dismiss) private var dismiss
    @FocusState private var focusedTarget: FocusTarget?
    @State private var focusGeneration = 0
    /// The first appearance places the focus; on coming back from a video, tvOS restores it where the child left it.
    @State private var hasPlacedFocus = false
    /// The page has just appeared for the first time, so the system's own first pick follows the page's target.
    @State private var isPlacingFirstFocus = true
    /// When the first videos, arriving while Back holds the focus, may take it.
    @State private var firstFocus = PlinxTVPageFirstFocus()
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
                    .focused($focusedTarget, equals: .back)
                    .accessibilityIdentifier("youtarr.channel.back")
                    .onMoveCommand { direction in
                        guard direction == .up else { return }
                        onRequestShellNavigationFocus()
                    }
                }
                // On the content edge, as Back above and the videos below.
                PlinxTVTextEntry(
                    text: $viewModel.searchText,
                    placeholder: String(localized: "youtarr.explore.searchVideos", table: "Plinx"),
                    submitKind: .search,
                    showsSurface: true,
                    onSubmit: startReload
                )
                .accessibilityIdentifier("youtarr.channel.search")
                .padding(.vertical, PlinxTVPageMetrics.bandVerticalPadding)
                pageContent
            }
            .navigationBarBackButtonHidden(true)
            .toolbar(.hidden, for: .navigationBar)
            .onExitCommand { dismiss() }
            // When the system places the page's first focus itself (as the page is pushed), it takes the page's
            // target, not Back over the first video. Later, tvOS's own pick (after a sheet or the keyboard) stands.
            .defaultFocus($focusedTarget, isPlacingFirstFocus ? contentFocusTarget : nil)
            .task {
                guard isPlacingFirstFocus else { return }
                try? await Task.sleep(for: PlinxTVPageFirstFocus.handOffWindow)
                isPlacingFirstFocus = false
            }
            .onAppear {
                firstFocus.pageAppeared()
                guard !hasPlacedFocus else { return }
                hasPlacedFocus = true
                placeFocus()
            }
            .onChange(of: focusedTarget) { _, target in
                // The search field is UIKit's, so the focus there reads as none.
                if case .video = target {
                    firstFocus.contentFocused()
                }
            }
            .onChange(of: firstVideoID) { _, id in
                // The first videos arrived just after the page appeared, while Back held the focus it was given: the
                // first video takes it. Later videos leave Back focused (`PlinxTVPageFirstFocus`).
                guard id != nil, firstFocus.allowsHandOff(isBackFocused: focusedTarget == .back) else { return }
                placeFocus()
            }
        #else
            pageContent
                .plinxNavigationBarNeverMinimizes()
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

    #if os(tvOS)
    private var firstVideoID: String? {
        guard viewModel.phase == .ready else { return nil }
        return viewModel.videos.first?.id
    }

    /// The first video, or Back while there is none.
    private var contentFocusTarget: FocusTarget {
        firstVideoID.map(FocusTarget.video) ?? .back
    }

    /// Focuses the first video, or Back while there is none. It waits a turn so the target is in the view tree.
    private func placeFocus() {
        focusGeneration &+= 1
        let generation = focusGeneration
        Task { @MainActor in
            await Task.yield()
            guard generation == focusGeneration else { return }
            focusedTarget = contentFocusTarget
        }
    }

    /// Apple TV: the page's scroll view, on the content edge; Up from the first row reaches the search field, which
    /// spans the page.
    private var videoGrid: some View {
        PlinxTVPageScrollView {
            videoGridContent
        }
        .plinxRefreshable {
            await viewModel.reload()
        }
    }
    #else
    private var videoGrid: some View {
        ScrollView {
            videoGridContent
                .padding(.vertical, 16)
        }
        .plinxRefreshable {
            await viewModel.reload()
        }
    }
    #endif

    /// Horizontal inset of the page's content: none on Apple TV, where the page stands on the content edge.
    private var contentHorizontalPadding: CGFloat {
        #if os(tvOS)
            0
        #else
            16
        #endif
    }

    private var videoGridContent: some View {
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
                .padding(.horizontal, contentHorizontalPadding)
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
                        #if os(tvOS)
                        .focused($focusedTarget, equals: .video(video.id))
                        #endif
                        .task {
                            await viewModel.loadNextPageIfNeeded(after: video)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { videoGridWidth = $0 }
                .padding(.horizontal, contentHorizontalPadding)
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
