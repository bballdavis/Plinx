import PlinxCore
import PlinxUI
import SwiftUI

extension RootTabView {
    @ViewBuilder
    var mainTabView: some View {
        let content = tabContainer
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .toolbar(.hidden, for: .tabBar)
            .environment(\.watchedOverrides, watchStatusStore.overrides)
        #if os(tvOS)
            .environment(mediaFocusModel)
            .environmentObject(tvFocusCoordinator)
        #endif

        #if os(tvOS)
        ZStack(alignment: .top) {
            if showSettings {
                tvOSSettingsContent
            } else if showsServerRecoveryCard {
                tvOSServerRecoveryContent
            } else {
                content
            }

            tvOSShellHeader
                .zIndex(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.frame(in: .global).minY + PlinxTVShellMetrics.contentClearance
        } action: { tvShellContentTop = $0 }
        .environment(\.plinxTVShellContentTop, tvShellContentTop)
        .background(PlinxAmbientBackground(intensity: .restrained))
        #else
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                KidsMainTabPicker(
                    tabs: visibleTabs,
                    selectedTab: tabBinding,
                    onSelect: handleTabSelection,
                    onAction: handleBottomAction
                )
                // Center the floating navigation on the physical display,
                // rather than the safe region beside Duo's status sidebar.
                .frame(maxWidth: .infinity)
                .ignoresSafeArea(.container, edges: .horizontal)
            }
        #endif
    }

