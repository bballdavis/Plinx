import PlinxCore
import PlinxUI
import SwiftUI

/// The kid-facing tab shell of a ready session: Home, Library, Search,
/// Downloads (iOS) and Discover (Youtarr), with protected Settings behind the
/// parental gate. Every screen reads its server's services from
/// `ServerRegistry`; content was already filtered by the safety boundary, and
/// `PlaybackLauncher` re-checks every playback.
///
/// `PlinxContentView` rebuilds this view for each profile activation and for
/// each newly applied content policy.
struct RootTabView: View {
    @Environment(SessionManager.self) var sessionManager
    @Environment(ServerRegistry.self) var registry
    @Environment(SettingsManager.self) var settingsManager
    @Environment(LibraryStore.self) var libraryStore
    @Environment(SeerrStore.self) var seerrStore
    #if !os(tvOS)
    @Environment(DownloadManager.self) var downloadManager
    @Environment(OfflineCoordinator.self) var offlineCoordinator
    #endif
    @Environment(ParentalAccessCoordinator.self) var parentalAccessCoordinator
    @Environment(SharePlayCoordinator.self) var sharePlayCoordinator
    @Environment(PlinxWatchStatusStore.self) var watchStatusStore
    @EnvironmentObject var mainCoordinator: MainCoordinator
    @EnvironmentObject var playbackLaunchCoordinator: PlaybackLaunchCoordinator
    @Environment(\.safetyPolicy) var safetyPolicy

    @State var homeViewModel: HomeViewModel
    /// Server of the item in the player, kept past `resetPlayer()` (which
    /// clears the player's services before the cover is dismissed) so closing
    /// the player can reload that server's home.
    @State var playedServer: ServerIdentity?
    @State var showSettings = false
    /// The tab to return to when the offline Downloads root ends.
    @State var offlineRootTabMemory = OfflineRootTabMemory()
    #if !os(tvOS)
    /// Fixed when Settings opens: a full-screen cover on iPad in regular width.
    @State var settingsUsesFullScreenCover = false
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    #endif
    @State var youtarrExploreConfiguration: YoutarrConfiguration?
    /// The profile's Seerr for Discover: empty unless the kid flow is on and the profile has a working Seerr link.
    @State var discoverSeerr = DiscoverSeerr()
    @State var isYoutarrConfigured = false
    @State var selectedQuickActionMedia: MediaDisplayItem?
    #if os(tvOS)
    /// The quick action chosen in the menu, run once the menu has closed (`runChosenQuickAction`).
    @State var chosenQuickAction: (() -> Void)?
    #endif
    @State var quickActionShowsPrimary = true
    @State var quickActionErrorMessage: String?
    @State var homeContentFocusRequest = 0
    @State var libraryContentFocusRequest = 0
    @State var searchContentFocusRequest = 0
    @State var libraryDetailContentFocusRequest = 0
    @State var detailContentFocusRequest = 0
    @State var settingsContentFocusRequest = 0
    @State var discoverContentFocusRequest = 0
    #if os(tvOS)
    @State var mediaFocusModel = MediaFocusModel()
    @StateObject var tvFocusCoordinator = PlinxTVFocusCoordinator()
    @State var settingsExitDestination: MainCoordinator.Tab?
    @State var tvLibraryShellTitle: String?
    /// The global y where page content starts below the shell header (`plinxTVShellContentTop`).
    @State var tvShellContentTop: CGFloat = 0
    @FocusState var focusedShellTarget: PlinxTVShellFocusTarget?
    #endif
    @AppStorage(PlinxChromeButtonSizePreference.storageKey)
    var chromeButtonSizeRaw = PlinxChromeButtonSizePreference.defaultValue.rawValue
    @AppStorage(PlinxNavigationPreference.showSearchInMainNavigationStorageKey)
    var showSearchInMainNavigation = PlinxNavigationPreference.defaultShowSearchInMainNavigation
    @AppStorage(YoutarrExplorePreference.storageKey)
    var isYoutarrExploreEnabled = YoutarrExplorePreference.defaultEnabled
    @AppStorage(YoutarrConfigurationStore.baseURLKey)
    var youtarrStoredBaseURL = ""

