import Observation
import PlinxCore
import PlinxUI
import SwiftUI

/// Plinx media detail page.
///
/// The shared `MediaDetailViewModel` loads everything through the screen's
/// `MediaServices`, which `SafeMediaServices` already filters fail-closed
/// (blocked titles throw, seasons, episodes, cast filmography, extras and
/// related hubs are filtered, management is denied while the parental gate is
/// locked). This view adds one last check of its own: the title it was opened
/// with must still pass `ContentSafetyGate`, so a card built under an older,
/// looser policy never shows its artwork or summary.
struct PlinxMediaDetailView: View {
    @EnvironmentObject private var coordinator: MainCoordinator
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: MediaDetailViewModel

    private let onPlay: (String, MediaKind) -> Void
    private let onPlayFromStart: (String, MediaKind) -> Void
    private let onShuffle: (String, MediaKind) -> Void
    private let onSelectRelated: (MediaDisplayItem) -> Void
    private let onSelectParentSeries: (PlayableMediaItem) -> Void
    private let onSelectPerson: ((Person) -> Void)?
    private let onRequestShellNavigationFocus: () -> Void
    private let contentFocusRequest: Int

    /// - Parameters:
    ///   - onPlayFromStart: Starts the title from the beginning. Defaults to `onPlay`.
    ///   - onSelectPerson: Opens a cast member's page. Defaults to the person route on the title's server.
    init(
        viewModel: MediaDetailViewModel,
        onPlay: @escaping (String, MediaKind) -> Void,
        onPlayFromStart: ((String, MediaKind) -> Void)? = nil,
        onShuffle: @escaping (String, MediaKind) -> Void,
        onSelectRelated: @escaping (MediaDisplayItem) -> Void,
        onSelectParentSeries: @escaping (PlayableMediaItem) -> Void = { _ in },
        onSelectPerson: ((Person) -> Void)? = nil,
        onRequestShellNavigationFocus: @escaping () -> Void = {},
        contentFocusRequest: Int = 0
    ) {
        _viewModel = State(initialValue: viewModel)
        self.onPlay = onPlay
        self.onPlayFromStart = onPlayFromStart ?? onPlay
        self.onShuffle = onShuffle
        self.onSelectRelated = onSelectRelated
        self.onSelectParentSeries = onSelectParentSeries
        self.onSelectPerson = onSelectPerson
        self.onRequestShellNavigationFocus = onRequestShellNavigationFocus
        self.contentFocusRequest = contentFocusRequest
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if isBlocked {
                blockedView
            } else {
                #if os(tvOS)
                PlinxMediaDetailTVView(
                    viewModel: viewModel,
                    onPlay: onPlay,
                    onPlayFromStart: onPlayFromStart,
                    onSelectMedia: onSelectRelated,
                    onSelectPerson: selectPerson,
                    onDismiss: { dismiss() },
                    onRequestShellNavigationFocus: onRequestShellNavigationFocus,
                    contentFocusRequest: contentFocusRequest
                )
                #else
                MediaDetailView(
                    viewModel: viewModel,
                    onPlay: onPlay,
                    onPlayFromStart: onPlayFromStart,
                    onShuffle: onShuffle,
                    onSelectMedia: onSelectRelated,
                    onSelectParentSeries: onSelectParentSeries,
                    onSelectPerson: selectPerson
                )
                #endif
            }
        }
        #if !os(tvOS)
            .safeAreaInset(edge: .top, spacing: 0) {
                detailHeader
            }
        #endif
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityIdentifier("media.detail.screen")
        .onChange(of: contentPolicyRevision) { _, _ in
            // Content loaded under the previous policy is dropped, not merged.
            guard !isBlocked else { return }
            Task { await viewModel.loadDetails() }
        }
    }

    // MARK: - Safety

    private var contentPolicyRevision: Int {
        ContentSafetyGate.shared.revision
    }

    /// Fails closed: a title the current policy rejects, or any title other
    /// than the curated one during App Store capture, shows the blocked page.
    private var isBlocked: Bool {
        let gate = ContentSafetyGate.shared
        // Read so the page re-evaluates when the parent changes the policy.
        _ = gate.revision
        return !gate.isAllowed(viewModel.media.mediaItem)
            || !ReleaseScreenshotCaptureMode.allowsDetail(ratingKey: viewModel.media.id)
    }

    private func selectPerson(_ person: Person) {
        if let onSelectPerson {
            onSelectPerson(person)
        } else {
            coordinator.showPersonDetail(person, server: viewModel.server)
        }
    }

    // MARK: - Plinx back-button chrome

    private var detailHeader: some View {
        PlinxPageHeader {
            PlinxChromeButton(systemImage: "chevron.left") {
                dismiss()
            }
            .accessibilityIdentifier("media.detail.back")
        }
    }

    // MARK: - Blocked

    private var blockedView: some View {
        VStack(spacing: 24) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: IconSize.notice, weight: .bold))
                .foregroundStyle(.warning)
            Text("media.unavailable.title", tableName: "Plinx")
                .font(.title2.bold())
                .foregroundStyle(.textPrimary)
            Text("media.unavailable.description", tableName: "Plinx")
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundStyle(.textSecondary)
                .frame(maxWidth: 280)
            #if os(tvOS)
            Button {
                dismiss()
            } label: {
                PlinxTVBackButtonLabel()
            }
            .buttonStyle(.plinx(.secondary, width: .fit))
            .focusEffectDisabled()
            #endif
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        #if os(tvOS)
        .onExitCommand { dismiss() }
        #endif
    }
}

