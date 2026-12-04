import XCTest
@testable import Plinx

final class KidsMainTabPickerTests: XCTestCase {

    func test_mainTabs_hidesSearchByDefault() {
        let tabs = KidsMainTabPicker.TabItem.mainTabs()

        XCTAssertFalse(tabs.contains(where: { $0.id == "search" }))
    }

    func test_mainTabs_includesSearchWhenRequested() {
        let tabs = KidsMainTabPicker.TabItem.mainTabs(showSearchInMainNavigation: true)

        XCTAssertTrue(tabs.contains(where: { $0.id == "search" }))
    }

    func test_mainTabs_hidesDownloadsByDefault() {
        let tabs = KidsMainTabPicker.TabItem.mainTabs()

        XCTAssertFalse(tabs.contains(where: { $0.id == "downloads" }))
    }

    func test_mainTabs_includesDownloadsWhenRequested() {
        let tabs = KidsMainTabPicker.TabItem.mainTabs(includeDownloads: true)

        XCTAssertTrue(tabs.contains(where: { $0.id == "downloads" }))
    }

    func test_mainTabs_includesDiscoverWhenRequested() {
        let tabs = KidsMainTabPicker.TabItem.mainTabs(includeDiscover: true)

        XCTAssertEqual(
            tabs.first(where: { $0.id == "discover" })?.tab,
            .discover
        )
        XCTAssertFalse(KidsMainTabPicker.TabItem.mainTabs().contains(where: { $0.tab == .discover }))
    }

    func test_mainTabs_includesSettingsWhenRequested() {
        let tabs = KidsMainTabPicker.TabItem.mainTabs(includeSettings: true)

        XCTAssertTrue(tabs.contains(where: { $0.id == "settings" }))
    }
}

final class QuickActionFocusOrderTests: XCTestCase {

    func test_focusIDs_appendCancelAfterOptions() {
        XCTAssertEqual(
            QuickActionFocusOrder.focusIDs(optionIDs: ["play", "details"]),
            ["play", "details", QuickActionFocusOrder.cancelID]
        )
    }

    func test_nextFocusedID_cyclesDownThroughOptionsAndCancel() {
        let optionIDs = ["play", "details"]

        XCTAssertEqual(
            QuickActionFocusOrder.nextFocusedID(current: nil, optionIDs: optionIDs, direction: .down),
            "play"
        )
        XCTAssertEqual(
            QuickActionFocusOrder.nextFocusedID(current: "play", optionIDs: optionIDs, direction: .down),
            "details"
        )
        XCTAssertEqual(
            QuickActionFocusOrder.nextFocusedID(current: "details", optionIDs: optionIDs, direction: .down),
            QuickActionFocusOrder.cancelID
        )
        XCTAssertEqual(
            QuickActionFocusOrder.nextFocusedID(current: QuickActionFocusOrder.cancelID, optionIDs: optionIDs, direction: .down),
            "play"
        )
    }

    func test_nextFocusedID_cyclesUpThroughOptionsAndCancel() {
        let optionIDs = ["play", "details"]

        XCTAssertEqual(
            QuickActionFocusOrder.nextFocusedID(current: "play", optionIDs: optionIDs, direction: .up),
            QuickActionFocusOrder.cancelID
        )
        XCTAssertEqual(
            QuickActionFocusOrder.nextFocusedID(current: QuickActionFocusOrder.cancelID, optionIDs: optionIDs, direction: .up),
            "details"
        )
    }
}

final class HeaderFocusOrderTests: XCTestCase {

    func test_tabSelectionPolicy_reselectingActiveTabResetsItsStack() {
        let decision = RootTabSelectionPolicy.decision(
            isSettingsPresented: false,
            currentTab: .library,
            selectedTab: .library
        )

        XCTAssertEqual(decision.destination, .library)
        XCTAssertFalse(decision.closesSettings)
        XCTAssertTrue(decision.resetsNavigationStack)
    }

    func test_tabSelectionPolicy_settingsExitPreservesOriginatingStack() {
        let decision = RootTabSelectionPolicy.decision(
            isSettingsPresented: true,
            currentTab: .library,
            selectedTab: .library
        )

        XCTAssertEqual(decision.destination, .library)
        XCTAssertTrue(decision.closesSettings)
        XCTAssertFalse(decision.resetsNavigationStack)
    }

    func test_tabSelectionPolicy_settingsExitRestoresAnotherTabsSavedState() {
        let decision = RootTabSelectionPolicy.decision(
            isSettingsPresented: true,
            currentTab: .home,
            selectedTab: .search
        )

        XCTAssertEqual(decision.destination, .search)
        XCTAssertTrue(decision.closesSettings)
        XCTAssertFalse(decision.resetsNavigationStack)
    }

