import XCTest

final class AppleTVInteractionUITests: XCTestCase {
    func test_signIn_usesWhiteLockupForContrast() {
        let app = launch(screen: "signIn")
        let logo = app.images["signIn.logo.fullColor"]

        XCTAssertTrue(logo.waitForExistence(timeout: 8))
        XCTAssertEqual(logo.value as? String, "BrandLockupWhite")
    }

    /// Account setup opens on the welcome portal; Continue leads to Plex and Jellyfin as two equal options, and the
    /// Plex QR code comes after choosing Plex. Menu goes back a step.
    func test_accountSetup_welcomeThenProviderChoiceBeforePlexSignIn() {
        let app = launch(screen: "accountSetup")
        let continueButton = app.descendants(matching: .any)["signIn.primaryButton"]
        let demo = app.descendants(matching: .any)["signIn.demoButton"]

        assertFocused(continueButton)
        XCTAssertFalse(app.buttons["provider.plex"].exists, "The provider choice comes after Continue")
        XCUIRemote.shared.press(.down)
        assertFocused(demo)
        XCUIRemote.shared.press(.up)
        assertFocused(continueButton)
        capture(name: "tvOS-sign-in-welcome")

        XCUIRemote.shared.press(.select)
        let plex = app.buttons["provider.plex"]
        let jellyfin = app.buttons["provider.jellyfin"]
        XCTAssertTrue(plex.waitForExistence(timeout: 10), "Continue should open the provider choice")
        assertFocused(plex)
        XCTAssertTrue(jellyfin.exists, "Jellyfin should be offered beside Plex")
        XCTAssertFalse(app.descendants(matching: .any)["signIn.refreshButton"].exists)
        XCTAssertFalse(app.buttons["providerSelection.cancel"].exists, "First launch cannot be abandoned")
        // Focus enlarges a plate slightly, so each one is measured while the other has focus.
        let unfocusedJellyfin = jellyfin.frame.size
        XCUIRemote.shared.press(.down)
        assertFocused(jellyfin)
        let unfocusedPlex = plex.frame.size
        XCTAssertEqual(unfocusedPlex.width, unfocusedJellyfin.width, accuracy: 1, "Plex and Jellyfin weigh the same")
        XCTAssertEqual(unfocusedPlex.height, unfocusedJellyfin.height, accuracy: 1, "Plex and Jellyfin weigh the same")
        XCUIRemote.shared.press(.up)
        assertFocused(plex)
        capture(name: "tvOS-provider-choice")

        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(continueButton.waitForExistence(timeout: 10), "Menu should go back to the welcome portal")
        assertFocused(continueButton)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(plex.waitForExistence(timeout: 10))
        assertFocused(plex)

        XCUIRemote.shared.press(.select)
        XCTAssertTrue(
            app.descendants(matching: .any)["signIn.refreshButton"].waitForExistence(timeout: 10),
            "Choosing Plex should open the Plex sign-in portal"
        )
        capture(name: "tvOS-plex-sign-in-after-provider-choice")
    }

    func test_signIn_remoteReachesDemoLibraryEntry() {
        let app = launch(screen: "signIn")
        let refresh = app.descendants(matching: .any)["signIn.refreshButton"]
        let demo = app.descendants(matching: .any)["signIn.demoButton"]

        assertFocused(refresh)
        XCUIRemote.shared.press(.down)
        assertFocused(demo)
        XCUIRemote.shared.press(.up)
        assertFocused(refresh)
    }

    func test_rootBrowse_remoteCanReturnToHeaderAndBackToFirstContent() {
        let app = launch(screen: "appleTVBrowseFocus")
        let home = app.buttons["main.tab.home"]
        let firstCard = app.buttons["home.card.fixture.0"]
        let secondCard = app.buttons["home.card.fixture.1"]

        assertFocused(home)
        XCUIRemote.shared.press(.down)
        assertFocused(firstCard)
        capture(name: "tvOS-4K-home-focused-artwork")
        XCUIRemote.shared.press(.right)
        assertFocused(secondCard)
        XCUIRemote.shared.press(.up)
        assertFocused(home)
        XCUIRemote.shared.press(.down)
        assertFocused(firstCard)
    }