#if os(tvOS)
/// Plinx-owned tvOS presentation for media detail.
///
/// The shared `MediaDetailViewModel` owns loading, playback targets and
/// watch state; this shell supplies the television reading order, focus
/// behavior and backdrop treatment. It offers no Manage menu, playlist editing
/// or track pickers: those are parent tools. Kids see the title and the same
/// facts line as iPhone and iPad, then Play, then the same row of actions
/// (Restart, Watched, Favorite and File Info; Apple TV has no downloads).
/// SharePlay appears only when a parent-facing surface sets
/// `sharePlayPresentationPolicy` to `.enabled`.
///
/// Focus: the page opens on Play (on Back until a series has resolved the
/// episode Play starts, then on Play), and a Down from the shell and the
/// closing of a player Play opened land there too. Up from Play reaches Back,
/// Up from Back the shell; Menu goes back.
private struct PlinxMediaDetailTVView: View {
    @EnvironmentObject private var coordinator: MainCoordinator
    @Environment(MediaServices.self) private var mediaServices
    @Environment(SettingsManager.self) private var settingsManager
    @Environment(SharePlayCoordinator.self) private var sharePlayCoordinator
    @Environment(\.sharePlayPresentationPolicy) private var sharePlayPresentationPolicy
    @Environment(\.scenePhase) private var scenePhase

    @State private var viewModel: MediaDetailViewModel
    @State private var focusedMedia: MediaItem?
    @State private var hasHandledInitialEpisodePosition = false
    @State private var hasUserSelectedSeason = false
    @State private var isSummaryExpanded = false
    @State private var shownSummaryHeight: CGFloat = 0
    @State private var fullSummaryHeight: CGFloat = 0
    @State private var isShowingFileInfo = false
    /// Whether Play takes the focus from Back once it can be pressed: a series' Play waits for its episode when the
    /// page opens, again while the page reloads after Play's own playback, and while a reload disables a focused Play.
    /// Any move of the child's from Back or Play ends the wait.
    @State private var isPlayFocusPending = true
    /// When the wait began: Play takes the focus only within `PlinxTVPageFirstFocus.handOffWindow` of it, as a pushed
    /// page's first item does, so a Play that becomes pressable late never takes the focus from a child already
    /// pressing Back.
    @State private var playFirstFocus = PlinxTVPageFirstFocus()
    /// Whether focus was on Play when the player opened, so it returns there when the player closes.
    @State private var playerOpenedFromPlay = false
    @FocusState private var focusedTarget: FocusTarget?

    private enum FocusTarget: Hashable {
        case back
        case play
    }

    private let onPlay: (String, MediaKind) -> Void
    private let onPlayFromStart: (String, MediaKind) -> Void
    private let onSelectMedia: (MediaDisplayItem) -> Void
    private let onSelectPerson: (Person) -> Void
    private let onDismiss: () -> Void
    private let onRequestShellNavigationFocus: () -> Void
    private let contentFocusRequest: Int

