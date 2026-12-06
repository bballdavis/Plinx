import SwiftUI
import PlinxCore
import PlinxUI

/// Discover with Youtarr: the family's videos, and, when the profile may see Seerr (`DiscoverSeerr`), the whole
/// Discover page with its chips, Seerr rails between the Youtarr sections (`DiscoverAllContent`); its search is then the
/// Search tab, which searches Youtarr's videos too. Without Seerr it is the Youtarr page alone, with its own search.
///
/// The New Videos and Browse Channels titles open every video (`YoutarrVideosPage`) and every channel
/// (`YoutarrChannelsPage`). Under the All chip, All Videos is a rail whose title opens every video too; under the
/// Youtarr chip and on the Youtarr page alone it is the paged grid of every video.
struct YoutarrExploreView: View {
    @StateObject private var viewModel: YoutarrExploreViewModel
    @State private var chip: DiscoverChip = .all
    #if !os(tvOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    #else
    private let sizeClass: UserInterfaceSizeClass? = nil
    #endif
    private let seerr: DiscoverSeerr?
    private let onSearch: () -> Void
    @State private var actionTask: Task<Void, Never>?
    @State private var requestTasks: [String: Task<Void, Never>] = [:]
    @State private var selectedVideo: YoutarrVideo?
    @State private var quickActionVideo: YoutarrVideo?
    @AppStorage(PlinxChromeButtonSizePreference.storageKey)
    private var chromeButtonSizeRaw = PlinxChromeButtonSizePreference.defaultValue.rawValue
    private let onRequestShellNavigationFocus: () -> Void
    private let contentFocusRequest: Int
    #if os(tvOS)
    @FocusState private var isSearchFocused: Bool
    @State private var contentFocusGeneration = 0
    #endif
    /// The All videos grid's width inside its padding, for `YoutarrCardMetrics.videoGrid`.
    @State private var videoGridWidth: CGFloat = 0

    init(
        configuration: YoutarrConfiguration,
        safetyPolicy: SafetyPolicy,
        client: YoutarrClient? = nil,
        seerr: DiscoverSeerr? = nil,
        onSearch: @escaping () -> Void = {},
        onRequestShellNavigationFocus: @escaping () -> Void = {},
        contentFocusRequest: Int = 0
    ) {
        _viewModel = StateObject(
            wrappedValue: YoutarrExploreViewModel(
                configuration: configuration,
                localSafetyPolicy: safetyPolicy,
                client: client
            )
        )
        self.seerr = seerr
        self.onSearch = onSearch
        self.onRequestShellNavigationFocus = onRequestShellNavigationFocus
        self.contentFocusRequest = contentFocusRequest
    }