    /// - Parameter homeViewModel: the active profile's home, created by the session root.
    init(homeViewModel: HomeViewModel) {
        _homeViewModel = State(initialValue: homeViewModel)
    }

    var chromeButtonSize: PlinxChromeButtonSizePreference {
        PlinxChromeButtonSizePreference(rawValue: chromeButtonSizeRaw) ?? .medium
    }

    /// Discover shows while Youtarr is set up and enabled for it, or while the profile may see Seerr: the kid flow is
    /// on (`PlinxFeatureFlags.seerrKidRequests`) and the profile has a working Seerr link (`DiscoverSeerr`).
    var showsDiscover: Bool {
        if YoutarrLiveTestBootstrap.mainTabConfiguration() != nil {
            return true
        }
        return showsSeerrInDiscover || YoutarrExploreVisibility.shouldShow(
            isEnabled: isYoutarrExploreEnabled,
            isConfigured: isYoutarrConfigured
        )
    }

    var showsSeerrInDiscover: Bool {
        DiscoverRoute.allowsSeerr && discoverSeerr.isAvailable
    }

    /// The family's Youtarr server whose videos kids see, in Discover and in Search: set up, and shown in Discover by
    /// a parent ("Show Videos in Discover").
    var visibleYoutarrConfiguration: YoutarrConfiguration? {
        if YoutarrLiveTestBootstrap.mainTabConfiguration() != nil {
            return youtarrExploreConfiguration
        }
        guard YoutarrExploreVisibility.shouldShow(
            isEnabled: isYoutarrExploreEnabled,
            isConfigured: isYoutarrConfigured
        ) else { return nil }
        return youtarrExploreConfiguration
    }

    /// What the Search tab searches besides the libraries (`SearchSources`).
    var searchSources: SearchSources {
        SearchSources(
            seerr: showsSeerrInDiscover ? discoverSeerr : nil,
            youtarrConfiguration: visibleYoutarrConfiguration
        )
    }

    /// The family's Seerr server for the kid flow. Debug UI tests of the sample library use the Seerr fixture
    /// (`SeerrUITestFixture`) instead.
    var seerrBaseURL: URL? {
        #if DEBUG
        if SeerrUITestFixture.isActive, DemoFixtureBootstrap.isDemoSession(sessionManager) {
            return SeerrUITestFixture.baseURL
        }
        #endif
        return seerrStore.baseURL
    }

    /// The final playback check for an item of `services`' server.
    func launcher(for services: MediaServices) -> PlaybackLauncher {
        PlaybackLauncher(services: services, coordinator: mainCoordinator)
    }

    /// The tab on screen (`RootTabSelectionPolicy.visibleTab`): Downloads
    /// while the offline Downloads root shows, otherwise the nearest Plinx
    /// destination of the stored tab.
    var activeRootTab: MainCoordinator.Tab {
        RootTabSelectionPolicy.visibleTab(
            stored: mainCoordinator.tab,
            showsOfflineDownloadsRoot: showsOfflineDownloadsRoot
        )
    }

    /// Hidden libraries of the active profile; changing them pops Library and refreshes Home.
    var hiddenLibraries: [LibraryIdentity] {
        settingsManager.libraryPreferences(profileID: sessionManager.activeProfile?.id ?? "").hiddenLibraries
    }

    var hasDownloadActivity: Bool {
        #if os(tvOS)
        false
        #else
        // Any of this profile's downloads (queued, downloading, completed or
        // failed) keeps the Downloads tab, not only completed ones; titles the
        // current content policy hides do not count.
        !DownloadAccessPolicy(downloadManager: downloadManager).filter(downloadManager.ownedItems).isEmpty
        #endif
    }