    private static let everyStoredTab: [MainCoordinator.Tab] = [
        .home,
        .search,
        .downloads,
        .library,
        .favorites,
        .liveTV,
        .more,
        .discover,
        .libraryDetail(LibraryIdentity(server: ServerIdentity(provider: .plex, id: "server"), libraryID: "1")),
    ]

    func test_visibleTab_offlineDownloadsRootAlwaysShowsDownloads() {
        // The offline root mounts only Downloads: no stored or selected tab,
        // such as the Home that Back used to store, may hide it.
        for stored in Self.everyStoredTab {
            XCTAssertEqual(
                RootTabSelectionPolicy.visibleTab(stored: stored, showsOfflineDownloadsRoot: true),
                .more,
                "\(stored)"
            )
        }
    }

    func test_visibleTab_onlineMapsEveryTabToItsPlinxDestination() {
        let expected: [MainCoordinator.Tab] = [
            .home,
            .search,
            .more,
            .library,
            .home,
            .home,
            .more,
            .discover,
            .library,
        ]
        XCTAssertEqual(
            Self.everyStoredTab.map {
                RootTabSelectionPolicy.visibleTab(stored: $0, showsOfflineDownloadsRoot: false)
            },
            expected
        )
    }

    // MARK: - Leaving the offline Downloads root

    func test_offlineRoot_returnsToTheTabTheChildWasOnBeforeTheConnectionDropped() {
        let library = LibraryIdentity(server: ServerIdentity(provider: .plex, id: "server"), libraryID: "1")
        for (before, expected) in [
            (MainCoordinator.Tab.home, MainCoordinator.Tab.home),
            (.search, .search),
            (.library, .library),
            (.libraryDetail(library), .library),
            (.discover, .discover),
            (.more, .more),
        ] {
            var memory = OfflineRootTabMemory()
            XCTAssertNil(memory.offlineRootChanged(
                wasOffline: false, isOffline: true, storedTab: before, hasDownloadActivity: true
            ), "Going offline changes no tab itself: the offline root shows Downloads")
            XCTAssertEqual(memory.offlineRootChanged(
                wasOffline: true, isOffline: false, storedTab: .more, hasDownloadActivity: true
            ), expected, "\(before)")
            XCTAssertNil(memory.tabBeforeOffline, "The memory is spent")
        }
    }

    func test_offlineRoot_choosingDownloadsWhileOfflineDoesNotReplaceTheTabBefore() {
        var memory = OfflineRootTabMemory()
        _ = memory.offlineRootChanged(wasOffline: false, isOffline: true, storedTab: .library, hasDownloadActivity: true)
        // The child taps Downloads, the only tab, which stores `.more`; the next change arrives with it.
        XCTAssertEqual(
            memory.offlineRootChanged(wasOffline: true, isOffline: false, storedTab: .more, hasDownloadActivity: true),
            .library
        )
    }

    func test_offlineRoot_openedOfflineStaysOnDownloadsAndFallsBackToHomeWithoutDownloads() {
        var openedOffline = OfflineRootTabMemory()
        XCTAssertEqual(
            openedOffline.offlineRootChanged(wasOffline: true, isOffline: false, storedTab: .more, hasDownloadActivity: true),
            .more
        )

        var downloadsGone = OfflineRootTabMemory()
        _ = downloadsGone.offlineRootChanged(wasOffline: false, isOffline: true, storedTab: .more, hasDownloadActivity: true)
        XCTAssertEqual(
            downloadsGone.offlineRootChanged(wasOffline: true, isOffline: false, storedTab: .more, hasDownloadActivity: false),
            .home,
            "Downloads is not a tab without downloads"
        )
    }

    func test_offlineRoot_otherChangesSelectNoTab() {
        var memory = OfflineRootTabMemory()
        XCTAssertNil(memory.offlineRootChanged(wasOffline: false, isOffline: false, storedTab: .home, hasDownloadActivity: true))
        XCTAssertNil(memory.offlineRootChanged(wasOffline: true, isOffline: true, storedTab: .home, hasDownloadActivity: true))
        XCTAssertNil(memory.tabBeforeOffline)
    }

    func test_returnTarget_keepsTheCurrentVisibleTab() {
        let tabs = KidsMainTabPicker.TabItem.mainTabs(showSearchInMainNavigation: true, includeSettings: true)

        XCTAssertEqual(
            HeaderFocusOrder.returnTarget(currentTab: .library, visibleTabs: tabs),
            .library
        )
    }

    func test_returnTarget_ignoresActionOnlyItems() {
        let tabs = KidsMainTabPicker.TabItem.mainTabs(showSearchInMainNavigation: false, includeSettings: true)

        XCTAssertEqual(
            HeaderFocusOrder.returnTarget(currentTab: .home, visibleTabs: tabs),
            .home
        )
    }