    func test_rootBrowse_reduceMotionKeepsRingWithoutScalingArtwork() {
        let app = launch(screen: "appleTVBrowseFocus", reduceMotion: true)
        let firstCard = app.buttons["home.card.fixture.0"]
        let secondCard = app.buttons["home.card.fixture.1"]

        XCUIRemote.shared.press(.down)
        assertFocused(firstCard)
        // The four-point ring sits fully outside the artwork, expanding each
        // focused dimension by eight points. Reduce Motion must add no scale.
        XCTAssertEqual(firstCard.frame.width - secondCard.frame.width, 8, accuracy: 2)
        XCTAssertEqual(firstCard.frame.height - secondCard.frame.height, 8, accuracy: 2)
        capture(name: "tvOS-4K-home-focused-artwork-reduce-motion")
    }

    func test_libraryRoot_upTargetsLibrary_andDownRestoresFirstLibrary() {
        let app = launch(screen: "appleTVBrowseFocus")
        let home = app.buttons["main.tab.home"]
        let library = app.buttons["main.tab.library"]
        let firstLibrary = app.buttons["library.tile.0"]

        assertFocused(home)
        XCUIRemote.shared.press(.right)
        assertFocused(library)
        XCUIRemote.shared.press(.select)
        XCUIRemote.shared.press(.down)
        assertFocused(firstLibrary)
        capture(name: "tvOS-4K-library-focused-tile")
        XCUIRemote.shared.press(.up)
        assertFocused(library)
        XCUIRemote.shared.press(.down)
        assertFocused(firstLibrary)
    }

    func test_switchingFromLibraryBackHome_downAlwaysRestoresHomeContent() {
        let app = launch(screen: "appleTVBrowseFocus")
        let home = app.buttons["main.tab.home"]
        let library = app.buttons["main.tab.library"]
        let firstLibrary = app.buttons["library.tile.0"]
        let firstHomeCard = app.buttons["home.card.fixture.0"]
        let shellTitle = app.staticTexts["tv.shell.context.title"]

        assertFocused(home)
        XCUIRemote.shared.press(.right)
        assertFocused(library)
        XCUIRemote.shared.press(.select)
        XCTAssertEqual(shellTitle.label, "Library")
        XCUIRemote.shared.press(.down)
        assertFocused(firstLibrary)
        XCUIRemote.shared.press(.up)
        assertFocused(library)

        XCUIRemote.shared.press(.left)
        assertFocused(home)
        XCUIRemote.shared.press(.select)
        assertFocused(home)
        XCTAssertFalse(shellTitle.exists, "Only Home should render the Plinx brand in the shell's leading slot")
        XCUIRemote.shared.press(.down)
        assertFocused(firstHomeCard)
    }

    func test_repeatedTabSwitches_keepSelectionFocusAndVisibleContentAligned() {
        let app = launch(screen: "appleTVBrowseFocus")
        let home = app.buttons["main.tab.home"]
        let library = app.buttons["main.tab.library"]
        let firstHomeCard = app.buttons["home.card.fixture.0"]
        let firstLibrary = app.buttons["library.tile.0"]

        for _ in 0..<2 {
            XCUIRemote.shared.press(.right)
            assertFocused(library)
            XCUIRemote.shared.press(.select)
            assertFocused(library)
            XCUIRemote.shared.press(.down)
            assertFocused(firstLibrary)
            XCUIRemote.shared.press(.up)
            assertFocused(library)

            XCUIRemote.shared.press(.left)
            assertFocused(home)
            XCUIRemote.shared.press(.select)
            assertFocused(home)
            XCUIRemote.shared.press(.down)
            assertFocused(firstHomeCard)
            XCUIRemote.shared.press(.up)
            assertFocused(home)
        }
    }

    func test_emptyBrowse_downStaysInHeader() {
        let app = launch(screen: "appleTVBrowseFocusEmpty")
        let home = app.buttons["main.tab.home"]

        assertFocused(home)
        XCUIRemote.shared.press(.down)
        assertFocused(home)
        XCTAssertTrue(app.staticTexts["browse.fixture.empty"].waitForExistence(timeout: 5))
    }

    func test_libraryDetail_downVisitsFilterThenMedia_andUpReversesRoute() {
        let app = launch(screen: "appleTVLibraryDetailFocus")
        let library = app.buttons["main.tab.library"]
        let filter = app.buttons["library.detail.filter.recommended"]
        let firstCard = app.buttons["library.detail.card.0"]

        assertFocused(library)
        XCUIRemote.shared.press(.down)
        assertFocused(filter)
        XCUIRemote.shared.press(.down)
        assertFocused(firstCard)
        XCUIRemote.shared.press(.up)
        assertFocused(filter)
        XCUIRemote.shared.press(.up)
        assertFocused(library)
        XCTAssertFalse(app.buttons["library.detail.back"].exists)
    }

