import XCTest

final class BrandingUITests: XCTestCase {

    func test_parentalPIN_numericKeyboardAndDoneStayVisible() {
        let app = launch(screen: "parentalPINGate")
        let field = app.secureTextFields["parentalGate.numberEntry"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5), "Tapping PIN entry should request the numeric keyboard")
        XCTAssertTrue(keyboard.keys["1"].isHittable, "The software number pad must be onscreen for this interaction check")
        XCTAssertFalse(keyboard.keys["q"].exists)
        let done = app.buttons["Done"].firstMatch
        XCTAssertTrue(done.isHittable)
        XCTAssertLessThanOrEqual(done.frame.maxY, app.frame.maxY - 8)

        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "parental-pin-keyboard"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        field.typeText("1111")
        done.tap()
        XCTAssertTrue(app.staticTexts["Incorrect PIN. Try again."].waitForExistence(timeout: 3))
        let wrongPIN = XCTAttachment(screenshot: app.screenshot())
        wrongPIN.name = "parental-pin-wrong-message"
        wrongPIN.lifetime = .keepAlways
        add(wrongPIN)
        XCTAssertTrue(field.exists, "An incorrect PIN must keep the gate locked")
        field.typeText("2468")
        done.tap()
        let dismissed = NSPredicate(format: "exists == false")
        expectation(for: dismissed, evaluatedWith: field)
        waitForExpectations(timeout: 5)
    }

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    func test_parentalGate_showsBrandLogoAndAccentSemanticTitle() {
        let app = launch(screen: "parentalGate")

        let logo = app.images["parentalGate.logo"]
        XCTAssertTrue(logo.waitForExistence(timeout: 8), "Parental gate should render branded logo")
        XCTAssertEqual(logo.value as? String, "BrandLockupStackedOnGradient")

        let title = app.staticTexts["parentalGate.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 8), "Parental gate title should be visible")
        XCTAssertEqual(title.value as? String, "darkOnBrandGradient", "Parental gate title should use dark text on the bright brand gradient")

        let unlockButton = app.buttons["parentalGate.unlock"]
        XCTAssertTrue(unlockButton.waitForExistence(timeout: 8), "Parental gate should expose the green Unlock action")
        XCTAssertEqual(unlockButton.value as? String, "greenBrandPrimary")

        XCTAssertEqual(app.activityIndicators.count, 0, "Parental gate should not show a loading spinner")
        XCTAssertFalse(app.staticTexts["Settings"].exists, "Parental gate popup should not show settings title text")
    }

    func test_homeLoading_usesOneLargeAnimatedIdentity_withoutLoadingCopy() {
        let app = launch(screen: "homeLoading")

        let loadingIdentity = app.descendants(matching: .any)["plinx.loading.branded"]
        XCTAssertTrue(
            loadingIdentity.waitForExistence(timeout: 8),
            "Home loading should expose the hero Plinx identity"
        )
        XCTAssertEqual(
            loadingIdentity.value as? String,
            "heroAnimatedBeaconWithWordmark"
        )
        XCTAssertFalse(app.staticTexts["Loading home"].exists)
        XCTAssertFalse(app.staticTexts["Loading your shows…"].exists)
        XCTAssertEqual(app.activityIndicators.count, 0)
    }

    func test_homeLoading_motionKeepsHeroBeaconFrameStable() {
        let app = launch(screen: "homeLoading", disableAnimations: false)
        let beacon = app.descendants(matching: .any)["plinx.loading.heroBeacon"]
        XCTAssertTrue(beacon.waitForExistence(timeout: 8))
        let initialFrame = beacon.frame

        RunLoop.current.run(until: Date().addingTimeInterval(1.5))
        let laterFrame = beacon.frame

        XCTAssertEqual(initialFrame.origin.x, laterFrame.origin.x, accuracy: 1)
        XCTAssertEqual(initialFrame.origin.y, laterFrame.origin.y, accuracy: 1)
        XCTAssertEqual(initialFrame.size.width, laterFrame.size.width, accuracy: 1)
        XCTAssertEqual(initialFrame.size.height, laterFrame.size.height, accuracy: 1)
    }

    func test_appTransitionLoading_keepsHydrationAndHomeIdentityInTheSameFrame() {
        let hydrationApp = launch(screen: "appHydrating")
        let hydrationIdentity = hydrationApp.descendants(matching: .any)["plinx.loading.branded"]
        XCTAssertTrue(hydrationIdentity.waitForExistence(timeout: 8))
        let hydrationFrame = hydrationIdentity.frame
        XCTAssertEqual(hydrationFrame.midX, hydrationApp.frame.midX, accuracy: 1)
        XCTAssertEqual(hydrationFrame.midY, hydrationApp.frame.midY, accuracy: 1)
        hydrationApp.terminate()

        let homeApp = launch(screen: "homeLoading")
        let homeIdentity = homeApp.descendants(matching: .any)["plinx.loading.branded"]
        XCTAssertTrue(homeIdentity.waitForExistence(timeout: 8))
        let homeFrame = homeIdentity.frame

        XCTAssertEqual(hydrationFrame.midX, homeFrame.midX, accuracy: 1)
        XCTAssertEqual(hydrationFrame.midY, homeFrame.midY, accuracy: 1)
        XCTAssertEqual(hydrationFrame.width, homeFrame.width, accuracy: 1)
        XCTAssertEqual(hydrationFrame.height, homeFrame.height, accuracy: 1)
    }

    func test_contentLoading_usesRegularIndicator_withoutRepeatedLogo() {
        let app = launch(screen: "contentLoading")

        XCTAssertTrue(
            app.descendants(matching: .any)["plinx.loading.content"]
                .waitForExistence(timeout: 8)
        )
        XCTAssertFalse(app.descendants(matching: .any)["plinx.loading.branded"].exists)
        XCTAssertEqual(app.activityIndicators.count, 0)
    }

    func test_homeHeader_logoFillsExistingChromeRow_withoutMovingContentDown() {
        let app = launch(screen: "homeHeader")

        let logo = app.images["home.header.logo"]
        let search = app.buttons["home.header.search"]
        let firstSection = app.staticTexts["home.header.preview.firstSection"]

        XCTAssertTrue(logo.waitForExistence(timeout: 8))
        XCTAssertTrue(search.waitForExistence(timeout: 8))
        XCTAssertTrue(firstSection.waitForExistence(timeout: 8))
        XCTAssertEqual(logo.frame.height, search.frame.height, accuracy: 1)
        XCTAssertLessThanOrEqual(logo.frame.maxY, search.frame.maxY + 1)
        XCTAssertGreaterThan(firstSection.frame.minY, search.frame.maxY)
    }

    func test_signIn_showsContrastSafeLogoAndLiquidGlassPrimaryButton() {
        let app = launch(screen: "signIn")

        let logo = app.images["signIn.logo.fullColor"]
        XCTAssertTrue(logo.waitForExistence(timeout: 8), "Sign-in should render contrast-safe branding")
        XCTAssertEqual(logo.value as? String, "BrandLockupOnDark", "Sign-in should use the refreshed dark-shell lockup")

        let title = app.staticTexts["signIn.portal.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 8))
        XCTAssertLessThan(logo.frame.maxY, title.frame.minY)
        XCTAssertTrue(app.descendants(matching: .any)["onboarding.step"].exists)
        XCTAssertTrue(app.buttons["signIn.infoButton"].exists)
        XCTAssertFalse(app.buttons["signIn.demoButton"].exists)

        let primaryButton = app.buttons["signIn.primaryButton"]
        XCTAssertTrue(primaryButton.waitForExistence(timeout: 8), "Sign-in primary button should be present")
        XCTAssertEqual(primaryButton.value as? String, "liquidGlassPrimary", "Primary button should expose liquid-glass semantic hook")
    }

    /// iPhone media detail's Play is the Plinx primary button (accent glass), not upstream's white capsule.
    func test_mediaDetailPlay_isPlinxPrimary() {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations"]
        app.launchEnvironment["PLINX_UI_TEST_MODE"] = "demo"
        app.launch()

        let card = app.buttons.matching(identifier: "home.card.moviesAndTV.0")
            .matching(NSPredicate(format: "label == %@", "Moonbound")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 30), "Demo Home should expose the sample movie card")
        card.press(forDuration: 0.8)
        let details = app.buttons["quickAction.option.go-details"]
        XCTAssertTrue(details.waitForExistence(timeout: 10), "The card's quick actions should open")
        details.tap()

        let play = app.buttons["media.detail.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 20), "The sample movie should show Play")
        XCTAssertEqual(play.value as? String, "plinxPrimary", "Play should use the Plinx primary button")
        XCTAssertGreaterThanOrEqual(play.frame.height, 64, "The primary button is at least 64 points tall")
    }

    /// The player's real Settings panel (the `playerSettings` route hosts the production header button and panel
    /// with fixture tracks): Audio and Subtitles come first, the audio page shows which track is selected, and
    /// nothing offers playback speed.
    func test_playerSettings_usesBrandedSelectionRows_withoutPlaybackSpeed() {
        let app = launch(screen: "playerSettings")

        let settingsButton = app.buttons["player.settings"]
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 8), "The player's Settings button should render")
        settingsButton.tap()

        let audio = app.buttons["player.settings.audio"]
        let subtitles = app.buttons["player.settings.subtitles"]
        XCTAssertTrue(audio.waitForExistence(timeout: 5), "The Settings panel should open with Audio")
        XCTAssertTrue(subtitles.exists, "The Settings panel should offer Subtitles")
        XCTAssertLessThan(audio.frame.minY, subtitles.frame.minY, "Audio comes before Subtitles")
        let quality = app.descendants(matching: .any).matching(
            NSPredicate(format: "label BEGINSWITH %@", "Quality")
        ).firstMatch
        if quality.exists {
            XCTAssertLessThan(subtitles.frame.maxY, quality.frame.minY, "Audio and Subtitles sit at the top")
        }
        XCTAssertTrue(audio.label.contains("English"), "The Audio row shows the selected track")
        XCTAssertTrue(subtitles.label.contains("Off"), "The Subtitles row shows that subtitles are off")
        let panel = XCTAttachment(screenshot: app.screenshot())
        panel.name = "player-settings-panel"
        panel.lifetime = .keepAlways
        add(panel)
        assertNoPlaybackSpeed(in: app, menu: "settings")

        audio.tap()
        let englishRow = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "English")).firstMatch
        XCTAssertTrue(englishRow.waitForExistence(timeout: 5), "Expected the English audio row")
        let spanishRow = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Spanish")).firstMatch
        XCTAssertTrue(spanishRow.waitForExistence(timeout: 5), "Expected the Spanish audio row")
        XCTAssertTrue(app.buttons["player.settings.sync.audio"].exists, "Audio sync stays on the audio page")
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "player-settings-audio-page"
        attachment.lifetime = .keepAlways
        add(attachment)

        XCTAssertTrue(englishRow.isSelected, "The selected audio track should expose its selected state")
        XCTAssertFalse(spanishRow.isSelected, "An unselected audio track should not be selected")
        assertNoPlaybackSpeed(in: app, menu: "audio")

        spanishRow.tap()
        expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: spanishRow)
        waitForExpectations(timeout: 5)
        XCTAssertFalse(englishRow.isSelected, "Choosing a track should move the selection")

        // The system Back button, by its identifier: on a closed iPhone Duo the system draws it in the side status
        // area, outside the navigation bar.
        let back = app.buttons["BackButton"].firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 5), "The audio page shows Back")
        back.tap()
        XCTAssertTrue(subtitles.waitForExistence(timeout: 5))
        XCTAssertTrue(audio.label.contains("Spanish"), "The Audio row follows the new selection")
        subtitles.tap()
        XCTAssertTrue(app.buttons["player.settings.sync.subtitles"].waitForExistence(timeout: 5),
                      "Subtitle sync stays on the subtitles page")
        XCTAssertTrue(app.buttons["player.settings.subtitles.appearance"].exists,
                      "Subtitle appearance stays on the subtitles page")
    }

    private func assertNoPlaybackSpeed(in app: XCUIApplication, menu: String) {
        let speed = NSPredicate(format: "label CONTAINS[c] %@", "Speed")
        XCTAssertEqual(
            app.descendants(matching: .any).matching(speed).count,
            0,
            "Playback speed should not appear in the \(menu) menu"
        )
    }

    /// Each `PlinxButtonStyle` role on the `designGallery` route is hittable, keeps its minimum height (primary 64,
    /// secondary and destructive 52, the brand Unlock the 44-point touch target) and exposes its role through the
    /// Debug design semantic.
    func test_designGallery_buttonsExposePlinxRoles() {
        let app = launch(screen: "designGallery")

        let roles: [(id: String, semantic: String, minHeight: CGFloat)] = [
            ("primary", "plinxPrimary", 64),
            ("secondary", "plinxSecondary", 52),
            ("destructive", "plinxDestructive", 52),
            ("brand", "plinxBrand", 44),
            ("chip", "plinxChip", 0),
            ("chipSelected", "plinxChipSelected", 0),
            ("tile", "plinxTile", 0),
        ]
        for role in roles {
            let button = app.buttons["gallery.button.\(role.id)"]
            XCTAssertTrue(button.waitForExistence(timeout: 8), "The \(role.id) button should render")
            XCTAssertTrue(button.isHittable, "The \(role.id) button should be hittable")
            XCTAssertGreaterThanOrEqual(button.frame.height, role.minHeight, "The \(role.id) button keeps its height")
            XCTAssertEqual(button.value as? String, role.semantic, "The \(role.id) button exposes its role")
        }
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "design-gallery"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    /// The gallery's standard card shows the watched badge, its progress as a percentage and its labels; the
    /// Continue Watching card shows progress with no watch-state badge.
    func test_designGallery_mediaCardShowsBadgeProgressAndLabels() {
        let app = launch(screen: "designGallery")

        let standard = app.descendants(matching: .any)["gallery.card.standard"]
        XCTAssertTrue(standard.waitForExistence(timeout: 8), "The standard card should render")
        XCTAssertTrue(
            standard.descendants(matching: .any)["card.badge.watched"].exists,
            "The standard card shows the watched badge"
        )
        let progress = standard.descendants(matching: .any)["card.progress"]
        XCTAssertTrue(progress.exists, "The standard card shows its progress")
        XCTAssertEqual(progress.value as? String, "40%", "Progress reads as a percentage")
        XCTAssertTrue(standard.staticTexts["Moonbound"].exists, "The card shows its title")
        XCTAssertTrue(standard.staticTexts["2024"].exists, "The card shows its metadata line")

        let continueWatching = app.descendants(matching: .any)["gallery.card.continueWatching"]
        XCTAssertTrue(continueWatching.exists, "The Continue Watching card should render")
        XCTAssertTrue(continueWatching.descendants(matching: .any)["card.progress"].exists)
        XCTAssertFalse(
            continueWatching.descendants(matching: .any)["card.badge.watched"].exists,
            "Continue Watching shows no watch-state badge"
        )
    }

    func test_loadingGallery_usesCompactAndBrandedLoadingTiers_withoutNativeSpinner() {
        let app = launch(screen: "loadingGallery")

        XCTAssertTrue(
            app.descendants(matching: .any)["loading.indicator.compact"]
                .waitForExistence(timeout: 8),
            "Inline loading should expose the compact logo-free Plinx indicator"
        )
        XCTAssertTrue(
            app.descendants(matching: .any)["loading.indicator.regular"]
                .waitForExistence(timeout: 8),
            "Larger app loading should expose the regular Plinx indicator with its restrained mark"
        )
        XCTAssertTrue(
            app.descendants(matching: .any)["loading.indicator.hero"]
                .waitForExistence(timeout: 8),
            "Video loading should expose the hero Plinx indicator"
        )
        XCTAssertEqual(
            app.activityIndicators.count,
            0,
            "The gallery should not contain a native activity indicator"
        )
    }

    /// Each state kind shows one composition: a glyph, a title and a message, with no spinner. Only `.error` offers
    /// Try again, only `.offline` Go to Downloads, and `.unavailable` never shows the title it was handed.
    func test_stateGallery_showsOneCompositionPerKind() {
        let app = launch(screen: "stateGallery")

        for kind in ["empty", "error", "offline", "unavailable"] {
            let state = app.descendants(matching: .any)["state.\(kind)"].firstMatch
            if !state.waitForExistence(timeout: 8) {
                app.swipeUp()
            }
            XCTAssertTrue(state.waitForExistence(timeout: 4), "The \(kind) state should render")
        }
        XCTAssertEqual(app.buttons.matching(identifier: "state.action.retry").count, 1, "Only the error state offers Try again")
        XCTAssertEqual(
            app.buttons.matching(identifier: "state.action.downloads").count,
            1,
            "Only the offline state offers Go to Downloads"
        )
        XCTAssertFalse(
            app.staticTexts["Secret Movie"].exists,
            "The unavailable state must never show the title it was handed"
        )
        XCTAssertTrue(app.staticTexts["This isn’t available"].exists, "The unavailable state keeps its fixed copy")
        XCTAssertEqual(app.activityIndicators.count, 0, "States never show a spinner")
    }

    func test_playerBuffering_usesExactlyOnePlinxOverlay_withoutNativeSpinner() {
        let app = launch(screen: "playerBuffering")
        let overlays = app.descendants(matching: .any)
            .matching(identifier: "player.buffering.plinx")

        XCTAssertTrue(
            overlays.firstMatch.waitForExistence(timeout: 8),
            "Player buffering should render the Plinx-owned overlay"
        )
        XCTAssertEqual(overlays.count, 1, "Player buffering should render one branded loader")
        XCTAssertEqual(
            app.activityIndicators.count,
            0,
            "Player buffering should not render the native activity indicator"
        )
    }

    func test_playerLoading_usesPlaybackIndicatorAndLargeBackButton() {
        let app = launch(screen: "playerLoading")

        let loader = app.descendants(matching: .any)["player.loading.plinx"]
        XCTAssertTrue(loader.waitForExistence(timeout: 8))

        let backButton = app.buttons["player.back"]
        XCTAssertTrue(backButton.waitForExistence(timeout: 8))
        // Header controls use the documented 63-point touch target; the
        // accessibility frame may include the surrounding outline.
        XCTAssertGreaterThanOrEqual(backButton.frame.width, 63)
        XCTAssertGreaterThanOrEqual(backButton.frame.height, 63)
        XCTAssertTrue(backButton.isHittable)
        XCTAssertEqual(app.activityIndicators.count, 0)
    }

    /// Guards the frozen player chrome (docs/product/design-system-consolidation.md, "BrandingUITests") on the
    /// production player in landscape, which shows every header button (the `playerTimeline` harness has no
    /// Fit/Fill): Back, Fit/Fill and Settings in that order, Fit/Fill directly before Settings, each at least 63
    /// points, and the lock above the timeline. Audio and subtitles live in the Settings panel and the More Actions
    /// menu is gone, so neither has a header button.
    func test_playerChrome_headerOrderAndSizeUnchanged() {
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--disable-animations", "--app-store-landscape"]
        app.launchEnvironment["PLINX_UI_TEST_SCREEN"] = "demoPlayer"
        app.launch()

        let ids = ["player.back", "player.videoFit", "player.settings"]
        XCTAssertTrue(app.buttons["player.settings"].waitForExistence(timeout: 20), "The demo player shows its controls")
        // Read every frame at once: the controls hide on their own after a few seconds.
        let frames = ids.map { app.buttons[$0].firstMatch.frame }
        let lock = app.descendants(matching: .any)["player.controlsLock"].firstMatch.frame
        let timeline = app.descendants(matching: .any)["player.timeline"].firstMatch.frame
        let removedButtonsExist = ["player.tracks", "player.moreActions"].map { app.buttons[$0].exists }
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "player-chrome-header-landscape"
        screenshot.lifetime = .keepAlways
        add(screenshot)

        XCTAssertEqual(removedButtonsExist, [false, false], "The header has no Tracks or More Actions button")
        for (id, frame) in zip(ids, frames) {
            XCTAssertFalse(frame.isEmpty, "\(id) should be on screen")
            XCTAssertGreaterThanOrEqual(frame.width, 63, "\(id) keeps the 63-point header size")
            XCTAssertGreaterThanOrEqual(frame.height, 63, "\(id) keeps the 63-point header size")
        }
        for (left, right) in zip(frames, frames.dropFirst()) {
            XCTAssertLessThan(left.midX, right.midX, "The header keeps Back, Fit/Fill, Settings")
        }
        let videoFit = frames[1]
        let settings = frames[2]
        XCTAssertLessThan(settings.minX - videoFit.maxX, 63, "Fit/Fill sits directly before Settings")
        XCTAssertEqual(videoFit.midY, settings.midY, accuracy: 1, "Fit/Fill and Settings share the header row")
        XCTAssertFalse(lock.isEmpty, "The controls lock should be on screen")
        XCTAssertLessThan(lock.midY, timeline.midY, "The lock sits above the timeline")

        // Pausing changes only the timeline's hump (flat while paused, pinned by PlayerTimelineUITests): the header,
        // the lock and the timeline keep their places.
        // Let the controls hide on their own, then show them with one tap on the video, so the next tap reaches a
        // visible button with the full auto-hide interval ahead.
        let playPause = app.buttons["player.playPause"].firstMatch
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: playPause)
        waitForExpectations(timeout: 10)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(playPause.waitForExistence(timeout: 3), "The controls show play and pause")
        let playingLabel = playPause.label
        // The button's center: XCUITest's own hit point can fall outside its rounded shape (see the demo test).
        playPause.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        expectation(for: NSPredicate(format: "exists == true AND label != %@", playingLabel), evaluatedWith: playPause)
        waitForExpectations(timeout: 5)
        if !app.buttons["player.settings"].exists {
            // The controls hid on their own; one tap on the video shows them again without resuming.
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            XCTAssertTrue(app.buttons["player.settings"].waitForExistence(timeout: 3))
        }
        RunLoop.current.run(until: Date().addingTimeInterval(0.6))
        let pausedFrames = ids.map { app.buttons[$0].firstMatch.frame }
        let pausedTimeline = app.descendants(matching: .any)["player.timeline"].firstMatch.frame
        let pausedLock = app.descendants(matching: .any)["player.controlsLock"].firstMatch.frame
        let paused = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        paused.name = "player-chrome-paused-flat-hump"
        paused.lifetime = .keepAlways
        add(paused)
        XCTAssertNotEqual(playPause.label, playingLabel, "The player stays paused")
        for (id, (before, after)) in zip(ids, zip(frames, pausedFrames)) {
            XCTAssertEqual(before, after, "\(id) does not move when playback pauses")
        }
        XCTAssertEqual(timeline, pausedTimeline, "The timeline keeps its frame when playback pauses")
        XCTAssertEqual(lock, pausedLock, "The controls lock does not move when playback pauses")
    }

    private func launch(
        screen: String,
        disableAnimations: Bool = true
    ) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing"]
        if disableAnimations {
            app.launchArguments += ["--disable-animations"]
        }
        app.launchEnvironment["PLINX_UI_TEST_SCREEN"] = screen
        app.launch()
        return app
    }
}