    @ViewBuilder
    var tabContainer: some View {
        #if os(tvOS)
        tabStack(for: activeRootTab)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        #else
        ZStack {
            // The offline Downloads root mounts only Downloads; the other
            // tabs need a server. Downloads keeps one place in this stack in
            // both states, and the Settings sheet is attached once, so a
            // network change neither rebuilds Downloads (its scroll position
            // and the parent's Manage sheet) nor removes an open Settings
            // sheet's presenter.
            if !showsOfflineDownloadsRoot {
                tabStack(for: .home)
                tabStack(for: .search)
            }
            tabStack(for: .more)
            if !showsOfflineDownloadsRoot {
                tabStack(for: .library)
                tabStack(for: .discover)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Settings is a sheet on iPhone and in compact width, and a
        // full-screen cover on iPad in regular width, where the sidebar layout
        // needs the room (settings structure, decision 2A). The style is
        // fixed when Settings opens, so resizing never swaps presentations.
        .sheet(isPresented: settingsSheetBinding) {
            settingsPresentationContent
                .presentationDetents([.large])
        }
        .fullScreenCover(isPresented: settingsCoverBinding) {
            settingsPresentationContent
        }
        #endif
    }

    #if os(tvOS)
    var tvOSShellHeader: some View {
        PlinxTVShellHeader(
            tabs: visibleTabs,
            selectedTab: tabBinding,
            selectedAction: showSettings ? .settings : nil,
            leadingIdentity: PlinxTVShellLeadingIdentity.resolve(
                showsSettings: showSettings,
                activeTab: activeRootTab,
                libraryTitle: mainCoordinator.libraryPath.isEmpty ? nil : tvLibraryShellTitle
            ),
            focusedTarget: $focusedShellTarget,
            onSelect: handleTabSelection,
            onAction: handleBottomAction,
            onMoveDown: requestFirstContentFocus,
            appearance: showSettings && !parentalAccessCoordinator.isUnlocked
                ? .onBrightBrandSurface
                : .standard
        )
        // Menu with the focus in the header pops the page the tab shows, as Menu in the page would; only on a tab's
        // root page does it leave the app, as tvOS expects.
        .onExitCommand(perform: shellHeaderPopAction)
    }

    /// Pops one page of the active tab's stack, or nil on its root page (or in Settings, which handles Menu itself).
    var shellHeaderPopAction: (() -> Void)? {
        guard !showSettings else { return nil }
        let path = mainCoordinator.pathBinding(for: normalizedRootTab(activeRootTab))
        guard !path.wrappedValue.isEmpty else { return nil }
        return {
            guard !path.wrappedValue.isEmpty else { return }
            path.wrappedValue.removeLast()
        }
    }

    var tvOSServerRecoveryContent: some View {
        PlinxConnectionRecoveryView(context: .serversUnreachable)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.top, PlinxTVShellMetrics.contentClearance)
    }

    /// The gate, then the Settings split. Menu inside the split pops a page,
    /// returns to the sidebar or, from the sidebar, closes Settings through
    /// `closeSettings()`, which relocks the gate; on the gate, Menu closes.
    var tvOSSettingsContent: some View {
        Group {
            if parentalAccessCoordinator.isUnlocked {
                NavigationStack {
                    PlinxSettingsView(
                        contentFocusRequest: settingsContentFocusRequest,
                        onRequestShellNavigationFocus: {
                            focusedShellTarget = .settings
                        },
                        onClose: closeSettings
                    )
                    .toolbar(.hidden, for: .navigationBar)
                    .safeAreaInset(edge: .top, spacing: 0) {
                        settingsHeaderRow
                    }
                }
            } else {
                ParentalGateView(
                    onAllowed: {
                        tvFocusCoordinator.activate(.settings)
                        settingsContentFocusRequest &+= 1
                    },
                    onRequestShellNavigationFocus: {
                        focusedShellTarget = .settings
                    },
                    contentFocusRequest: settingsContentFocusRequest
                )
                .onExitCommand {
                    closeSettings()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.appBackground)
    }
    #endif

    @ViewBuilder
    func tabStack(for tab: MainCoordinator.Tab) -> some View {
        switch tab {
        case .home:
            NavigationStack(path: mainCoordinator.pathBinding(for: .home)) {
                PlinxHomeView(
                    viewModel: homeViewModel,
                    topContent: scrollingHeaderContent(
                        title: "tabs.home",
                        showsSettingsButton: true,
                        showsSearchButton: !showSearchInMainNavigation,
                        showsLogo: true
                    ),
                    onSelectMedia: { displayItem in
                        handlePrimarySelection(displayItem)
                    },
                    onLongPressMedia: { displayItem in
                        presentQuickActions(for: displayItem)
                    },
                    onRequestHomeNavigationFocus: {
                        requestHeaderFocus()
                    },
                    contentFocusRequest: homeContentFocusRequest,
                    isItemWatched: { displayItem in
                        isWatchedDisplay(displayItem)
                    }
                )
                .background(PlinxAmbientBackground(intensity: .restrained))
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: MainCoordinator.Route.self) { route in
                    destination(for: route)
                }
            }
            .opacity(activeRootTab == .home ? 1 : 0)
            .allowsHitTesting(activeRootTab == .home)
            .accessibilityHidden(activeRootTab != .home)
            #if os(tvOS)
            .onAppear {
                tvFocusCoordinator.activate(.home)
            }
            #endif

        case .search:
            NavigationStack(path: mainCoordinator.pathBinding(for: .search)) {
                PlinxSearchView(
                    viewModel: SearchViewModel(
                        sessionManager: sessionManager,
                        settingsManager: settingsManager
                    ),
                    sources: searchSources,
                    topContent: scrollingHeaderContent(title: "tabs.search", showsSettingsButton: false),
                    isActive: activeRootTab == .search
                        && mainCoordinator.searchPath.isEmpty
                        && !mainCoordinator.isPresentingPlayer,
                    onRequestShellNavigationFocus: {
                        requestHeaderFocus()
                    },
                    contentFocusRequest: searchContentFocusRequest,
                    onSelectMedia: { displayItem in
                        handlePrimarySelection(displayItem)
                    },
                    onLongPressMedia: { displayItem in
                        presentQuickActions(for: displayItem)
                    }
                )
                .background(PlinxAmbientBackground(intensity: .restrained))
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: MainCoordinator.Route.self) { route in
                    destination(for: route)
                }
                // A Seerr title from Ask a grown-up (`MainCoordinator.showDiscover(_:)`). On Apple TV, Up from its Back
                // returns to the Search tab, and a Down from the shell focuses its action again.
                .navigationDestination(for: DiscoverRoute.self) { route in
                    DiscoverDestination(
                        route: route,
                        youtarrConfiguration: visibleYoutarrConfiguration,
                        safetyPolicy: safetyPolicy,
                        seerr: searchSources.availableSeerr,
                        onRequestShellNavigationFocus: {
                            requestHeaderFocus()
                        },
                        contentFocusRequest: searchContentFocusRequest
                    )
                }
            }
            .opacity(activeRootTab == .search ? 1 : 0)
            .allowsHitTesting(activeRootTab == .search)
            .accessibilityHidden(activeRootTab != .search)
            #if os(tvOS)
                .onAppear {
                    tvFocusCoordinator.activate(.search)
                }
            #endif

        case .library:
            NavigationStack(path: mainCoordinator.pathBinding(for: .library)) {
                PlinxLibraryView(
                    viewModel: LibraryViewModel(
                        sessionManager: sessionManager,
                        libraryStore: libraryStore,
                        settingsManager: settingsManager
                    ),
                    topContent: scrollingHeaderContent(title: "tabs.library".plinxLocalized, showsSettingsButton: false),
                    onSelectLibrary: { library in
                        #if os(tvOS)
                        tvLibraryShellTitle = library.title
                        #endif
                        mainCoordinator.libraryPath.append(library)
                    },
                    onRequestShellNavigationFocus: {
                        requestHeaderFocus()
                    },
                    contentFocusRequest: libraryContentFocusRequest
                )
                .background(PlinxAmbientBackground(intensity: .restrained))
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: Library.self) { library in
                    ServerScopedView(server: library.server) { _ in
                        PlinxLibraryDetailView(
                            library: library,
                            onSelectMedia: { displayItem in
                                handlePrimarySelection(displayItem)
                            },
                            onLongPressMedia: { displayItem in
                                presentQuickActions(for: displayItem)
                            },
                            onRequestShellNavigationFocus: {
                                requestHeaderFocus()
                            },
                            contentFocusRequest: libraryDetailContentFocusRequest
                        )
                    }
                    #if os(tvOS)
                    .onAppear {
                        tvLibraryShellTitle = library.title
                    }
                    #endif
                }
                // A Recommended row's page of everything in it: its View all on iPhone and iPad, its See all card on
                // Apple TV.
                .navigationDestination(for: PlinxHubDetailRoute.self) { route in
                    hubDetailDestination(for: route)
                }
                .navigationDestination(for: MainCoordinator.Route.self) { route in
                    destination(for: route)
                }
            }
            .opacity(activeRootTab == .library ? 1 : 0)
            .allowsHitTesting(activeRootTab == .library)
            .accessibilityHidden(activeRootTab != .library)
            #if os(tvOS)
                .onAppear {
                    tvFocusCoordinator.activate(.library)
                }
            #endif

        case .more:
            NavigationStack(path: mainCoordinator.pathBinding(for: .more)) {
                #if os(tvOS)
                EmptyView()
                    .onAppear {
                        mainCoordinator.resetToRoot(for: .home)
                        mainCoordinator.tab = .home
                    }
                #else
                PlinxDownloadsGridView(offlineRoot: showsOfflineDownloadsRoot ? .serversUnreachable : nil)
                    .background(PlinxAmbientBackground(intensity: .restrained))
                    .toolbar(.hidden, for: .navigationBar)
                    .navigationDestination(for: MainCoordinator.Route.self) { route in
                        destination(for: route)
                    }
                #endif
            }
            .opacity(activeRootTab == .more ? 1 : 0)
            .allowsHitTesting(activeRootTab == .more)
            .accessibilityHidden(activeRootTab != .more)

        case .discover:
            if visibleYoutarrConfiguration != nil || showsSeerrInDiscover {
                NavigationStack(
                    path: mainCoordinator.pathBinding(for: .discover)
                ) {
                    DiscoverTabContent(
                        youtarrConfiguration: visibleYoutarrConfiguration,
                        safetyPolicy: safetyPolicy,
                        isActive: activeRootTab == .discover,
                        seerr: discoverSeerr,
                        onSearch: {
                            handleTabSelection(.search)
                        },
                        onRequestShellNavigationFocus: {
                            requestHeaderFocus()
                        },
                        contentFocusRequest: discoverContentFocusRequest
                    )
                    .background(PlinxAmbientBackground(intensity: .restrained))
                    // A library title reached from Discover (Watch) opens its library page.
                    .navigationDestination(for: MainCoordinator.Route.self) { route in
                        destination(for: route)
                    }
                }
                .id(youtarrStoredBaseURL)
                .opacity(activeRootTab == .discover ? 1 : 0)
                .allowsHitTesting(activeRootTab == .discover)
                .accessibilityHidden(activeRootTab != .discover)
            }

        case .libraryDetail, .downloads, .favorites, .liveTV:
            // Library details live in the Library stack; Downloads is `more`;
            // Favorites and Live TV are not Plinx tabs.
            EmptyView()
        }
    }

