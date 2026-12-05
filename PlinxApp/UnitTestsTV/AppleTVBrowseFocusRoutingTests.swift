import XCTest
import PlinxUI
@testable import Plinx

final class AppleTVBrowseFocusRoutingTests: XCTestCase {
    func test_shellUsesBrandOnlyOnHome() {
        XCTAssertEqual(
            PlinxTVShellLeadingIdentity.resolve(
                showsSettings: false,
                activeTab: .home,
                libraryTitle: nil
            ),
            .brand
        )

        XCTAssertEqual(
            PlinxTVShellLeadingIdentity.resolve(
                showsSettings: false,
                activeTab: .library,
                libraryTitle: "YouTube Videos"
            ),
            .title("YouTube Videos")
        )

        guard case .title = PlinxTVShellLeadingIdentity.resolve(
            showsSettings: true,
            activeTab: .home,
            libraryTitle: nil
        ) else {
            return XCTFail("Settings must replace the Home brand with a contextual title")
        }
    }

    func test_settingsActionOwnsSelectionWhileSettingsIsVisible() throws {
        let tabs = KidsMainTabPicker.TabItem.mainTabs(includeSettings: true)
        let home = try XCTUnwrap(tabs.first(where: { $0.id == "home" }))
        let settings = try XCTUnwrap(tabs.first(where: { $0.id == "settings" }))

        XCTAssertFalse(home.isSelected(selectedTab: .home, selectedAction: .settings))
        XCTAssertTrue(settings.isSelected(selectedTab: .home, selectedAction: .settings))
        XCTAssertTrue(home.isSelected(selectedTab: .home, selectedAction: nil))
        XCTAssertFalse(settings.isSelected(selectedTab: .home, selectedAction: nil))
    }