    init(
        viewModel: MediaDetailViewModel,
        onPlay: @escaping (String, MediaKind) -> Void,
        onPlayFromStart: @escaping (String, MediaKind) -> Void,
        onSelectMedia: @escaping (MediaDisplayItem) -> Void,
        onSelectPerson: @escaping (Person) -> Void,
        onDismiss: @escaping () -> Void,
        onRequestShellNavigationFocus: @escaping () -> Void,
        contentFocusRequest: Int
    ) {
        _viewModel = State(initialValue: viewModel)
        self.onPlay = onPlay
        self.onPlayFromStart = onPlayFromStart
        self.onSelectMedia = onSelectMedia
        self.onSelectPerson = onSelectPerson
        self.onDismiss = onDismiss
        self.onRequestShellNavigationFocus = onRequestShellNavigationFocus
        self.contentFocusRequest = contentFocusRequest
    }

    private var spoilerProtection: SpoilerProtectionLevel {
        settingsManager.interface.spoilerProtection
    }

    var body: some View {
        @Bindable var bindableViewModel = viewModel

        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                PlinxTVTitlePageBackdrop {
                    MediaBackdropGradient(colors: bindableViewModel.backdropGradient)

                    TvPinnedHeroBackdrop(
                        media: focusedMedia ?? bindableViewModel.media.mediaItem,
                        bottomFadeStartLocation: PlinxTVTitlePageMetrics.artworkBottomFadeStartLocation,
                        fillsBase: false
                    )
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: PlinxTVTitlePageMetrics.sectionSpacing) {
                        backButton

                        detailOverview
                            .frame(width: PlinxTVTitlePageMetrics.columnWidth(in: proxy.size.width), alignment: .leading)

                        // The rows take the page's whole width, as the Discover title page's are: the season chips,
                        // episodes and rails run from the content edge on past the trailing one.
                        detailRows
                    }
                    .padding(.top, PlinxTVTitlePageMetrics.topPadding)
                    .padding(.bottom, PlinxTVTitlePageMetrics.bottomPadding)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                // The page stands on the safe area's leading edge, the Apple TV content edge, with no inset of its own:
                // focus rings and focused cards reach past it, and rails run on past the trailing edge.
                .scrollClipDisabled()
                .plinxTVScrollsBelowShell()
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                Color.clear
                    .frame(height: PlinxTVTitlePageMetrics.shellClearance)
                    .accessibilityHidden(true)
            }
        }
        .task {
            await bindableViewModel.loadDetailsIfNeeded()
        }
        .defaultFocus($focusedTarget, isPlayAvailable ? .play : .back)
        .onChange(of: coordinator.isPresentingPlayer) { _, isPresenting in
            guard !isPresenting else {
                playerOpenedFromPlay = focusedTarget == .play
                return
            }
            // The reload below may disable a series' Play until its next episode is found again; focus comes back to
            // Play then, if that is within the hand-off window.
            if playerOpenedFromPlay {
                isPlayFocusPending = true
                playFirstFocus.pageAppeared()
                playerOpenedFromPlay = false
            }
            hasHandledInitialEpisodePosition = false
            hasUserSelectedSeason = false
            Task { await bindableViewModel.reloadAfterPlayback() }
        }
        .onChange(of: mediaServices.mediaRevision) { _, _ in
            guard !bindableViewModel.wasDeleted else {
                onDismiss()
                return
            }
            let changedMediaID = mediaServices.lastChangedMediaID
            Task { await bindableViewModel.refreshAfterMediaChange(itemID: changedMediaID) }
        }
        .onChange(of: scenePhase) { _, newValue in
            guard newValue == .active else { return }
            Task { await bindableViewModel.refreshIfNeeded() }
        }
        .onAppear {
            if focusedMedia == nil {
                focusedMedia = bindableViewModel.media.mediaItem
            }
            placePrimaryFocus()
            Task { await bindableViewModel.refreshIfNeeded() }
        }
        .onChange(of: isPlayAvailable) { _, isAvailable in
            guard isAvailable else {
                // A reload disables a focused Play while it resolves the series' episode again; Play takes the focus
                // back once it can, if that is within the hand-off window.
                if focusedTarget == .play {
                    isPlayFocusPending = true
                    playFirstFocus.pageAppeared()
                }
                return
            }
            // A series resolves the episode Play starts after the page opens. Play then takes the focus from Back,
            // unless the child has already moved somewhere else, or the wait began more than a moment ago.
            guard isPlayFocusPending, playFirstFocus.allowsHandOff(isBackFocused: focusedTarget == .back) else { return }
            focusedTarget = .play
        }
        .onChange(of: focusedTarget) { previous, target in
            switch target {
            case .play:
                isPlayFocusPending = false
            case .back:
                // Focus that enters the page from outside (its first placement, a Down from the shell, a closed
                // player) lands on Back, the control nearest the header; Play takes it whenever it can be pressed.
                // A move up from Play to Back is the child's own and stays.
                if previous == nil, isPlayAvailable {
                    focusedTarget = .play
                }
            case nil:
                break
            }
        }
        .onChange(of: bindableViewModel.media) { oldValue, newValue in
            if focusedMedia == nil || focusedMedia?.id == oldValue.id {
                focusedMedia = newValue.mediaItem
            }
        }
        .onChange(of: contentFocusRequest) { _, _ in
            // Returning from shell chrome always restores a clear, predictable
            // first focus target instead of leaving focus in an offscreen row.
            focusedTarget = nil
            Task { @MainActor in
                await Task.yield()
                placePrimaryFocus()
            }
        }
        .onExitCommand(perform: onDismiss)
        .themeMusic(for: bindableViewModel.media.mediaItem)
        .toolbar(.hidden, for: .tabBar)
        .sheet(isPresented: $isShowingFileInfo) {
            MediaFileInfoView(viewModel: bindableViewModel)
        }
        .alert(
            "sharePlay.error.title",
            isPresented: Binding(
                get: { sharePlayCoordinator.errorMessage != nil },
                set: { if !$0 { sharePlayCoordinator.errorMessage = nil } }
            )
        ) {
            Button("common.actions.done") {
                sharePlayCoordinator.errorMessage = nil
            }
        } message: {
            Text(sharePlayCoordinator.errorMessage ?? "")
        }
    }

    /// The labeled Back of every pushed Apple TV page, on the content edge under the shell's band.
    private var backButton: some View {
        Button(action: onDismiss) {
            PlinxTVBackButtonLabel()
        }
        .buttonStyle(.plinx(.secondary, width: .fit))
        .focusEffectDisabled()
        .focused($focusedTarget, equals: .back)
        .accessibilityIdentifier("media.detail.back")
        .onMoveCommand { direction in
            // The child moves on from Back: a series' Play no longer takes the focus when its episode arrives.
            isPlayFocusPending = false
            guard direction == .up else { return }
            onRequestShellNavigationFocus()
        }
    }

    private var detailOverview: some View {
        VStack(alignment: .leading, spacing: PlinxTVTitlePageMetrics.columnSpacing) {
            titleSection
            actionStack

            if let tagline = viewModel.media.tagline, !tagline.isEmpty {
                Text(tagline)
                    .font(.rowTitle)
                    .foregroundStyle(.textPrimary)
            }

            summarySection

            detailStatus
        }
    }

    /// The logo or name, an episode's or season's own title under its series' name, then the facts line and the
    /// ratings, as on iPhone and iPad (`DetailHeroTitle`).
    private var titleSection: some View {
        let heading = viewModel.titleHeading(spoilerProtection: spoilerProtection)
        return VStack(alignment: .leading, spacing: 12) {
            // The series logo stands in for its seasons and episodes, which have none of their own.
            TitleLogoView(
                media: viewModel.media.mediaItem,
                title: heading.title,
                logoPath: viewModel.media.mediaItem.preferredLogoPath
                    ?? viewModel.parentSeries?.mediaItem.logoPath,
                maxSize: PlinxTVDetailMetrics.logoMaxSize,
                alignment: .bottomLeading
            )
            .frame(maxWidth: PlinxTVDetailMetrics.logoMaxSize.width, alignment: .leading)

            if let subtitle = heading.subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.rowTitle)
                    .foregroundStyle(.textPrimary)
                    .lineLimit(2)
            }

            MediaFactsLine(facts: viewModel.titleFacts, badges: viewModel.titleBadges)

            ratingsSection
        }
    }

    @ViewBuilder
    private var summarySection: some View {
        if viewModel.media.mediaItem.shouldHideSpoilerSummary(at: spoilerProtection) {
            Label("media.spoilerProtection.summaryHidden", systemImage: "eye.slash")
                .font(.bodyText)
                .foregroundStyle(.textSecondary)
        } else if let summary = viewModel.media.summary, !summary.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(summary)
                    .font(.bodyText)
                    .foregroundStyle(.textSupporting)
                    .multilineTextAlignment(.leading)
                    .lineLimit(isSummaryExpanded ? nil : Self.summaryLineLimit)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { shownSummaryHeight = $0 }
                    .background(alignment: .topLeading) {
                        // The whole summary at the same width, measured unseen: Read more appears only when the
                        // four lines cut it short.
                        Text(summary)
                            .font(.bodyText)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .hidden()
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { fullSummaryHeight = $0 }
                            .accessibilityHidden(true)
                    }

                if isSummaryExpanded || fullSummaryHeight > shownSummaryHeight + 1 {
                    Button {
                        isSummaryExpanded.toggle()
                    } label: {
                        Label {
                            Text(isSummaryExpanded ? "common.actions.showLess" : "common.actions.readMore")
                        } icon: {
                            Image(systemName: isSummaryExpanded ? "chevron.up" : "chevron.down")
                        }
                        .font(.secondaryButtonLabel)
                    }
                    .buttonStyle(.plinx(.secondary, width: .fit))
                    .controlSize(.small)
                    .focusEffectDisabled()
                    .accessibilityIdentifier("media.detail.summary-disclosure")
                }
            }
        }
    }

    private static let summaryLineLimit = 4

    @ViewBuilder
    private var ratingsSection: some View {
        if !viewModel.media.ratings.isEmpty {
            HStack(spacing: 16) {
                ForEach(viewModel.media.ratings.indices, id: \.self) { index in
                    MediaRatingLabel(rating: viewModel.media.ratings[index], iconHeight: 22)
                        .font(.facts)
                        .foregroundStyle(.textPrimary)
                }
            }
        }
    }

    @ViewBuilder
    private var detailStatus: some View {
        if let errorMessage = viewModel.errorMessage {
            Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                .font(.facts)
                .foregroundStyle(.destructive)
        }

        if let watchActionErrorMessage = viewModel.watchActionErrorMessage {
            Label(watchActionErrorMessage, systemImage: "exclamationmark.octagon.fill")
                .font(.facts)
                .foregroundStyle(.destructive)
        }

        if let favoriteActionErrorMessage = viewModel.favoriteActionErrorMessage {
            Label(favoriteActionErrorMessage, systemImage: "exclamationmark.octagon.fill")
                .font(.facts)
                .foregroundStyle(.destructive)
        }

        if viewModel.isLoading {
            ProgressView("media.detail.updating")
                .font(.facts)
                .tint(.textPrimary)
        }
    }

    @ViewBuilder
    private var detailRows: some View {
        VStack(alignment: .leading, spacing: 32) {
            if viewModel.media.type == .show {
                seasonsSection
            }

            CastSection(viewModel: viewModel, onSelectPerson: onSelectPerson)
            ExtrasSection(viewModel: viewModel) { extra in
                onPlay(extra.id, .clip)
            }
            RelatedHubsSection(viewModel: viewModel, onSelectMedia: onSelectMedia)
        }
    }

    // MARK: - Actions

    /// Play across the reading column, then the actions in equal widths under it, as on iPhone and iPad.
    private var actionStack: some View {
        VStack(spacing: 14) {
            playButton

            PlinxActionRow(spacing: 14, minimumItemWidth: 180) {
                if viewModel.shouldShowPlayFromStartButton {
                    playFromStartButton
                }

                watchToggleButton

                if viewModel.shouldShowFavoriteButton {
                    favoriteButton
                }

                if viewModel.canShowFileInfo {
                    fileInfoButton
                }
            }
            .focusSection()

            if sharePlayPresentationPolicy == .enabled {
                sharePlayButton
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// Whether Play has something to play; a series has none until its next episode is resolved.
    private var isPlayAvailable: Bool {
        viewModel.primaryActionRatingKey != nil
    }

    /// Focuses Play, or Back while Play waits for a series' episode; Play takes the focus from Back once it can be
    /// pressed, if that is within `PlinxTVPageFirstFocus.handOffWindow` (`isPlayFocusPending`, `playFirstFocus`).
    private func placePrimaryFocus() {
        isPlayFocusPending = true
        playFirstFocus.pageAppeared()
        focusedTarget = isPlayAvailable ? .play : .back
    }

    /// The page's primary action in the accent of every Plinx primary, on one centred line as on iPhone and iPad:
    /// "Resume · 12 min" with the progress ring, "Play S2 · E1" for a series.
    private var playButton: some View {
        Button(action: handlePlay) {
            HStack(spacing: PlinxTVDetailMetrics.playLabelSpacing) {
                PlayProgressIcon(progress: viewModel.primaryActionProgress)
                    .accessibilityHidden(true)
                Text(viewModel.primaryActionCompactTitle)
                    .lineLimit(1)
                    .layoutPriority(1)
                if let remainingTime = viewModel.primaryActionRemainingTime {
                    Text(verbatim: "· \(remainingTime)")
                        .foregroundStyle(Color.textSupporting)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plinx(.primary, minHeight: PlinxTVDetailActionMetrics.height))
        .focusEffectDisabled()
        .focused($focusedTarget, equals: .play)
        .disabled(!isPlayAvailable)
        .accessibilityIdentifier("media.detail.play")
        .onMoveCommand { direction in
            // Back sits on the content edge above the title; Up always reaches it rather than the shell. The move is the
            // child's own, so a Play that a reload disables and enables again does not take the focus back.
            guard direction == .up else { return }
            isPlayFocusPending = false
            focusedTarget = .back
        }
    }

    private var playFromStartButton: some View {
        Button(action: handlePlayFromStart) {
            PlinxActionLabel(
                String(localized: "media.detail.action.restart", table: "Plinx"),
                systemImage: "arrow.counterclockwise"
            )
        }
        .buttonStyle(.plinx(.action(isActive: false)))
        .accessibilityLabel(Text("media.detail.playFromStart", tableName: "Plinx"))
        .accessibilityIdentifier("media.detail.play-from-start")
    }

    private var watchToggleButton: some View {
        Button {
            Task { await viewModel.toggleWatchStatus() }
        } label: {
            PlinxActionLabel(
                String(
                    localized: viewModel.isWatched ? "media.detail.action.watched" : "media.detail.action.markWatched",
                    table: "Plinx"
                ),
                systemImage: viewModel.isWatched ? "checkmark.circle.fill" : "checkmark.circle",
                isActive: viewModel.isWatched,
                isLoading: viewModel.isUpdatingWatchStatus
            )
        }
        .buttonStyle(.plinx(.action(isActive: viewModel.isWatched)))
        .disabled(viewModel.isLoading || viewModel.isUpdatingWatchStatus)
        .accessibilityHint(watchActionTitle)
        .accessibilityIdentifier("media.detail.watch")
    }

    private var favoriteButton: some View {
        Button {
            Task { await viewModel.toggleFavoriteStatus() }
        } label: {
            PlinxActionLabel(
                String(localized: "media.detail.action.favorite"),
                systemImage: viewModel.isFavorite ? "star.fill" : "star",
                isActive: viewModel.isFavorite,
                isLoading: viewModel.isLoadingFavoriteStatus || viewModel.isUpdatingFavoriteStatus
            )
        }
        .buttonStyle(.plinx(.action(isActive: viewModel.isFavorite)))
        .disabled(
            viewModel.isLoading
                || viewModel.isLoadingFavoriteStatus
                || viewModel.isUpdatingFavoriteStatus
        )
        .accessibilityHint(Text(viewModel.favoriteActionTitle))
        .accessibilityIdentifier("media.detail.favorite")
    }

    private var fileInfoButton: some View {
        Button {
            isShowingFileInfo = true
        } label: {
            PlinxActionLabel(
                String(localized: "media.detail.action.fileInfo", table: "Plinx"),
                systemImage: "doc.text.magnifyingglass"
            )
        }
        .buttonStyle(.plinx(.action(isActive: false)))
        .accessibilityLabel(Text("media.fileInfo.title"))
        .accessibilityIdentifier("media.detail.fileInfo")
    }

    private var sharePlayButton: some View {
        Button {
            Task { await activateSharePlay() }
        } label: {
            Label {
                Text("sharePlay.action", tableName: "Plinx")
            } icon: {
                Image(systemName: "shareplay")
            }
            .font(.secondaryButtonLabel)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .plinxTVDetailActionSurface()
        .disabled(sharePlayCoordinator.isActivating)
        .accessibilityLabel(Text("sharePlay.action", tableName: "Plinx"))
        .accessibilityIdentifier("media.detail.shareplay")
    }

    private var watchActionTitle: String {
        String(
            localized: viewModel.isWatched ? "quickActions.markUnwatched" : "quickActions.markWatched",
            table: "Plinx"
        )
    }

    // MARK: - Seasons and episodes

    private var seasonsSection: some View {
        VStack(alignment: .leading, spacing: 20) {
            seasonSelector
            if !viewModel.seasons.isEmpty {
                episodesRow
            }
        }
    }

    @ViewBuilder
    private var seasonSelector: some View {
        if let error = viewModel.seasonsErrorMessage {
            Label(error, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.destructive)
        } else if viewModel.isLoadingSeasons || viewModel.isLoading, viewModel.seasons.isEmpty {
            HStack(spacing: 8) {
                ProgressView()
                Text("media.detail.loadingSeasons")
                    .foregroundStyle(.textSecondary)
            }
        } else if viewModel.seasons.isEmpty {
            Text("media.detail.noSeasons")
                .foregroundStyle(.textSecondary)
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
                    ForEach(viewModel.seasons) { season in
                        PlinxTVSeasonPillButton(
                            title: season.title,
                            isSelected: season.id == viewModel.selectedSeasonId,
                            onSelect: {
                                if season.id != viewModel.selectedSeasonId {
                                    hasUserSelectedSeason = true
                                }
                                Task { await viewModel.selectSeason(id: season.id) }
                            },
                            onFocus: { focusedMedia = season },
                            onBlur: {
                                if focusedMedia?.id == season.id {
                                    focusedMedia = nil
                                }
                            }
                        )
                    }
                }
                .padding(.vertical, 4)
            }
            // The first chip stands on the content edge; its focus ring and scale reach past it.
            .scrollClipDisabled()
            .focusSection()
        }
    }

    @ViewBuilder
    private var episodesRow: some View {
        if let error = viewModel.episodesErrorMessage {
            Label(error, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.destructive)
        } else if viewModel.isLoadingEpisodes, viewModel.episodes.isEmpty {
            ProgressView("media.detail.loadingEpisodes")
        } else if viewModel.episodes.isEmpty {
            Text("media.detail.noEpisodes")
                .foregroundStyle(.textSecondary)
        } else {
            ScrollViewReader { scrollProxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 36) {
                        ForEach(viewModel.episodes) { episode in
                            PlinxTVEpisodeArtworkCard(
                                episode: episode,
                                artworkPath: viewModel.artworkPath(
                                    for: episode,
                                    spoilerProtection: spoilerProtection
                                ),
                                title: episode.spoilerSafeTitle(at: spoilerProtection),
                                runtime: viewModel.runtimeText(for: episode),
                                progress: viewModel.progressFraction(for: episode),
                                width: 460,
                                onPlay: { onPlay(episode.id, .episode) },
                                onFocus: { focusedMedia = episode }
                            )
                            .id(episode.id)
                        }
                    }
                    .padding(.vertical, 16)
                }
                // The focused still scales past the row's edges; the row must not cut its ring.
                .scrollClipDisabled()
                .task(id: EpisodePositionTrigger(
                    episodeIDs: viewModel.episodes.map(\.id),
                    primaryEpisodeID: viewModel.primaryActionItem?.id,
                    isLoading: viewModel.isLoading
                )) {
                    await positionOnDeckEpisodeIfNeeded(using: scrollProxy)
                }
                .focusSection()
            }
        }
    }

    private struct EpisodePositionTrigger: Equatable {
        let episodeIDs: [String]
        let primaryEpisodeID: String?
        let isLoading: Bool
    }

    @MainActor
    private func positionOnDeckEpisodeIfNeeded(using scrollProxy: ScrollViewProxy) async {
        // Waits for the whole load: the next episode is resolved after the episodes are shown.
        guard !hasHandledInitialEpisodePosition, !hasUserSelectedSeason, !viewModel.isLoading else { return }
        hasHandledInitialEpisodePosition = true

        guard let primaryEpisodeID = viewModel.primaryActionItem?.id,
              viewModel.episodes.contains(where: { $0.id == primaryEpisodeID })
        else { return }

        await Task.yield()

        guard !Task.isCancelled,
              !hasUserSelectedSeason,
              viewModel.primaryActionItem?.id == primaryEpisodeID,
              viewModel.episodes.contains(where: { $0.id == primaryEpisodeID })
        else { return }

        scrollProxy.scrollTo(primaryEpisodeID, anchor: .leading)
    }

    // MARK: - Playback

    private func handlePlay() {
        Task {
            guard let ratingKey = await viewModel.playbackRatingKey(),
                  let playbackType = viewModel.primaryActionType
            else { return }

            if viewModel.shouldPlayPrimaryActionFromStart {
                onPlayFromStart(ratingKey, playbackType)
            } else {
                onPlay(ratingKey, playbackType)
            }
        }
    }

    private func handlePlayFromStart() {
        Task {
            guard let ratingKey = await viewModel.playbackRatingKey(),
                  let playbackType = viewModel.primaryActionType
            else { return }
            onPlayFromStart(ratingKey, playbackType)
        }
    }

    private func activateSharePlay() async {
        guard sharePlayPresentationPolicy == .enabled,
              let ratingKey = viewModel.primaryActionRatingKey,
              let playbackType = viewModel.primaryActionType,
              let item = viewModel.primaryActionItem
        else { return }

        await sharePlayCoordinator.activate(
            ratingKey: ratingKey,
            type: playbackType,
            title: item.primaryLabel,
            initialPosition: viewModel.primaryActionInitialPosition,
            server: viewModel.server
        )
    }
}

private enum PlinxTVDetailActionMetrics {
    static let height: CGFloat = 82
    static let cornerRadius = Radius.controlLarge
}

/// The Plinx title page's own layout metrics on Apple TV; what it shares with the Seerr title page is
/// `PlinxTVTitlePageMetrics` (PlinxPageChrome.swift).
private enum PlinxTVDetailMetrics {
    /// The largest box a title logo fills at the top of the title column.
    static let logoMaxSize = CGSize(width: 620, height: 170)
    /// Between Play's progress ring, its title and the time left.
    static let playLabelSpacing: CGFloat = 14
}

private extension View {
    /// SharePlay's plate under the action row, when a parent-facing surface enables it.
    func plinxTVDetailActionSurface() -> some View {
        background(
            RoundedRectangle(
                cornerRadius: PlinxTVDetailActionMetrics.cornerRadius,
                style: .continuous
            )
            .fill(PlinxBrand.surface.opacity(0.94))
        )
        .overlay(
            RoundedRectangle(
                cornerRadius: PlinxTVDetailActionMetrics.cornerRadius,
                style: .continuous
            )
            .stroke(Color.accentColor.opacity(0.32), lineWidth: 1)
        )
        .foregroundStyle(.textPrimary)
        .frame(height: PlinxTVDetailActionMetrics.height)
        .plinxTVFocusButton(
            style: PlinxFocusSurfaceStyle(
                focusedScale: 1,
                focusedShadowRadius: 18,
                cornerRadius: PlinxTVDetailActionMetrics.cornerRadius,
                focusedFillOpacity: 0.12
            )
        )
    }
}

private struct PlinxTVSeasonPillButton: View {
    let title: String
    let isSelected: Bool
    let onSelect: () -> Void
    let onFocus: () -> Void
    let onBlur: () -> Void

    @FocusState private var isFocused: Bool

    var body: some View {
        Text(title)
            .font(.secondaryButtonLabel)
            .plinxChip(isSelected: isSelected, isFocused: isFocused)
            .focusable()
            .focused($isFocused)
            .onChange(of: isFocused) { _, focused in
                if focused { onFocus() } else { onBlur() }
            }
            .onPlayPauseCommand(perform: onSelect)
            .onTapGesture(perform: onSelect)
    }
}

private struct PlinxTVEpisodeArtworkCard: View {
    let episode: MediaItem
    let artworkPath: String?
    let title: String
    let runtime: String?
    let progress: Double?
    let width: CGFloat
    let onPlay: () -> Void
    let onFocus: () -> Void

    @FocusState private var isFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            EpisodeArtworkView(
                episode: episode,
                artworkPath: artworkPath,
                width: width,
                progress: progress
            )
            // The one Plinx card focus: ring, glow and scale on the artwork, as every other card.
            .plinxCardFocus(isFocused: isFocused, cornerRadius: MediaArtworkMetrics.compactCornerRadius)
            .focusable()
            .focusEffectDisabled()
            .focused($isFocused)
            .onChange(of: isFocused) { _, focused in
                if focused { onFocus() }
            }
            .onPlayPauseCommand(perform: onPlay)
            .onTapGesture(perform: onPlay)

            caption
        }
        .frame(width: width, alignment: .leading)
    }

    private var caption: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Labels are never dimmed: focus shows on the artwork, watched state on its badge and progress.
            if let eyebrow {
                Text(eyebrow)
                    .font(.eyebrow)
                    .foregroundStyle(.textSecondary)
                    .lineLimit(1)
            }
            Text(title)
                .font(.cardTitle)
                .foregroundStyle(.textPrimary)
                .lineLimit(1)
        }
        // Follows the focused artwork's scale so the card never covers its caption.
        .offset(y: PlinxCardFocus.labelOffset(cardHeight: width / (16 / 9), isFocused: isFocused, reduceMotion: reduceMotion))
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: isFocused)
    }

    private var eyebrow: String? {
        let number = episode.index.map { String(localized: "media.detail.episodeNumber \($0)") }
        let parts = [number, runtime].compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
#endif