    /// Without a network path, the family's downloads become the whole shell.
    var showsOfflineDownloadsRoot: Bool {
        #if os(tvOS)
        false
        #else
        hasDownloadActivity
            && (!offlineCoordinator.availability.hasNetworkPath || offlineCoordinator.isFullyOffline)
        #endif
    }

    /// Apple TV has no downloads: when every server of the profile is
    /// unreachable, or an account link found no servers at all (not while
    /// anything is still connecting), the content tabs show the connection
    /// recovery card instead of empty rows (`PlinxSessionRecovery`). Discover
    /// (Youtarr, its own server) and Settings stay available.
    var showsServerRecoveryCard: Bool {
        #if os(tvOS)
        return activeRootTab != .discover
            && PlinxSessionRecovery.showsServerRecovery(for: registry)
        #else
        false
        #endif
    }

    /// Tabs shown in the picker.
    var visibleTabs: [KidsMainTabPicker.TabItem] {
        if showsOfflineDownloadsRoot {
            return KidsMainTabPicker.TabItem.mainTabs(
                includeDownloads: true,
                showSearchInMainNavigation: false
            ).filter { $0.tab == .more }
        }
        #if os(tvOS)
        let showsSearch = true
        let includesSettings = true
        let includeDownloads = false
        #else
        let showsSearch = showSearchInMainNavigation
        let includesSettings = false
        let includeDownloads = hasDownloadActivity
        #endif

        return KidsMainTabPicker.TabItem.mainTabs(
            includeDownloads: includeDownloads,
            showSearchInMainNavigation: showsSearch,
            includeDiscover: showsDiscover,
            includeSettings: includesSettings
        )
    }

    /// Maps coordinator tab to tab-bar selection.
    var tabBinding: Binding<MainCoordinator.Tab> {
        Binding(
            get: { activeRootTab },
            set: { newValue in
                handleTabSelection(newValue)
            }
        )
    }