    func test_movingAcrossHeader_doesNotSwitchTabsUntilSelect() {
        let app = launch(screen: "appleTVBrowseFocus")
        let home = app.buttons["main.tab.home"]
        let library = app.buttons["main.tab.library"]
        let firstHomeCard = app.buttons["home.card.fixture.0"]

        assertFocused(home)
        XCUIRemote.shared.press(.right)
        assertFocused(library)
        XCUIRemote.shared.press(.down)
        assertFocused(firstHomeCard)
    }

    func test_search_upTargetsSearchWithoutLibraryIntermediate_andDownRestoresField() {
        let app = launch(screen: "appleTVSearchFocus")
        let search = app.buttons["main.tab.search"]
        let library = app.buttons["main.tab.library"]
        let field = app.textFields["search.fixture.field"]
        let history = app.staticTexts["focus.fixture.shellHistory"]

        assertFocused(search)
        XCUIRemote.shared.press(.down)
        assertFocused(field)
        capture(name: "tvOS-4K-search-dark-field")
        XCUIRemote.shared.press(.up)
        assertFocused(search)
        XCTAssertFalse(library.hasFocus)
        XCTAssertTrue(history.waitForExistence(timeout: 2))
        XCTAssertFalse(
            ((history.value as? String) ?? history.label).contains("library"),
            "Search-to-header handoff must not expose Library as an intermediate focus target: \(history.value ?? history.label)"
        )

        XCUIRemote.shared.press(.down)
        assertFocused(field)
    }

    /// Settings opens with focus on the selected sidebar row, Kids and content.
    func test_settings_hasDeterministicFirstFocus() {
        let app = launch(screen: "settings")
        assertFocused(app.buttons["settings.section.kids"], timeout: 8)
        XCTAssertFalse(app.buttons["settings.close"].exists)
        XCTAssertTrue(app.buttons["settings.rating.movie"].waitForExistence(timeout: 8))
        capture(name: "tvOS-4K-settings-focused-row")
    }

    func test_youtarrSettings_usesDarkSingleSurfaceEntryRows() {
        let app = launch(screen: "settings")
        let kids = app.buttons["settings.section.kids"]
        let requests = app.buttons["settings.section.requests"]
        assertFocused(kids, timeout: 8)

        for _ in 0..<8 where !requests.hasFocus {
            XCUIRemote.shared.press(.down)
        }
        assertFocused(requests)
        XCUIRemote.shared.press(.right)
        let youtarr = app.buttons["settings.youtarr"]
        assertFocused(youtarr, timeout: 8)
        XCUIRemote.shared.press(.select)

        let baseURL = app.textFields["youtarr.settings.baseURL.field"]
        XCTAssertTrue(baseURL.waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["settings.breadcrumb"].exists || app.otherElements["settings.breadcrumb"].exists)
        if !baseURL.hasFocus {
            XCUIRemote.shared.press(.down)
        }
        assertFocused(baseURL)
        capture(name: "tvOS-4K-youtarr-dark-single-surface-fields")
    }

    /// Up from the first sidebar row reaches the selected Settings header action; Down from the header returns to the
    /// selected sidebar row.
    func test_settings_upAndDownMovesBetweenContentAndPersistentHeader() {
        let app = launch(screen: "settingsNavigation")
        let kids = app.buttons["settings.section.kids"]
        let settings = app.buttons["main.tab.settings"]

        assertFocused(kids, timeout: 8)
        XCTAssertEqual(app.staticTexts["tv.shell.context.title"].label, "Settings")
        XCUIRemote.shared.press(.up)
        assertFocused(settings)
        XCUIRemote.shared.press(.down)
        assertFocused(kids)
    }