    @MainActor
    func test_shellFocusAlwaysResolvesFromActiveDestination() {
        let coordinator = PlinxTVFocusCoordinator()
        let tabs = KidsMainTabPicker.TabItem.mainTabs(
            showSearchInMainNavigation: true,
            includeSettings: true
        )

        XCTAssertEqual(
            coordinator.shellTarget(
                activeTab: .home,
                showsSettings: false,
                visibleTabs: tabs
            ),
            .tab(.home)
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
    }

    func test_contentFocusFallback_isNilWhenARegionHasNoFocusableItems() {
        XCTAssertNil(
            PlinxTVFocusCoordinator.resolvedContentID(
                currentID: "removed",
                availableIDs: [String](),
                preferredID: "also-removed"
            )
        )
    }

    func test_settingsToTabDecisionClosesWithoutResettingSavedNavigation() {
        let decision = RootTabSelectionPolicy.decision(
            isSettingsPresented: true,
            currentTab: .home,
            selectedTab: .library
        )

        XCTAssertEqual(decision.destination, .library)
        XCTAssertTrue(decision.closesSettings)
        XCTAssertFalse(decision.resetsNavigationStack)
    }

    func test_settingsFocusStyleUsesStableScaleAndDarkAccentCue() {
        let style = PlinxFocusSurfaceStyle.tvSettings(cornerRadius: 20)

        XCTAssertEqual(style.focusedScale, 1)
        XCTAssertEqual(style.cornerRadius, 20)
        XCTAssertEqual(style.focusedFillOpacity, 0.14)
        XCTAssertEqual(style.resolvedScale(isFocused: true, reduceMotion: false), 1)
    }

    func test_headerReturnTarget_keepsCurrentVisibleTab() {
        let tabs = KidsMainTabPicker.TabItem.mainTabs(
            showSearchInMainNavigation: true,
            includeSettings: true
        )

        XCTAssertEqual(
            HeaderFocusOrder.returnTarget(currentTab: .library, visibleTabs: tabs),
            .library
        )
    }

    func test_headerReturnTarget_fallsBackToFirstRealTabWhenHomeIsMissing() {
        let tabs = KidsMainTabPicker.TabItem.mainTabs(showSearchInMainNavigation: true)
            .filter { $0.tab != .home }

        XCTAssertEqual(
            HeaderFocusOrder.returnTarget(currentTab: .home, visibleTabs: tabs),
            .library
        )
    }

    func test_upFromFirstHomeRow_routesToNavigation() {
        XCTAssertEqual(
            HomeVerticalFocusRouting.nextRoute(direction: .up, fromRow: 0, rowCount: 3),
            .navigation
        )
    }

    func test_verticalHomeMovement_targetsFirstCardInAdjacentRow() {
        XCTAssertEqual(
            HomeVerticalFocusRouting.nextRoute(direction: .down, fromRow: 0, rowCount: 3),
            .card(row: 1, item: 0)
        )
        XCTAssertEqual(
            HomeVerticalFocusRouting.nextRoute(direction: .up, fromRow: 2, rowCount: 3),
            .card(row: 1, item: 0)
        )
    }

    func test_downFromLastHomeRow_doesNotMoveFocus() {
        XCTAssertEqual(
            HomeVerticalFocusRouting.nextRoute(direction: .down, fromRow: 2, rowCount: 3),
            .unchanged
        )
    }

    func test_homeRouting_handlesSingleRowAndEmptyStates() {
        XCTAssertEqual(
            HomeVerticalFocusRouting.nextRoute(direction: .up, fromRow: 0, rowCount: 1),
            .navigation
        )
        XCTAssertEqual(
            HomeVerticalFocusRouting.nextRoute(direction: .down, fromRow: 0, rowCount: 1),
            .unchanged
        )
        XCTAssertEqual(
            HomeVerticalFocusRouting.nextRoute(direction: .down, fromRow: 0, rowCount: 0),
            .unchanged
        )
    }

    func test_sharedHeroMetrics_extendBackdropWithoutMovingContentGuide() {
        XCTAssertEqual(TvBrowseHeroMetrics.default.heightRatio, 0.408, accuracy: 0.0001)
        XCTAssertEqual(TvBrowseHeroMetrics.home.heightRatio, 0.408, accuracy: 0.0001)
        XCTAssertEqual(TvBrowseHeroMetrics.backdropHeightRatio, 0.68, accuracy: 0.0001)
        XCTAssertGreaterThan(
            TvBrowseHeroMetrics.backdropHeightRatio,
            TvBrowseHeroMetrics.default.heightRatio
        )
        XCTAssertEqual(
            TvBrowseHeroMetrics.default.backdropFadeStartLocation,
            0.6,
            accuracy: 0.0001
        )
    }

    func test_sharedHeroColumn_keepsFixedSlotsBetweenTheShellAndTheRows() {
        XCTAssertEqual(TvBrowseHeroMetrics.identityHeight, LayoutMetrics.heroLogoMaxSize.height)
        XCTAssertEqual(TvBrowseHeroMetrics.summaryLineLimit, 3)
        XCTAssertEqual(
            TvBrowseHeroMetrics.columnHeight,
            TvBrowseHeroMetrics.identityHeight
                + TvBrowseHeroMetrics.identityFactsSpacing
                + TvBrowseHeroMetrics.factsRowHeight
                + TvBrowseHeroMetrics.factsSummarySpacing
                + TvBrowseHeroMetrics.summaryHeight
        )

        // The page of a 1080-point Apple TV screen runs under the top safe area and stops at the bottom one. The
        // column ends where the hero band does, above the filter row or the first rail, and starts below the
        // shell's band at any title length.
        let topSafeArea: CGFloat = 60
        let pageHeight: CGFloat = 1080 - topSafeArea
        for metrics in [TvBrowseHeroMetrics.default, .home] {
            let columnBottom = pageHeight * metrics.heightRatio - metrics.metadataBottomPadding
            XCTAssertGreaterThanOrEqual(
                columnBottom - TvBrowseHeroMetrics.columnHeight,
                topSafeArea + PlinxTVShellMetrics.contentClearance
            )
        }
    }

    func test_sharedHeroIdentity_standsOnTheDarkSideOfTheBackdrop() {
        let pageWidth: CGFloat = 1920
        let identityWidth = TvBrowseHeroMetrics.identityWidth(pageWidth: pageWidth)

        // A name wraps in the same box a logo fills, which ends before the artwork begins.
        XCTAssertEqual(identityWidth, LayoutMetrics.heroLogoMaxSize.width)
        XCTAssertLessThanOrEqual(
            LayoutMetrics.tvContentEdgeInset + identityWidth,
            TvBrowseHeroMetrics.backdropLeadingEdge(pageWidth: pageWidth)
        )
        XCTAssertLessThan(identityWidth, TvBrowseHeroMetrics.columnWidth(pageWidth: pageWidth))

        // A narrower page still keeps the identity off the artwork.
        let narrowPageWidth: CGFloat = 1280
        XCTAssertLessThanOrEqual(
            LayoutMetrics.tvContentEdgeInset + TvBrowseHeroMetrics.identityWidth(pageWidth: narrowPageWidth),
            TvBrowseHeroMetrics.backdropLeadingEdge(pageWidth: narrowPageWidth) + 0.001
        )
    }

    /// The hero draws a title's ratings on its facts line with the row every title surface uses (`MediaRatingsLine`):
    /// a source's mark fits the line's fixed slot, and the ratings space like the facts before them.
    func test_sharedHeroRatings_fitTheFactsLine() {
        XCTAssertEqual(MediaRatingsLine.defaultIconHeight, 22)
        XCTAssertLessThanOrEqual(MediaRatingsLine.defaultIconHeight, TvBrowseHeroMetrics.factsRowHeight)
        XCTAssertEqual(MediaRatingsLine.defaultSpacing, TvBrowseHeroMetrics.factsItemSpacing)
        XCTAssertEqual(TvBrowseHeroMetrics.factsItemSpacing, MediaFactsLine.itemSpacing)
    }

    func test_shellIdentity_startsOnTheContentEdge() {
        let safeAreaEdge = LayoutMetrics.tvContentEdgeInset

        // The shell's header stands on the safe area: its title needs no padding, and Home's lockup gives back the
        // inset its mark has in it, so the mark's left edge stands on the content edge.
        XCTAssertEqual(
            PlinxTVShellMetrics.identityLeadingPadding(for: .title("Library"), headerLeadingEdge: safeAreaEdge),
            0
        )
        XCTAssertEqual(
            PlinxTVShellMetrics.identityLeadingPadding(for: .brand, headerLeadingEdge: safeAreaEdge),
            -PlinxTVShellMetrics.brandMarkInset,
            accuracy: 0.001
        )
        XCTAssertGreaterThan(PlinxTVShellMetrics.brandMarkInset, 0)

        // A header set in by its container still puts its identity on the content edge.
        XCTAssertEqual(
            PlinxTVShellMetrics.identityLeadingPadding(for: .title("Library"), headerLeadingEdge: 150),
            safeAreaEdge - 150
        )
    }

    func test_removedFocusedItem_fallsBackToNearestSibling() {
        XCTAssertEqual(
            PlinxTVFocusCoordinator.resolvedContentID(
                currentID: "b",
                previousIDs: ["a", "b", "c"],
                availableIDs: ["a", "c"]
            ),
            "c"
        )
    }

    func test_pushedPageFirstContent_takesBackFocusOnlyJustAfterAppearing() {
        let appeared = ContinuousClock.now
        var firstFocus = PlinxTVPageFirstFocus()
        // Nothing moves before the page has appeared.
        XCTAssertFalse(firstFocus.allowsHandOff(isBackFocused: true, at: appeared))

        firstFocus.pageAppeared(at: appeared)
        let quickly = appeared.advanced(by: .milliseconds(400))
        XCTAssertTrue(firstFocus.allowsHandOff(isBackFocused: true, at: quickly))
        // Content arriving later never takes the focus from Back, which the child may be about to select.
        XCTAssertFalse(
            firstFocus.allowsHandOff(
                isBackFocused: true,
                at: appeared.advanced(by: PlinxTVPageFirstFocus.handOffWindow + .milliseconds(1))
            )
        )
        // Only Back's focus moves: never the shell's or the content's.
        XCTAssertFalse(firstFocus.allowsHandOff(isBackFocused: false, at: quickly))

        // Once an item has had the focus, arriving content leaves the focus where the child put it.
        firstFocus.contentFocused()
        XCTAssertFalse(firstFocus.allowsHandOff(isBackFocused: true, at: quickly))
    }

    /// A Discover placeholder card draws a bar for each label line the loaded card draws, so a rail or the Seerr grid
    /// is as tall while it loads as after.
    func test_discoverPlaceholderCards_drawTheLoadedCardsLabelLines() {
        let title = DiscoverRailPlaceholder.CardLabels.seerrTitle.cardPlaceholder(shape: .poster, width: 213)
        XCTAssertTrue(title.showsStatus)
        XCTAssertEqual(title.metadataLineCount, 1)

        let video = DiscoverRailPlaceholder.CardLabels.youtarrVideo.cardPlaceholder(shape: .landscape, width: 420)
        XCTAssertTrue(video.showsStatus)
        XCTAssertEqual(video.metadataLineCount, 2)

        let channel = DiscoverRailPlaceholder.CardLabels.youtarrChannel.cardPlaceholder(
            shape: .poster,
            width: 220,
            artworkHeight: 220
        )
        XCTAssertFalse(channel.showsStatus)
        XCTAssertEqual(channel.metadataLineCount, 1)
        XCTAssertEqual(channel.artworkHeight, 220)
    }

    func test_recommendationsAddDiscoveryWhenOnlyContinueWatchingExists() {
        let continueWatching = Hub(
            id: "hub.inProgress",
            title: "Continue Watching",
            items: [collection("continue")]
        )

        XCTAssertTrue(
            LibraryRecommendationFallbackPolicy.needsDiscoveryHub([continueWatching])
        )
    }

    func test_recommendationsKeepARealPlexDiscoveryHub() {
        let continueWatching = Hub(
            id: "hub.inProgress",
            title: "Continue Watching",
            items: [collection("continue")]
        )
        let topRated = Hub(
            id: "hub.topRated",
            title: "Top Rated",
            items: [collection("top")]
        )

        XCTAssertFalse(
            LibraryRecommendationFallbackPolicy.needsDiscoveryHub([continueWatching, topRated])
        )
    }

    func test_discoveryCandidatesExcludeExistingItemsAndPreserveOrder() {
        let existing = Hub(
            id: "hub.inProgress",
            title: "Continue Watching",
            items: [collection("existing")]
        )
        let candidates = [
            collection("existing"),
            collection("new-1"),
            collection("new-1"),
            collection("new-2")
        ]

        let result = LibraryRecommendationFallbackPolicy.discoveryItems(
            from: candidates,
            excluding: [existing]
        )

        XCTAssertEqual(result.map(\.id), ["new-1", "new-2"])
    }

    /// Every Apple TV card grid (pushed pages, the library's Browse and Collections tabs) runs from one content edge to
    /// the other, with cards no smaller than a rail's, the rail's gap between columns, and the focus halo added between
    /// rows.
    func test_tvCardGrid_fillsTheWidthBetweenTheContentEdges() {
        let width = 1920 - 2 * LayoutMetrics.tvContentEdgeInset

        for layout in [MediaCarousel.Layout.portrait, .landscape] {
            let grid = PlinxTVPageGridLayout(availableWidth: width, layout: layout)
            let count = CGFloat(grid.columnCount)
            let used = count * grid.cardWidth + (count - 1) * grid.spacing

            XCTAssertEqual(grid.columnCount, layout == .landscape ? 5 : 7)
            XCTAssertEqual(grid.spacing, LayoutMetrics.railSpacing(for: layout))
            XCTAssertEqual(grid.rowSpacing, grid.spacing + PlinxCardMetrics.focusHalo)
            XCTAssertGreaterThanOrEqual(grid.cardWidth, LayoutMetrics.cardSize(for: layout, sizeClass: nil).width)
            XCTAssertLessThanOrEqual(used, width)
            XCTAssertGreaterThan(used, width - count, "The columns end within a point per column of the edge")
            XCTAssertGreaterThan(grid.spacing, PlinxCardMetrics.focusHalo, "Room for a focused card's ring and scale")
            XCTAssertEqual(grid.columns.count, grid.columnCount)
        }
    }

    /// Before its width is measured a pushed page's grid draws one column of a rail's card, so its first card can take
    /// focus on arrival.
    func test_tvCardGrid_drawsOneRailCardColumnBeforeItIsMeasured() {
        let grid = PlinxTVPageGridLayout(availableWidth: 0, layout: .portrait)

        XCTAssertEqual(grid.columnCount, 1)
        XCTAssertEqual(grid.cardWidth, LayoutMetrics.cardSize(for: .portrait, sizeClass: nil).width)
    }

    func test_tvCardGrid_keepsOneColumnWhenNarrowerThanACard() {
        let grid = PlinxTVPageGridLayout(availableWidth: 120, targetWidth: 200, spacing: 28)

        XCTAssertEqual(grid.columnCount, 1)
        XCTAssertEqual(grid.cardWidth, 120)
    }

    private func collection(_ id: String) -> MediaDisplayItem {
        .collection(
            CollectionMediaItem(
                id: id,
                key: "/library/collections/\(id)/children",
                guid: "plex://collection/\(id)",
                type: .collection,
                title: id,
                summary: nil,
                thumbPath: nil,
                childCount: nil,
                minYear: nil,
                maxYear: nil,
                server: ServerIdentity(provider: .plex, id: "test-server")
            )
        )
    }

    /// The metrics of the one artwork frame (`PlinxTVTitleArtworkFrame`) that Home's and a library's hero and both
    /// title pages draw a title's artwork with: the trailing 62% of the page plus its overscan, and the title pages'
    /// bottom fade where Home's hero fades.
    func test_titleArtworkMetrics_coverTheTrailingPageAndShareTheHeroFade() {
        let pageWidth: CGFloat = 1920
        let artworkWidth = TvBrowseHeroMetrics.backdropArtworkWidth(pageWidth: pageWidth)
        let leadingEdge = TvBrowseHeroMetrics.backdropLeadingEdge(pageWidth: pageWidth)

        // The trailing 62% of the page, and 48 points on each side for the overscan.
        XCTAssertEqual(artworkWidth, 1190.4 + 96, accuracy: 0.001)
        XCTAssertEqual(leadingEdge, 681.6, accuracy: 0.001)
        // Shifted by its overscan, the artwork still runs past the trailing edge, so the base never shows there.
        XCTAssertEqual(
            leadingEdge + artworkWidth,
            pageWidth + TvBrowseHeroMetrics.backdropTrailingOverscan,
            accuracy: 0.001
        )
        XCTAssertGreaterThan(TvBrowseHeroMetrics.backdropTrailingOverscan, 0)

        // The title pages fade their artwork out towards the bottom where Home's hero does.
        XCTAssertEqual(
            PlinxTVTitlePageMetrics.artworkBottomFadeStartLocation,
            TvBrowseHeroMetrics.default.backdropFadeStartLocation
        )
    }

    /// Seerr cards keep their placeholder and title tile; the Seerr title page's backdrop draws nothing but its loaded
    /// image, so the page's own background shows until it arrives and when there is none.
    func test_seerrArtworkStandIn_keepsCardsAndLeavesTheTitlePageBackdropEmpty() {
        // A card or poster, the default: a placeholder while loading, the title tile when there is no image.
        XCTAssertEqual(
            SeerrArtworkStandIn.resolve(hasFailed: false, showsTitleTile: true, showsPlaceholder: true),
            .placeholder
        )
        XCTAssertEqual(
            SeerrArtworkStandIn.resolve(hasFailed: true, showsTitleTile: true, showsPlaceholder: true),
            .titleTile
        )
        XCTAssertTrue(SeerrArtworkImage(url: nil, title: "Pebble Patrol").showsPlaceholder)

        // The iPhone and iPad title page's backdrop: a quiet placeholder, loading or not.
        XCTAssertEqual(
            SeerrArtworkStandIn.resolve(hasFailed: false, showsTitleTile: false, showsPlaceholder: true),
            .placeholder
        )
        XCTAssertEqual(
            SeerrArtworkStandIn.resolve(hasFailed: true, showsTitleTile: false, showsPlaceholder: true),
            .placeholder
        )

        // The Apple TV title page's backdrop: nothing while it loads, and nothing when there is no image.
        XCTAssertEqual(
            SeerrArtworkStandIn.resolve(hasFailed: false, showsTitleTile: false, showsPlaceholder: false),
            .nothing
        )
        XCTAssertEqual(
            SeerrArtworkStandIn.resolve(hasFailed: true, showsTitleTile: false, showsPlaceholder: false),
            .nothing
        )
    }

    /// Which Recommended hubs get the See all card on Apple TV: a server row and a Plinx row with titles do, even when
    /// the server reports no more items than the rail shows; a merged row (no server to page) and an empty Plinx row
    /// do not. The rule is the one iPhone and iPad follow for the row's View all (`Hub.canOpenDetail`), and the card
    /// keeps the iPhone and iPad View all identifier for the same hub.
    func test_libraryRecommendedRail_seeAllCardOnlyForHubsWithAPage() {
        let server = ServerIdentity(provider: .plex, id: "test-server")
        let items = [collection("one")]
        let serverRow = Hub(
            id: "recommended-1", key: "/hubs/sections/1/recommended", hubKey: nil, title: "Recommended",
            size: 1, more: false, items: items, server: server
        )
        let ownRow = Hub(
            id: "plinx.discovery.watchAgain", key: "", hubKey: nil, title: "Watch Again",
            size: 1, more: false, items: items, server: server
        )
        let mergedRow = Hub(
            id: "merged", key: "/hubs/merged", hubKey: nil, title: "Merged",
            size: 1, more: true, items: items, server: nil
        )
        let emptyOwnRow = Hub(
            id: "plinx.discovery.empty", key: "", hubKey: nil, title: "Empty",
            size: 0, more: false, items: [], server: server
        )

        XCTAssertTrue(LibraryTVRailLayout.showsSeeAllCard(for: serverRow))
        XCTAssertTrue(LibraryTVRailLayout.showsSeeAllCard(for: ownRow))
        XCTAssertFalse(LibraryTVRailLayout.showsSeeAllCard(for: mergedRow), "A merged row has no server to page")
        XCTAssertFalse(LibraryTVRailLayout.showsSeeAllCard(for: emptyOwnRow))
        for hub in [serverRow, ownRow, mergedRow, emptyOwnRow] {
            XCTAssertEqual(LibraryTVRailLayout.showsSeeAllCard(for: hub), hub.canOpenDetail)
        }

        XCTAssertEqual(LibraryHubIdentifiers.viewAll(hubID: serverRow.id), "library.hub.viewAll.recommended-1")
        XCTAssertEqual(LibraryHubIdentifiers.title(hubID: serverRow.id), "library.hub.title.recommended-1")
    }

    /// The See all card is exactly as large as its rail's card artwork, poster or landscape, so it stands where the
    /// next card would and its top lines up with theirs.
    func test_libraryRecommendedRail_seeAllCardMatchesTheCardArtwork() {
        for layout in [MediaCarousel.Layout.portrait, .landscape] {
            let shape: PlinxCardShape = layout == .landscape ? .landscape : .poster
            let width = LayoutMetrics.cardSize(for: layout, sizeClass: nil).width

            XCTAssertEqual(LibraryTVRailLayout.cardShape(for: layout), shape)
            XCTAssertEqual(LibraryTVRailLayout.cardWidth(for: layout), width)
            XCTAssertEqual(
                LibraryTVRailLayout.seeAllArtworkSize(for: layout),
                CGSize(width: width, height: shape.artworkHeight(forWidth: width))
            )
        }
    }

    /// A library's Collections has no hero by design, so its band gives its room to the chips and the grid; the other
    /// tabs keep their band while their rows load, so the chips never move.
    @MainActor
    func test_libraryHeroBand_givesWayOnlyOnCollections() {
        XCTAssertFalse(PlinxLibraryDetailView.reservesHeroBand(on: .collections))
        for tab in [LibraryDetailTab.recommended, .browse, .playlists] {
            XCTAssertTrue(PlinxLibraryDetailView.reservesHeroBand(on: tab), "\(tab)")
        }
    }
}