    func test_returnTarget_fallsBackToFirstRealTabWhenHomeIsMissing() {
        let tabs = KidsMainTabPicker.TabItem.mainTabs(showSearchInMainNavigation: true)
            .filter { $0.tab != .home }

        XCTAssertEqual(
            HeaderFocusOrder.returnTarget(currentTab: .home, visibleTabs: tabs),
            .library
        )
    }

    func test_focusCoordinator_resolvesRemovedContentDeterministically() {
        XCTAssertEqual(
            PlinxTVFocusCoordinator.resolvedContentID(
                currentID: "removed",
                availableIDs: ["first", "second"],
                preferredID: "second"
            ),
            "second"
        )
        XCTAssertNil(
            PlinxTVFocusCoordinator.resolvedContentID(
                currentID: "removed",
                availableIDs: [String]()
            )
        )
    }

    func test_focusCoordinator_resolvesRemovedContentToNearestSibling() {
        XCTAssertEqual(
            PlinxTVFocusCoordinator.resolvedContentID(
                currentID: "second",
                previousIDs: ["first", "second", "third", "fourth"],
                availableIDs: ["first", "third", "fourth"]
            ),
            "third"
        )
    }

    @MainActor
    func test_focusCoordinator_resolvesActiveDestinationAndRestoresModalFocus() {
        let coordinator = PlinxTVFocusCoordinator()
        let tabs = KidsMainTabPicker.TabItem.mainTabs(
            showSearchInMainNavigation: true,
            includeSettings: true
        )

        XCTAssertEqual(
            coordinator.shellTarget(
                activeTab: .library,
                showsSettings: false,
                visibleTabs: tabs
            ),
            .tab(.library)
        )
        XCTAssertEqual(
            coordinator.shellTarget(
                activeTab: .home,
                showsSettings: true,
                visibleTabs: tabs
            ),
            .settings
        )

        coordinator.beginModal(from: .library, shellTarget: .tab(.library))
        coordinator.activate(.settings)
        XCTAssertEqual(
            coordinator.endModal(),
            PlinxTVFocusRestoration(
                contentRegion: .library,
                shellTarget: .tab(.library)
            )
        )
    }

    @MainActor
    func test_focusCoordinator_remembersOnlyAvailableContentTargets() {
        let coordinator = PlinxTVFocusCoordinator()
        coordinator.rememberContentTarget("second", in: .library)

        let available: String? = coordinator.rememberedContentTarget(
            in: .library,
            availableIDs: ["first", "second"]
        )
        let removed: String? = coordinator.rememberedContentTarget(
            in: .library,
            availableIDs: ["first"]
        )

        XCTAssertEqual(available, "second")
        XCTAssertNil(removed)
    }
}

#if os(tvOS)
final class HomeVerticalFocusRoutingTests: XCTestCase {

    func test_heroSelectionKeepsTheFocusedHomeItem() {
        XCTAssertEqual(
            HomeHeroSelection.resolvedMediaID(
                currentID: "bluey",
                availableIDs: ["kpop", "bluey", "barry"]
            ),
            "bluey"
        )
    }

    func test_heroSelectionFallsBackWhenTheFocusedItemLeavesHome() {
        XCTAssertEqual(
            HomeHeroSelection.resolvedMediaID(
                currentID: "stale-library-item",
                availableIDs: ["kpop", "bluey"]
            ),
            "kpop"
        )
    }

    func test_heroSelectionIsNilWhenHomeHasNoPlayableItems() {
        XCTAssertNil(HomeHeroSelection.resolvedMediaID(currentID: "stale", availableIDs: []))
    }

    func test_nextRoute_returnsNavigationWhenMovingUpFromTopRow() {
        XCTAssertEqual(
            HomeVerticalFocusRouting.nextRoute(direction: .up, fromRow: 0, rowCount: 3),
            .navigation
        )
    }

    func test_nextRoute_returnsPreviousRowFirstItemWhenMovingUp() {
        XCTAssertEqual(
            HomeVerticalFocusRouting.nextRoute(direction: .up, fromRow: 2, rowCount: 4),
            .card(row: 1, item: 0)
        )
    }

    func test_nextRoute_returnsNextRowFirstItemWhenMovingDown() {
        XCTAssertEqual(
            HomeVerticalFocusRouting.nextRoute(direction: .down, fromRow: 1, rowCount: 4),
            .card(row: 2, item: 0)
        )
    }

    func test_nextRoute_returnsUnchangedWhenMovingDownFromLastRow() {
        XCTAssertEqual(
            HomeVerticalFocusRouting.nextRoute(direction: .down, fromRow: 2, rowCount: 3),
            .unchanged
        )
    }
}
#endif