    var body: some View {
        ZStack {
            PlinxAmbientBackground()
                .accessibilityIdentifier("youtarr.explore.screen")

            VStack(spacing: 0) {
                if let seerr {
                    DiscoverPageTop(
                        chips: DiscoverChip.available(hasSeerr: true, hasYoutarr: true),
                        chip: $chip,
                        onSearch: onSearch,
                        onRequestShellNavigationFocus: onRequestShellNavigationFocus,
                        contentFocusRequest: contentFocusRequest
                    )
                    discoverContent(seerr)
                } else {
                    exploreHeader
                    youtarrContent
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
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
        .confirmationDialog(
            quickActionVideo?.title ?? "",
            isPresented: Binding(
                get: { quickActionVideo != nil },
                set: { if !$0 { quickActionVideo = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let video = quickActionVideo {
                Button("More Info") {
                    selectedVideo = video
                    quickActionVideo = nil
                }
                quickActionRequestButton(for: video)
                Button("Cancel", role: .cancel) {
                    quickActionVideo = nil
                }
            }
        }
        .task {
            await viewModel.activate()
        }
        .onDisappear {
            viewModel.deactivate()
            actionTask?.cancel()
            actionTask = nil
            requestTasks.values.forEach { $0.cancel() }
            requestTasks = [:]
        }
        #if os(tvOS)
        .onChange(of: contentFocusRequest) { _, _ in
            // With Seerr, the chips take the focus (`DiscoverChipBar`).
            guard seerr == nil else { return }
            contentFocusGeneration &+= 1
            let generation = contentFocusGeneration
            isSearchFocused = false
            Task { @MainActor in
                await Task.yield()
                guard generation == contentFocusGeneration else { return }
                isSearchFocused = true
            }
        }
        #endif
    }

    private var exploreHeader: some View {
        #if os(tvOS)
            // The shell header already names the page (Discover); the field and My asks share one row, so Right
            // from the field reaches My asks.
            HStack(spacing: 20) {
                searchField
                myAsksButton
            }
            // The field starts on the content edge and My asks ends on it.
            .discoverContentInsets()
            .padding(.top, PlinxTVShellMetrics.contentClearance + 8)
            .padding(.bottom, 8)
        #else
            VStack(spacing: 0) {
                PlinxPageHeader {
                    PlinxPageTitle(Text("discover.title", tableName: "Plinx"), role: .tab)
                } trailing: {
                    myAsksButton
                }

                searchField
                    .padding(.horizontal, LayoutMetrics.pageMargin)
                    .padding(.bottom, 8)
            }
        #endif
    }

    @ViewBuilder
    private var myAsksButton: some View {
        if let capabilities = viewModel.capabilities,
           YoutarrRequestCapabilityPolicy.canRead(capabilities) {
            NavigationLink(value: DiscoverRoute.asks) {
                PlinxChromeIconLabel(
                    systemImage: "tray.full",
                    sizePreference: chromeButtonSize
                )
            }
            #if os(tvOS)
            .plinxTVFocusButton(style: .tvButton(cornerRadius: chromeButtonSize.cornerRadius))
            #else
            .buttonStyle(.plain)
            #endif
            .accessibilityLabel(Text("requests.myAsks.title", tableName: "Plinx"))
            .accessibilityHint(Text("accessibility.chromeButton.hint", tableName: "Plinx"))
            .accessibilityIdentifier("youtarr.explore.myRequests")
        }
    }

    /// Searches the Youtarr videos and channels, on the Youtarr page alone. With Seerr, the Discover header's search
    /// button opens the Search tab instead (docs/product/seerr-discover.md, "Unified search").
    private var searchField: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.rowTitle)
                .foregroundStyle(.selectionAccent)

            #if os(tvOS)
            // The Plinx entry control: SwiftUI's tvOS `TextField` paints a white editing plate.
            PlinxTVTextEntry(
                text: $viewModel.searchText,
                placeholder: String(localized: "youtarr.explore.searchVideos", table: "Plinx"),
                submitKind: .search,
                onSubmit: startReload
            )
            .focused($isSearchFocused)
            #else
            TextField(
                text: $viewModel.searchText,
                prompt: Text("youtarr.explore.searchVideos", tableName: "Plinx")
            ) {
                EmptyView()
            }
            .submitLabel(.search)
            .onSubmit(startReload)
            #endif

            if !viewModel.searchText.isEmpty {
                Button {
                    viewModel.searchText = ""
                    startReload()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.textSecondary)
                        #if os(tvOS)
                        .padding(10)
                        #endif
                }
                #if os(tvOS)
                .plinxTVFocusButton(style: .tvButton(cornerRadius: Radius.compact))
                // Clear of the entry's frame, so Right from the field finds it.
                .padding(.leading, 12)
                #else
                .buttonStyle(.plain)
                #endif
                .accessibilityLabel(Text("common.actions.clear", tableName: "Plinx"))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .plinxGlass(.chrome(), in: RoundedRectangle(cornerRadius: Radius.compact, style: .continuous))
        #if os(tvOS)
        .plinxFocusSurface(
            isSelected: false,
            isFocused: isSearchFocused,
            style: PlinxFocusSurfaceStyle(cornerRadius: Radius.compact)
        )
        .onMoveCommand { direction in
            guard direction == .up else { return }
            contentFocusGeneration &+= 1
            onRequestShellNavigationFocus()
        }
        #endif
    }

    private var chromeButtonSize: PlinxChromeButtonSizePreference {
        PlinxChromeButtonSizePreference(rawValue: chromeButtonSizeRaw) ?? .defaultValue
    }

    /// The Youtarr page alone: loading, unavailable and error states, or its sections.
    @ViewBuilder
    private var youtarrContent: some View {
        switch viewModel.phase {
        case .idle, .loading:
            PlinxLoadingStateView(
                role: .content,
                label: LocalizedStringResource("youtarr.explore.loading", table: "Plinx"),
                accessibilityIdentifier: "youtarr.loading"
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .unavailable:
            // The key has no catalog access: nothing to show, and the help says who can fix it.
            PlinxStateView(
                .empty,
                title: LocalizedStringResource("youtarr.explore.unavailable", table: "Plinx"),
                message: LocalizedStringResource("youtarr.explore.unavailable.help", table: "Plinx"),
                titleIdentifier: "youtarr.explore.unavailable"
            )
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
            exploreContent
        }
    }

    private var exploreContent: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 28) {
                if featuredVideos.isEmpty {
                    catalogState
                } else {
                    newVideosSection
                }
                channelsSection
                allVideosSection
                loadingMoreSection
            }
            .padding(.vertical, 16)
        }
        .plinxRefreshable {
            await viewModel.reload()
        }
    }

    /// The Discover page with Seerr: the chip's content.
    @ViewBuilder
    private func discoverContent(_ seerr: DiscoverSeerr) -> some View {
        switch chip {
        case .all:
            ScrollView {
                DiscoverAllContent(
                    seerr: seerr,
                    newVideos: { expectedNewVideos },
                    channels: { expectedChannels },
                    allVideos: { expectedAllVideosRail }
                )
                .discoverSectionsSettle(viewModel.isLoadingCatalog)
                .padding(.vertical, 16)
            }
            .plinxRefreshable {
                async let videos: Void = viewModel.reload()
                async let titles: Void = seerr.reload()
                _ = await (videos, titles)
            }
        case .movies, .shows:
            ScrollView {
                SeerrKindContent(seerr: seerr, kind: chip.seerrKind ?? .movie)
                    .padding(.vertical, 16)
            }
            .plinxRefreshable {
                await seerr.reload()
            }
        case .videos:
            youtarrContent
        }
    }

    private var isYoutarrReady: Bool {
        viewModel.phase == .ready
    }

    // MARK: - Youtarr sections under All

    // While the catalog first reads, each Youtarr section under All holds its place with a placeholder rail
    // (`DiscoverExpectedSection`); once it has read, a section without videos or channels is dropped. An unavailable
    // or failed catalog drops them all, as before.

    private var expectedNewVideos: some View {
        DiscoverExpectedSection(
            presence: DiscoverSectionPresence(
                hasContent: isYoutarrReady && !featuredVideos.isEmpty,
                isLoading: viewModel.isLoadingCatalog
            ),
            placeholder: DiscoverRailPlaceholder(
                titleKey: "youtarr.explore.newToExplore",
                shape: .landscape,
                cardWidth: YoutarrCardMetrics.videoWidth(featured: true, sizeClass: sizeClass),
                spacing: YoutarrCardMetrics.spacing,
                labels: .youtarrVideo
            ),
            placeholderIdentifier: "youtarr.explore.newVideos.loading"
        ) {
            newVideosSection
        }
    }

    /// Browse Channels, or the channels' error with Retry when only they failed.
    private var expectedChannels: some View {
        let width = YoutarrCardMetrics.channelWidth(sizeClass: sizeClass)
        return DiscoverExpectedSection(
            presence: DiscoverSectionPresence(hasContent: isYoutarrReady, isLoading: viewModel.isLoadingCatalog),
            placeholder: DiscoverRailPlaceholder(
                titleKey: "youtarr.explore.browseChannels",
                shape: .poster,
                cardWidth: width,
                artworkHeight: width,
                spacing: YoutarrCardMetrics.spacing,
                labels: .youtarrChannel
            ),
            placeholderIdentifier: "youtarr.explore.channels.loading"
        ) {
            channelsSection
        }
    }

    private var expectedAllVideosRail: some View {
        DiscoverExpectedSection(
            presence: DiscoverSectionPresence(
                hasContent: isYoutarrReady && !remainingVideos.isEmpty,
                isLoading: viewModel.isLoadingCatalog
            ),
            placeholder: DiscoverRailPlaceholder(
                titleKey: "youtarr.explore.allVideos",
                shape: .landscape,
                cardWidth: YoutarrCardMetrics.videoWidth(featured: false, sizeClass: sizeClass),
                spacing: YoutarrCardMetrics.spacing,
                labels: .youtarrVideo
            ),
            placeholderIdentifier: "youtarr.explore.allVideos.loading"
        ) {
            allVideosRail
        }
    }

    @ViewBuilder
    private var newVideosSection: some View {
        if !featuredVideos.isEmpty {
            videoRail(
                titleKey: "youtarr.explore.newToExplore",
                videos: featuredVideos,
                featured: true,
                seeAllIdentifier: "youtarr.explore.newVideos.seeAll"
            )
        }
    }

    /// All Videos under the All chip: a rail of the videos after New Videos, whose title opens every video.
    @ViewBuilder
    private var allVideosRail: some View {
        if !remainingVideos.isEmpty {
            videoRail(
                titleKey: "youtarr.explore.allVideos",
                videos: Array(remainingVideos.prefix(Self.allVideosRailCount)),
                featured: false,
                seeAllIdentifier: "youtarr.explore.allVideos.seeAll"
            )
        }
    }

    /// A rail of videos whose title opens the page of every video (`DiscoverRoute.youtarrVideos`).
    private func videoRail(
        titleKey: String,
        videos: [YoutarrVideo],
        featured: Bool,
        seeAllIdentifier: String
    ) -> some View {
        let width = YoutarrCardMetrics.videoWidth(featured: featured, sizeClass: sizeClass)
        return VStack(alignment: .leading, spacing: 12) {
            DiscoverSectionHeader(
                titleKey: titleKey,
                seeAll: .route(.youtarrVideos),
                seeAllIdentifier: seeAllIdentifier
            )
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: YoutarrCardMetrics.spacing) {
                    ForEach(videos) { video in
                        videoCard(video, width: width)
                            .task {
                                // A rail that holds the last video read so far reads the next page, as before.
                                await viewModel.loadMoreVideosIfNeeded(after: video)
                            }
                    }
                    #if os(tvOS)
                        DiscoverSeeAllCard(
                            seeAll: .route(.youtarrVideos),
                            rowTitleKey: titleKey,
                            accessibilityIdentifier: seeAllIdentifier,
                            artworkSize: PlinxSeeAllCard.artworkSize(shape: .landscape, width: width)
                        )
                    #endif
                }
                .discoverContentInsets()
                .padding(.vertical, PlinxCardMetrics.focusHalo)
            }
            .scrollClipDisabled()
            #if os(tvOS)
            .focusSection()
            #endif
        }
    }