    func handleTabSelection(_ newValue: MainCoordinator.Tab) {
        let decision = RootTabSelectionPolicy.decision(
            isSettingsPresented: showSettings,
            currentTab: activeRootTab,
            selectedTab: newValue
        )

        #if os(tvOS)
        if decision.closesSettings {
            settingsExitDestination = decision.destination
            tvFocusCoordinator.activate(contentRegion(for: decision.destination))
            focusedShellTarget = .tab(decision.destination)
            showSettings = false
            mainCoordinator.tab = decision.destination
            return
        }

        // Update focus ownership synchronously. Waiting for the tab view's
        // onChange callback leaves a small window where Down can still be
        // routed to the previously visible Library region.
        tvFocusCoordinator.activate(contentRegion(for: decision.destination))
        focusedShellTarget = .tab(decision.destination)
        #endif

        if decision.resetsNavigationStack {
            mainCoordinator.resetToRoot(for: decision.destination)
        }
        mainCoordinator.tab = decision.destination
    }

    func handleBottomAction(_ action: KidsMainTabPicker.TabItem.Action) {
        switch action {
        case .settings:
            guard !showSettings else { return }
            #if os(tvOS)
            settingsExitDestination = nil
            #endif
            openSettings()
        }
    }

    /// Opens Settings behind a freshly locked gate.
    func openSettings() {
        parentalAccessCoordinator.lock()
        #if !os(tvOS)
        settingsUsesFullScreenCover = PlinxSettingsLayoutPolicy.usesSidebar(
            isPad: UIDevice.current.userInterfaceIdiom == .pad,
            horizontalSizeClass: horizontalSizeClass
        )
        #endif
        showSettings = true
    }