    var body: some View {
        mainTabView
            .task {
                // Incoming SharePlay sessions present through the same
                // coordinator and go through PlaybackLauncher's checks.
                sharePlayCoordinator.configurePlaybackPresenter(mainCoordinator)
                try? await libraryStore.loadLibraries()
            }
            .task(id: registry.readyServers) {
                // Servers joining or leaving the profile update Home in place.
                await homeViewModel.syncServers()
            }
            .onChange(of: mainCoordinator.selectedMediaServices?.identity) { _, server in
                if let server {
                    playedServer = server
                }
            }
            .onChange(of: mainCoordinator.isPresentingPlayer, initial: true) { _, isPresenting in
                homeViewModel.isPlaybackActive = isPresenting
                guard !isPresenting, let server = playedServer else { return }
                // Closing the player reloads only the played
                // server's home, to update Continue Watching and Next Up.
                playedServer = nil
                Task { await homeViewModel.refresh(server: server) }
            }
            .onChange(of: mainCoordinator.tab, initial: true) { _, tab in
                // A saved startup screen (Favorites, Live TV, a pinned
                // library) is not a Plinx tab: navigate within the Plinx one.
                if tab != activeRootTab {
                    mainCoordinator.tab = activeRootTab
                }
            }
            .onChange(of: activeRootTab) { oldTab, _ in
                // Discover is mounted only while it is on screen (`DiscoverTabContent`), so its pages close with it.
                if oldTab == .discover {
                    mainCoordinator.resetToRoot(for: .discover)
                }
            }
            .onChange(of: playbackLaunchCoordinator.lastResult) { _, result in
                guard let result else { return }
                handlePlaybackResult(result)
            }
        #if os(tvOS)
            .onAppear {
            tvFocusCoordinator.activate(contentRegion(for: activeRootTab))
            focusedShellTarget = .tab(activeRootTab)
        }
        .onChange(of: activeRootTab) { _, newTab in
            tvFocusCoordinator.activate(contentRegion(for: newTab))
            focusedShellTarget = tvFocusCoordinator.shellTarget(
                activeTab: newTab,
                showsSettings: showSettings,
                visibleTabs: visibleTabs
            )
        }
        #endif
        .onChange(of: showsOfflineDownloadsRoot) { wasOffline, isOffline in
            // A server reachable again brings the full app back on its own, on
            // the tab the child was on before the connection dropped
            // (`OfflineRootTabMemory`). A playing video stays on screen.
            if let destination = offlineRootTabMemory.offlineRootChanged(
                wasOffline: wasOffline,
                isOffline: isOffline,
                storedTab: mainCoordinator.tab,
                hasDownloadActivity: hasDownloadActivity
            ) {
                mainCoordinator.tab = destination
            }
        }
        .onChange(of: hasDownloadActivity) { _, hasDownloads in
            guard !hasDownloads, activeRootTab == .more else { return }
            mainCoordinator.resetToRoot(for: .more)
            mainCoordinator.tab = .home
        }
        .onChange(of: showSearchInMainNavigation) { _, isVisible in
            guard !isVisible, activeRootTab == .search else { return }
            mainCoordinator.resetToRoot(for: .home)
            mainCoordinator.tab = .home
        }
        .onChange(of: hiddenLibraries) { _, _ in
            mainCoordinator.resetToRoot(for: .library)
            Task {
                await homeViewModel.reload()
            }
        }
        .onChange(of: youtarrStoredBaseURL) { _, _ in
            refreshYoutarrConfigurationState()
        }
        .task(id: seerrBaseURL) {
            await refreshSeerrAccess()
        }
        .onChange(of: showsSeerrInDiscover) { _, _ in
            leaveDiscoverIfHidden()
        }
        .onChange(of: isYoutarrExploreEnabled) { _, _ in
            refreshYoutarrConfigurationState()
        }
        .task {
            refreshYoutarrConfigurationState()
        }
        .onChange(of: showSettings) { _, isPresented in
            if isPresented {
                #if os(tvOS)
                tvFocusCoordinator.beginModal(
                    from: tvFocusCoordinator.activeContentRegion,
                    shellTarget: focusedShellTarget ?? .tab(activeRootTab)
                )
                tvFocusCoordinator.activate(.settings)
                focusedShellTarget = .settings
                #endif
            } else {
                parentalAccessCoordinator.lock()
                refreshYoutarrConfigurationState()
                // The parent may have changed the Seerr preview switch or the server.
                Task { await refreshSeerrAccess() }
                #if os(tvOS)
                let restoration = tvFocusCoordinator.endModal()
                if let destination = settingsExitDestination {
                    settingsExitDestination = nil
                    tvFocusCoordinator.activate(contentRegion(for: destination))
                    focusedShellTarget = .tab(destination)
                } else {
                    tvFocusCoordinator.activate(
                        restoration?.contentRegion ?? contentRegion(for: activeRootTab)
                    )
                    focusedShellTarget = restoration?.shellTarget ?? .tab(activeRootTab)
                }
                #endif
            }
        }
        #if os(tvOS)
        // A system presentation, so tvOS gives the focus back to the card that opened the menu when it closes, and
        // the chosen action runs only then: More Info pushes its page from that card, which the page's Back and Menu
        // return to, and a player that Play opens closes onto it.
        .taskPresentation(item: $selectedQuickActionMedia, style: .overlay, onDismiss: runChosenQuickAction) { item in
            quickActionSheet(for: item)
        }
        #else
        .overlay(alignment: .bottom) {
            ZStack(alignment: .bottom) {
                if let item = selectedQuickActionMedia {
                    quickActionSheet(for: item)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.easeOut(duration: 0.2), value: selectedQuickActionMedia != nil)
        }
        #endif
        .alert(
            Text("common.error.actionFailed", tableName: "Plinx"),
            isPresented: Binding(
                get: { quickActionErrorMessage != nil },
                set: {
                    if !$0 {
                        quickActionErrorMessage = nil
                    }
                }
            )
        ) {
            Button(
                String(localized: "common.actions.ok", table: "Plinx"),
                role: .cancel
            ) {}
        } message: {
            Text(quickActionErrorMessage ?? "")
        }
    }
}