    @ViewBuilder
    private var channelsSection: some View {
        if !viewModel.channels.isEmpty {
            let width = YoutarrCardMetrics.channelWidth(sizeClass: sizeClass)
            VStack(alignment: .leading, spacing: 12) {
                DiscoverSectionHeader(
                    titleKey: "youtarr.explore.browseChannels",
                    seeAll: .route(.youtarrChannels),
                    seeAllIdentifier: "youtarr.explore.channels.seeAll"
                )
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: YoutarrCardMetrics.spacing) {
                        ForEach(viewModel.channels) { channel in
                            YoutarrChannelLink(
                                channel: channel,
                                configuration: viewModel.configuration,
                                capabilities: viewModel.capabilities,
                                width: width
                            )
                        }
                        #if os(tvOS)
                            DiscoverSeeAllCard(
                                seeAll: .route(.youtarrChannels),
                                rowTitleKey: "youtarr.explore.browseChannels",
                                accessibilityIdentifier: "youtarr.explore.channels.seeAll",
                                artworkSize: PlinxSeeAllCard.artworkSize(shape: .poster, width: width, artworkHeight: width)
                            )
                        #endif
                    }
                    .discoverContentInsets()
                    .padding(.vertical, PlinxCardMetrics.focusHalo)
                }
                .scrollClipDisabled()
                #if os(tvOS)
                .focusSection()
                #endif
            }
        } else if let message = viewModel.channelsErrorMessage {
            sectionError(message, retry: startReload)
        }
    }

    @ViewBuilder
    private var allVideosSection: some View {
        if !remainingVideos.isEmpty {
            let grid = YoutarrCardMetrics.videoGrid(availableWidth: videoGridWidth, sizeClass: sizeClass)
            VStack(alignment: .leading, spacing: 12) {
                DiscoverSectionHeader(titleKey: "youtarr.explore.allVideos")
                LazyVGrid(
                    columns: grid.columns,
                    alignment: .leading,
                    spacing: YoutarrCardMetrics.spacing + PlinxCardMetrics.focusHalo
                ) {
                    ForEach(remainingVideos) { video in
                        videoCard(video, width: grid.cardWidth)
                            .task {
                                await viewModel.loadMoreVideosIfNeeded(after: video)
                            }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { videoGridWidth = $0 }
                .discoverContentInsets()
                #if os(tvOS)
                .focusSection()
                #endif
            }
        }
    }

    @ViewBuilder
    private var loadingMoreSection: some View {
        if viewModel.isLoadingMoreVideos {
            PlinxLoadingStateView(
                role: .inline,
                accessibilityLabel: LocalizedStringResource("youtarr.explore.loadingMore", table: "Plinx")
            )
            .frame(maxWidth: .infinity)
            .padding()
        }
    }

    private func startReload() {
        actionTask?.cancel()
        actionTask = Task { @MainActor in
            await viewModel.submitSearch()
        }
    }

    @ViewBuilder
    private var catalogState: some View {
        if let message = viewModel.catalogErrorMessage {
            sectionError(message, retry: startReload)
        } else {
            let emptyPresentation = emptyPresentation(for: viewModel.emptyReason)
            PlinxStateView(
                .empty,
                title: LocalizedStringResource(String.LocalizationValue(emptyPresentation.titleKey), table: "Plinx"),
                message: LocalizedStringResource(String.LocalizationValue(emptyPresentation.messageKey), table: "Plinx"),
                titleIdentifier: emptyPresentation.accessibilityIdentifier
            )
            .frame(minHeight: viewModel.channels.isEmpty ? 360 : 240)
        }
    }

    private func emptyPresentation(for reason: YoutarrExploreViewModel.EmptyReason) -> (
        systemImage: String,
        titleKey: String,
        messageKey: String,
        accessibilityIdentifier: String
    ) {
        switch reason {
        case .noApprovedChannels:
            ("person.crop.circle.badge.exclamationmark", "youtarr.explore.noApprovedChannels", "youtarr.explore.noApprovedChannels.help", "youtarr.explore.empty.noApprovedChannels")
        case .noRequestableVideos:
            ("play.slash", "youtarr.explore.emptyVideos", "youtarr.explore.emptyVideos.help", "youtarr.explore.empty.noRequestableVideos")
        case .search:
            ("magnifyingglass", "youtarr.explore.searchEmpty", "youtarr.explore.searchEmpty.help", "youtarr.explore.empty.search")
        case .safetyPolicy:
            ("checkmark.shield", "youtarr.explore.filteredVideos", "youtarr.explore.filteredVideos.help", "youtarr.explore.empty.safetyPolicy")
        }
    }

    private func sectionError(_ message: String, retry: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(message, systemImage: "wifi.exclamationmark")
                .font(.facts)
                .foregroundStyle(.textSecondary)
            Button(action: retry) {
                Text("youtarr.explore.retry", tableName: "Plinx")
            }
            .buttonStyle(.plinx(.secondary, width: .fit))
            .controlSize(.small)
        }
        .discoverContentInsets()
    }

    private var featuredVideos: [YoutarrVideo] {
        Array(viewModel.videos.prefix(10))
    }

    private var remainingVideos: [YoutarrVideo] {
        Array(viewModel.videos.dropFirst(10))
    }

    /// Videos in the All Videos rail under the All chip; its title opens the rest.
    private static let allVideosRailCount = 20

    private func videoCard(_ video: YoutarrVideo, width: CGFloat) -> some View {
        YoutarrVideoCard(
            video: video,
            configuration: viewModel.configuration,
            width: width,
            requestState: viewModel.requestState(for: video),
            selectionAction: {
                selectedVideo = video
            },
            longPressAction: {
                quickActionVideo = video
            }
        )
    }

    private func startRequest(_ video: YoutarrVideo) {
        guard requestTasks[video.youtubeId] == nil else { return }
        requestTasks[video.youtubeId] = Task { @MainActor in
            await viewModel.requestVideo(video)
            requestTasks[video.youtubeId] = nil
        }
    }

    @ViewBuilder
    private func quickActionRequestButton(for video: YoutarrVideo) -> some View {
        switch viewModel.requestState(for: video) {
        case .eligible:
            Button("Request") { startRequest(video) }
        case .failed:
            Button("Retry Request") { startRequest(video) }
        case .submitting:
            Button("Requesting…") {}
                .disabled(true)
        case .requested:
            Button("Requested") {}
                .disabled(true)
        case .downloaded:
            Button("Already Downloaded") {}
                .disabled(true)
        case .unavailable:
            Button("Request Unavailable") {}
                .disabled(true)
        }
    }
}