    func closeSettings() {
        showSettings = false
        #if os(tvOS)
        // Menu closes Settings from the sidebar or the gate: focus returns to the shell's tab for the page now on
        // screen, once the Settings content that held it has gone.
        tvFocusCoordinator.activate(visibleContentRegion)
        Task { @MainActor in
            await Task.yield()
            requestHeaderFocus()
        }
        #endif
    }

    func normalizedRootTab(_ tab: MainCoordinator.Tab) -> MainCoordinator.Tab {
        if case .libraryDetail = tab {
            return .library
        }
        return tab
    }

    #if os(tvOS)
    func contentRegion(for tab: MainCoordinator.Tab) -> PlinxTVContentRegion {
        switch tab {
        case .home:
            .home
        case .search:
            .search
        case .library, .libraryDetail:
            .library
        case .more, .discover, .downloads, .favorites, .liveTV:
            .other
        }
    }

    var visibleContentRegion: PlinxTVContentRegion {
        if activeRootTab == .library, !mainCoordinator.libraryPath.isEmpty {
            return .libraryDetail
        }
        return contentRegion(for: activeRootTab)
    }
    #endif

    func requestHeaderFocus() {
        #if os(tvOS)
        let normalizedTab = normalizedRootTab(activeRootTab)
        let destination = HeaderFocusOrder.returnTarget(
            currentTab: normalizedTab,
            visibleTabs: visibleTabs
        ) ?? normalizedTab
        focusedShellTarget = .tab(destination)
        #endif
    }

    func requestFirstContentFocus() {
        #if os(tvOS)
        tvFocusCoordinator.requestContentFocus()
        switch tvFocusCoordinator.activeContentRegion {
        case .home:
            homeContentFocusRequest &+= 1
        case .search:
            searchContentFocusRequest &+= 1
        case .library:
            libraryContentFocusRequest &+= 1
        case .libraryDetail:
            libraryDetailContentFocusRequest &+= 1
        case .detail:
            detailContentFocusRequest &+= 1
        case .settings:
            settingsContentFocusRequest &+= 1
        case .other:
            discoverContentFocusRequest &+= 1
        }
        #endif
    }

    #if os(tvOS)
    var settingsHeaderRow: some View {
        Color.clear
            .frame(height: PlinxTVShellMetrics.contentClearance + 12)
            .accessibilityHidden(true)
    }
    #else
    var settingsSheetBinding: Binding<Bool> {
        Binding(
            get: { showSettings && !settingsUsesFullScreenCover },
            set: { isPresented in
                if !isPresented {
                    closeSettings()
                }
            }
        )
    }

    var settingsCoverBinding: Binding<Bool> {
        Binding(
            get: { showSettings && settingsUsesFullScreenCover },
            set: { isPresented in
                if !isPresented {
                    closeSettings()
                }
            }
        )
    }