    func test_settings_headerTabClosesAndRestoresDestinationFocus() {
        let app = launch(screen: "settingsNavigation")
        let kids = app.buttons["settings.section.kids"]
        let settings = app.buttons["main.tab.settings"]
        let home = app.buttons["main.tab.home"]

        assertFocused(kids, timeout: 8)
        XCUIRemote.shared.press(.up)
        assertFocused(settings)
        move(.left, count: 3)
        assertFocused(home)
        XCUIRemote.shared.press(.select)

        XCTAssertTrue(app.staticTexts["settings.fixture.closed"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["settings.fixture.destination.home"].exists)
        XCTAssertFalse(app.buttons["settings.close"].exists)
        assertFocused(home)

        XCUIRemote.shared.press(.down)
        assertFocused(app.buttons["settings.fixture.restored.home"])
    }

    /// Menu on a subpage pops one page; Menu on a section's first page moves focus to the sidebar; Menu in the
    /// sidebar closes Settings.
    func test_settings_menuPopsSubpageBeforeClosingRoot() {
        let app = launch(screen: "settingsNavigation")
        let kids = app.buttons["settings.section.kids"]
        let movieRating = app.buttons["settings.rating.movie"]

        assertFocused(kids, timeout: 8)
        XCUIRemote.shared.press(.right)
        assertFocused(movieRating, timeout: 8)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(
            app.descendants(matching: .any)["settings.rating.screen"]
                .waitForExistence(timeout: 8)
        )
        XCTAssertTrue(app.buttons["settings.back"].exists)
        capture(name: "tvOS-4K-settings-subpage-back")

        XCUIRemote.shared.press(.menu)
        assertFocused(movieRating, timeout: 8)
        XCTAssertFalse(app.staticTexts["settings.fixture.closed"].exists)

        XCUIRemote.shared.press(.menu)
        assertFocused(kids, timeout: 8)
        XCTAssertFalse(app.staticTexts["settings.fixture.closed"].exists)

        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(
            app.staticTexts["settings.fixture.closed"].waitForExistence(timeout: 8)
        )
    }

    /// Moving down the sidebar previews each section in the detail column; Right enters it.
    func test_settings_sidebarSelectsSectionsAndRightEntersTheDetail() {
        let app = launch(screen: "settingsNavigation")
        let kids = app.buttons["settings.section.kids"]
        let about = app.buttons["settings.section.about"]

        assertFocused(kids, timeout: 8)
        XCTAssertFalse(app.buttons["settings.section.downloads"].exists, "Apple TV has no Downloads section")
        for _ in 0..<10 where !about.hasFocus {
            XCUIRemote.shared.press(.down)
        }
        assertFocused(about)
        XCTAssertTrue(
            app.descendants(matching: .any)["settings.section.about.page"].waitForExistence(timeout: 8)
        )
        XCTAssertTrue(app.descendants(matching: .any)["settings.about.plinx"].exists, "Addresses show as text")
        XCUIRemote.shared.press(.right)
        assertFocused(app.buttons["settings.licenses"], timeout: 8)
        capture(name: "tvOS-4K-settings-about")
    }

    func test_playerPreparation_hasFocusedBackAction() {
        let app = launch(screen: "playerLoading")
        assertFocused(app.buttons["player.back"], timeout: 8)
        XCTAssertEqual(app.activityIndicators.count, 0)
    }

    func test_parentalGate_selectEntersDigit_deleteRemovesIt_andInvalidUnlockStaysGated() {
        let app = launch(screen: "parentalGate")
        let entry = app.staticTexts["parentalGate.numberEntry"]
        let one = app.buttons["parentalGate.key.1"]
        let settings = app.buttons["main.tab.settings"]
        let library = app.buttons["main.tab.library"]
        let history = app.staticTexts["focus.fixture.shellHistory"]
        let logo = app.images["parentalGate.logo"]
        let shellTitle = app.staticTexts["tv.shell.context.title"]
        let unlock = app.buttons["parentalGate.unlock"]

        XCTAssertTrue(one.waitForExistence(timeout: 8))
        XCTAssertTrue(entry.waitForExistence(timeout: 8))
        XCTAssertEqual(logo.value as? String, "BrandLockupStackedOnLight")
        XCTAssertEqual(shellTitle.value as? String, "darkOnBrandGradient")
        XCTAssertEqual(unlock.value as? String, "darkBrandPrimaryWithGradientBorder")
        XCTAssertTrue(one.hasFocus, "The first digit should receive deterministic initial focus")
        capture(name: "tvOS-4K-parental-gate-high-contrast")

        XCUIRemote.shared.press(.up)
        assertFocused(settings)
        XCTAssertFalse(library.hasFocus)
        XCTAssertTrue(history.waitForExistence(timeout: 2))
        XCTAssertFalse(
            ((history.value as? String) ?? history.label).contains("library"),
            "Parental-gate handoff must go directly to Settings"
        )
        XCUIRemote.shared.press(.down)
        assertFocused(one)

        XCUIRemote.shared.press(.select)
        XCTAssertEqual(entry.value as? String, "1")
        XCTAssertTrue(app.staticTexts["parentalGate.title"].exists)

        move(.down, count: 3)
        XCTAssertTrue(app.buttons["parentalGate.delete"].hasFocus)
        XCUIRemote.shared.press(.select)
        XCTAssertEqual(entry.value as? String, "Empty")

        move(.up, count: 3)
        XCUIRemote.shared.press(.select)
        move(.down, count: 3)
        move(.right, count: 2)
        XCTAssertTrue(app.buttons["parentalGate.unlock"].hasFocus)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(
            app.staticTexts["parentalGate.title"].exists,
            "An invalid answer must keep the parental gate open"
        )
    }

    func test_parentalGate_validMathAnswer_opensSettingsOnlyAfterUnlock() throws {
        let app = launch(screen: "parentalGate")
        let challengeElement = app.staticTexts["parentalGate.challenge"]
        XCTAssertTrue(challengeElement.waitForExistence(timeout: 8))
        let challenge = challengeElement.label
        let operands = challenge
            .split(whereSeparator: { !$0.isNumber })
            .compactMap { Int($0) }
        XCTAssertEqual(operands.count, 2)

        let answer = String(operands.reduce(1, *))
        var focusedPosition = KeyPosition(digit: 1)
        for digit in answer {
            let destination = KeyPosition(digit: try XCTUnwrap(Int(String(digit))))
            moveHorizontally(from: focusedPosition.column, to: destination.column)
            moveVertically(from: focusedPosition.row, to: destination.row)
            XCTAssertTrue(app.buttons["parentalGate.key.\(digit)"].hasFocus)
            XCUIRemote.shared.press(.select)
            focusedPosition = destination
        }

        XCTAssertTrue(app.staticTexts["parentalGate.title"].exists)
        moveHorizontally(from: focusedPosition.column, to: 2)
        moveVertically(from: focusedPosition.row, to: 3)
        XCTAssertTrue(app.buttons["parentalGate.unlock"].hasFocus)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(
            app.buttons["settings.rating.movie"].waitForExistence(timeout: 8),
            "A correct answer should reveal Settings after explicit Unlock"
        )
        XCTAssertFalse(app.staticTexts["parentalGate.title"].exists)
    }

    func test_settings_usesLargeGroupedRows_andReadableRatingChooser() {
        let app = launch(screen: "settings")
        let kids = app.buttons["settings.section.kids"]
        let movieRating = app.buttons["settings.rating.movie"]

        XCTAssertTrue(movieRating.waitForExistence(timeout: 8))
        XCTAssertGreaterThanOrEqual(movieRating.frame.height, 72)

        assertFocused(kids, timeout: 8)
        XCUIRemote.shared.press(.right)
        assertFocused(movieRating, timeout: 8)
        XCUIRemote.shared.press(.select)

        let focusedChoice = app.buttons.matching(
            NSPredicate(
                format: "identifier BEGINSWITH 'settings.rating.choice.' AND hasFocus == true"
            )
        ).firstMatch
        XCTAssertTrue(focusedChoice.waitForExistence(timeout: 8))
        XCTAssertGreaterThanOrEqual(focusedChoice.frame.height, 72)
        XCTAssertFalse(
            app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'green'")).firstMatch.exists
        )
    }

    func test_profileSwitcher_usesDarkFocusSurfaces_andThemesEveryPINControl() {
        let app = launch(screen: "profileSwitcher")
        let kids = app.buttons["profileSwitcher.profile.fixture-kids"]
        let logout = app.buttons["profileSwitcher.logout"]

        assertFocused(kids, timeout: 8)
        XCTAssertEqual(kids.value as? String, "profilePlinxSurface")
        // The header's Log Out is the Plinx destructive button.
        XCTAssertEqual(logout.value as? String, "plinxDestructive")
        // The focus surface shows (`plinxTVFocusButton` reads focus inside the button): the focused card draws
        // larger than its unfocused twin, and the scale follows the focus.
        let family = app.buttons["profileSwitcher.profile.fixture-family"]
        XCTAssertGreaterThan(kids.frame.width, family.frame.width + 3, "The focused profile card shows its focus")
        capture(name: "tvOS-4K-profile-switcher-dark-focus")
        XCUIRemote.shared.press(.right)
        assertFocused(family)
        XCTAssertGreaterThan(family.frame.width, kids.frame.width + 3, "Focus moves the focus surface with it")
        XCUIRemote.shared.press(.left)
        assertFocused(kids)

        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.descendants(matching: .any)["profileSwitcher.pin.sheet"].waitForExistence(timeout: 8))
        let keyOne = app.buttons["profileSwitcher.pin.key.1"]
        assertFocused(keyOne)
        XCTAssertGreaterThan(
            keyOne.frame.width,
            app.buttons["profileSwitcher.pin.key.2"].frame.width + 2,
            "The focused PIN key shows its focus"
        )
        XCTAssertTrue(app.buttons["profileSwitcher.pin.delete"].exists)
        // The PIN stage's Cancel is the Plinx secondary button.
        XCTAssertEqual(app.buttons["Cancel"].value as? String, "plinxSecondary")
        capture(name: "tvOS-4K-profile-pin-dark-controls")
    }