    /// The gate, then Settings. Settings draws its own header with the one
    /// Back button; the gate gets the same Back button, in the same top-leading
    /// place, only in the full-screen cover, which cannot be swiped away.
    var settingsPresentationContent: some View {
        Group {
            if parentalAccessCoordinator.isUnlocked {
                PlinxSettingsView(onClose: closeSettings)
            } else {
                ParentalGateView {
                    // The coordinator owns the authorization state. This
                    // closure exists so UI-test and future presentation
                    // layers can react without bypassing that state.
                }
                .overlay(alignment: .top) {
                    if settingsUsesFullScreenCover {
                        PlinxPageHeader {
                            PlinxChromeButton(systemImage: "chevron.left") {
                                closeSettings()
                            }
                            .accessibilityIdentifier("settings.close")
                        }
                    }
                }
            }
        }
    }
    #endif

    func scrollingHeaderContent(
        title: String,
        showsSettingsButton: Bool,
        showsSearchButton: Bool = false,
        showsLogo: Bool = false
    ) -> AnyView? {
        #if os(tvOS)
        AnyView(
            Color.clear
                .frame(height: PlinxTVShellMetrics.contentClearance)
                .accessibilityHidden(true)
        )
        #else
        AnyView(
            topTitleRow(
                title: title,
                showsSettingsButton: showsSettingsButton,
                showsSearchButton: showsSearchButton,
                showsLogo: showsLogo
            )
        )
        #endif
    }

    #if !os(tvOS)
    func topTitleRow(
        title: String,
        showsSettingsButton: Bool,
        showsSearchButton: Bool = false,
        showsLogo: Bool = false
    ) -> some View {
        PlinxScrollingHeaderRow(
            title: title,
            showsSettingsButton: showsSettingsButton,
            showsSearchButton: showsSearchButton,
            showsLogo: showsLogo,
            chromeButtonSize: chromeButtonSize,
            onSearch: { handleTabSelection(.search) },
            onSettings: {
                openSettings()
            }
        )
    }
    #endif

    func refreshYoutarrConfigurationState() {
        if let testConfiguration = YoutarrLiveTestBootstrap.mainTabConfiguration() {
            isYoutarrConfigured = true
            youtarrExploreConfiguration = testConfiguration
            return
        }
        let store = DemoFixtureBootstrap.isActive ? DemoPreferences.youtarrStore : YoutarrConfigurationStore()
        let configuration = try? store.load()
        // Pages pushed for another Youtarr server never stay on Discover's stack.
        if configuration?.baseURL != youtarrExploreConfiguration?.baseURL {
            mainCoordinator.resetToRoot(for: .discover)
        }
        isYoutarrConfigured = configuration != nil
        youtarrExploreConfiguration = configuration
        leaveDiscoverIfHidden()
    }

    /// Discover hidden while it is on screen (no Youtarr, and no Seerr for this profile) sends the child Home.
    func leaveDiscoverIfHidden() {
        guard !showsDiscover, activeRootTab == .discover else { return }
        mainCoordinator.resetToRoot(for: .discover)
        mainCoordinator.tab = .home
    }

    /// Signs the profile in to the family's Seerr for Discover when the kid flow is on, and looks Seerr titles up in
    /// the profile's own visible libraries for Watch.
    func refreshSeerrAccess() async {
        discoverSeerr.libraryLookup = { [sessionManager, registry, settingsManager] title in
            let profileID = sessionManager.activeProfile?.id ?? ""
            let hidden = settingsManager.libraryPreferences(profileID: profileID).hiddenLibraries
            let hiddenByServer = Dictionary(grouping: hidden, by: \.server).mapValues { Set($0.map(\.libraryID)) }
            return await SeerrLibraryMatcher(aggregation: sessionManager.aggregation).firstCopy(
                of: title,
                sessions: registry.sessions,
                hiddenLibraryIDs: hiddenByServer
            )
        }
        let hadSeerr = showsSeerrInDiscover
        await discoverSeerr.refresh(
            featureEnabled: PlinxFeatureFlags.seerrKidRequests,
            baseURL: seerrBaseURL,
            sessionManager: sessionManager
        )
        if hadSeerr, !showsSeerrInDiscover {
            // Seerr pages never stay on Discover's or Search's stack once Seerr is gone.
            mainCoordinator.resetToRoot(for: .discover)
            mainCoordinator.resetToRoot(for: .search)
        }
        leaveDiscoverIfHidden()
    }
}