    func test_profileSwitcherModal_keepsReadableDarkCardFocus() {
        let app = launch(screen: "profileSwitcherModal")
        let kids = app.buttons["profileSwitcher.profile.fixture-kids"]

        assertFocused(kids, timeout: 8)
        XCTAssertEqual(kids.value as? String, "profilePlinxSurface")
        XCTAssertEqual(app.buttons["profileSwitcher.logout"].value as? String, "plinxDestructive")
        capture(name: "tvOS-4K-profile-switcher-modal-dark-focus")
    }

    func test_playerControls_andTrackSelection_suppressNativeWhiteFocusPlate() {
        var app = launch(screen: "playerControls")
        let playPause = app.buttons["player.control.playPause"]

        assertFocused(playPause, timeout: 8)
        XCTAssertEqual(playPause.value as? String, "darkPlinxPrimaryPlayerControl")
        XCTAssertEqual(
            app.buttons["player.control.skipMarker"].value as? String,
            "darkPlinxSkipMarkerControl"
        )
        XCTAssertEqual(
            app.buttons["player.control.audio"].value as? String,
            "darkPlinxPlayerSettingControl"
        )
        capture(name: "tvOS-4K-player-dark-controls")

        app.terminate()
        app = launch(screen: "playerTracks")
        let off = app.buttons["player.track.off"]
        assertFocused(off, timeout: 8)
        XCTAssertEqual(off.value as? String, "selectedPlinxTrack")
        capture(name: "tvOS-4K-player-dark-track-selection")
    }

    func test_longSelect_opensThemedQuickActions_withoutActivatingCard() {
        let app = launch(screen: "quickActions")
        let card = app.buttons["quickAction.fixture.card"]
        assertFocused(card, timeout: 8)

        XCUIRemote.shared.press(.select, forDuration: 0.7)
        XCTAssertTrue(app.descendants(matching: .any)["quickAction.sheet"].waitForExistence(timeout: 5))
        assertFocused(app.buttons["quickAction.option.play"])
        XCTAssertEqual(
            app.staticTexts["quickAction.fixture.shortActivationCount"].value as? String,
            "0",
            "Long Select must not also run the card's normal action"
        )
        XCTAssertTrue(app.buttons["quickAction.option.toggle-watched"].exists)
        XCTAssertTrue(app.buttons["quickAction.option.go-details"].exists)
        XCTAssertFalse(
            app.buttons.matching(NSPredicate(format: "identifier CONTAINS[c] 'download'")).firstMatch.exists
        )
        capture(name: "tvOS-4K-quick-actions-dark-focus")

        XCUIRemote.shared.press(.menu)
        assertFocused(card)
        XCTAssertFalse(app.descendants(matching: .any)["quickAction.sheet"].exists)
    }

    /// The sample library's Home: closing the quick actions menu, and leaving the page its More Info opens, both
    /// give the focus back to the card that was held, not to the first card of the row.
    func test_homeQuickActions_menuAndMoreInfoReturnToTheHeldCard() {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_MODE"] = "demo"
        app.launch()

        let first = app.buttons["home.card.continueWatching.0"]
        XCTAssertTrue(first.waitForExistence(timeout: 30), "The sample library's Home shows Continue Watching")
        XCUIRemote.shared.press(.down)
        // A card past the first screenful, which the row only builds once it scrolls there.
        let held = app.buttons["home.card.continueWatching.6"]
        for _ in 0..<10 where !(held.exists && held.hasFocus) {
            XCUIRemote.shared.press(.right)
        }
        assertFocused(held)

        let sheet = app.descendants(matching: .any)["quickAction.sheet"]
        let detail = app.descendants(matching: .any)["media.detail.screen"]
        XCUIRemote.shared.press(.select, forDuration: 1.2)
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))
        // Releasing the held Select fires neither the card nor the menu's first option.
        assertFocused(app.buttons["quickAction.option.play"])
        XCTAssertFalse(detail.exists, "The held card did not open its page")
        XCUIRemote.shared.press(.menu)
        assertFocused(held)
        XCTAssertFalse(sheet.exists)

        XCUIRemote.shared.press(.select, forDuration: 1.2)
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))
        let moreInfo = app.buttons["quickAction.option.go-details"]
        for _ in 0..<4 where !moreInfo.hasFocus {
            XCUIRemote.shared.press(.down)
        }
        assertFocused(moreInfo)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(detail.waitForExistence(timeout: 10), "More Info opens the title's page")

        XCUIRemote.shared.press(.menu)
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: detail)
        XCTAssertEqual(XCTWaiter.wait(for: [gone], timeout: 8), .completed, "Menu leaves the title's page")
        assertFocused(held, timeout: 8)
    }

    func test_libraryLoadingFixture_usesLocalizedCopyNotRawTokens() {
        let app = launch(screen: "libraryLoading")
        let recommended = app.descendants(matching: .any)["library.loading.recommended"]
        let browse = app.descendants(matching: .any)["library.loading.browse"]
        let filters = app.descendants(matching: .any)["library.loading.filters"]
        XCTAssertTrue(recommended.waitForExistence(timeout: 8))
        XCTAssertEqual(recommended.label, "Loading recommendations…")
        XCTAssertEqual(browse.label, "Loading library…")
        XCTAssertEqual(filters.label, "Loading filters…")
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'library.'")).firstMatch.exists)
    }

    private func capture(name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Discover with the Seerr fixture: My asks opens with nothing asked yet, focuses its Back button, and Menu
    /// returns to Discover instead of leaving the app.
    func test_seerrMyAsks_emptyFocusesBack_andMenuReturnsToDiscover() {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_MODE"] = "demo"
        app.launchEnvironment["PLINX_UI_TEST_SEERR"] = "fixture"
        app.launchEnvironment["PLINX_SEERR_KID_REQUESTS"] = "1"
        app.launch()

        let discover = app.buttons["main.tab.discover"]
        XCTAssertTrue(discover.waitForExistence(timeout: 30), "The sample library with Seerr shows Discover")
        for _ in 0..<6 where !discover.hasFocus {
            XCUIRemote.shared.press(.up)
            XCUIRemote.shared.press(.right)
        }
        assertFocused(discover)
        XCUIRemote.shared.press(.select)
        XCUIRemote.shared.press(.down)
        let myAsks = app.buttons["discover.myAsks"]
        XCTAssertTrue(myAsks.waitForExistence(timeout: 15))
        for _ in 0..<6 where !myAsks.hasFocus {
            XCUIRemote.shared.press(.right)
        }
        assertFocused(myAsks)
        XCUIRemote.shared.press(.select)

        let asksScreen = app.descendants(matching: .any)["asks.screen"]
        XCTAssertTrue(asksScreen.waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["asks.empty"].waitForExistence(timeout: 15))
        assertFocused(app.buttons["asks.back"], timeout: 8)
        capture(name: "tvOS-4K-my-asks-empty-back")

        XCUIRemote.shared.press(.menu)
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: asksScreen)
        XCTAssertEqual(XCTWaiter.wait(for: [gone], timeout: 8), .completed, "Menu leaves My asks")
        XCTAssertEqual(app.state, .runningForeground, "Menu goes back to Discover, never out of the app")
        XCTAssertTrue(myAsks.waitForExistence(timeout: 5), "Discover is on screen again")
    }

    private func launch(screen: String, reduceMotion: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_SCREEN"] = screen
        if reduceMotion {
            app.launchEnvironment["PLINX_UI_TEST_REDUCE_MOTION"] = "1"
        }
        app.launch()
        return app
    }

    private func move(_ direction: XCUIRemote.Button, count: Int) {
        for _ in 0..<count {
            XCUIRemote.shared.press(direction)
        }
    }

    private func assertFocused(
        _ element: XCUIElement,
        timeout: TimeInterval = 5,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), file: file, line: line)
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "hasFocus == true"),
            object: element
        )
        XCTAssertEqual(
            XCTWaiter.wait(for: [expectation], timeout: timeout),
            .completed,
            "Expected \(element.identifier) to have focus",
            file: file,
            line: line
        )
    }

    private func moveHorizontally(from source: Int, to destination: Int) {
        move(destination > source ? .right : .left, count: abs(destination - source))
    }

    private func moveVertically(from source: Int, to destination: Int) {
        move(destination > source ? .down : .up, count: abs(destination - source))
    }

    // MARK: - Youtarr Video Details

    /// Youtarr's Ask sends the request at once, with no confirmation step, so selecting a card must send nothing.
    /// Video Details opens on Back and stays there once its details load. Down reaches Request, Up returns to Back,
    /// and Menu closes the sheet with the card still offering Ask.
    func test_youtarrVideoDetails_opensOnBack_andOpeningDoesNotAsk() {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_MODE"] = "demo"
        app.launch()

        // The sample library always configures Youtarr, so Discover shows the Youtarr page without Seerr.
        let discover = app.buttons["main.tab.discover"]
        XCTAssertTrue(discover.waitForExistence(timeout: 30), "The sample library with Youtarr shows Discover")
        for _ in 0..<6 where !discover.hasFocus {
            XCUIRemote.shared.press(.up)
            XCUIRemote.shared.press(.right)
        }
        assertFocused(discover)
        XCUIRemote.shared.press(.select)
        XCUIRemote.shared.press(.down)
        // The catalog loads after the page appears: wait for its first card before moving down to the cards.
        let anyCard = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "youtarr.explore.video."))
            .firstMatch
        XCTAssertTrue(anyCard.waitForExistence(timeout: 15), "Discover shows the family's Youtarr videos")

        // The search row and the New Videos title sit above the first cards, so Down may take a few steps.
        var videoID = focusedYoutarrVideoID(in: app)
        for _ in 0..<6 where videoID == nil {
            XCUIRemote.shared.press(.down)
            videoID = focusedYoutarrVideoID(in: app)
        }
        guard let videoID else {
            XCTFail("Down from Discover's header reaches a Youtarr video card")
            return
        }

        // A tvOS card is one button whose label carries its state line ("…, Ask, …" or "…, Asked, …").
        let card = app.buttons["youtarr.explore.video.\(videoID)"]
        XCTAssertTrue(card.label.contains(", Ask,"), "The card offers Ask before its details open: \(card.label)")

        XCUIRemote.shared.press(.select)
        let sheet = app.descendants(matching: .any)["youtarr.details.screen"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 10), "Select opens Video Details")
        let close = app.buttons["youtarr.details.close"]
        assertFocused(close, timeout: 8)

        // Past the one-second window in which a page hands its first focus on (`PlinxTVPageFirstFocus.handOffWindow`)
        // and past the inline loader's short delay, a load still running would show the loader: wait for it to go,
        // check the details did not fail, and Back still has the focus: nothing moved it to Request.
        Thread.sleep(forTimeInterval: 1.5)
        let loading = app.descendants(matching: .any)["plinx.loading.inline"]
        let loaded = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: loading)
        XCTAssertEqual(XCTWaiter.wait(for: [loaded], timeout: 15), .completed, "The details load from the sample catalog")
        XCTAssertFalse(app.descendants(matching: .any)["youtarr.details.error"].exists, "The details loaded")
        assertFocused(close)
        capture(name: "tvOS-4K-youtarr-details-opens-on-back")

        let request = app.buttons["youtarr.details.request.\(videoID)"]
        XCUIRemote.shared.press(.down)
        assertFocused(request)
        XCUIRemote.shared.press(.up)
        assertFocused(close)

        XCUIRemote.shared.press(.menu)
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: sheet)
        XCTAssertEqual(XCTWaiter.wait(for: [gone], timeout: 8), .completed, "Menu closes Video Details")
        // A sent request takes the video out of Discover's catalog or marks it Asked; neither happened.
        XCTAssertTrue(card.waitForExistence(timeout: 5), "Opening Video Details sent nothing: the card is still there")
        XCTAssertTrue(card.label.contains(", Ask,"), "The card still offers Ask: \(card.label)")
        XCTAssertFalse(card.label.contains("Asked"), "The card still offers Ask: \(card.label)")
    }

    /// The Youtarr video whose card holds the focus, by its YouTube ID, or nil when no card has it.
    private func focusedYoutarrVideoID(in app: XCUIApplication) -> String? {
        let prefix = "youtarr.explore.video."
        let cards = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix))
            .allElementsBoundByIndex
        guard let focused = cards.first(where: { $0.hasFocus }) else { return nil }
        return String(focused.identifier.dropFirst(prefix.count))
    }
}

private struct KeyPosition {
    let column: Int
    let row: Int

    init(digit: Int) {
        if digit == 0 {
            column = 1
            row = 3
        } else {
            column = (digit - 1) % 3
            row = (digit - 1) / 3
        }
    }
}
