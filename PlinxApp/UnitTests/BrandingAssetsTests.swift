import PlinxUI
import SwiftUI
import XCTest
@testable import Plinx

final class BrandingAssetsTests: XCTestCase {

    func test_fullColorLogoAssetName_isPinnedForBrandingViews() {
        XCTAssertEqual(PlinxBrandingSemantics.fullColorLogoAssetName, "BrandLockupOnDark")
    }

    func test_brandAssetNames_areTypedAndStable() {
        XCTAssertEqual(PlinxBrandAsset.markColor.rawValue, "BrandMarkColor")
        XCTAssertEqual(PlinxBrandAsset.markWhite.rawValue, "BrandMarkWhite")
        XCTAssertEqual(PlinxBrandAsset.wordmarkWhite.rawValue, "BrandWordmarkWhite")
        XCTAssertEqual(PlinxBrandAsset.lockupOnLight.rawValue, "BrandLockupOnLight")
        XCTAssertEqual(PlinxBrandAsset.lockupOnDark.rawValue, "BrandLockupOnDark")
        XCTAssertEqual(PlinxBrandAsset.lockupWhite.rawValue, "BrandLockupWhite")
        XCTAssertEqual(
            PlinxBrandAsset.stackedOnGradient.rawValue,
            "BrandLockupStackedOnGradient"
        )
        XCTAssertEqual(
            PlinxBrandAsset.stackedOnLight.rawValue,
            "BrandLockupStackedOnLight"
        )
    }

    func test_parentalGateSemantics_useDarkTextAndGreenActionOnBrandGradient() {
        XCTAssertEqual(PlinxBrandingSemantics.parentalGateTitleColorValue, "darkOnBrandGradient")
        XCTAssertEqual(PlinxBrandingSemantics.parentalGateUnlockStyleValue, "greenBrandPrimary")
        XCTAssertEqual(
            PlinxBrandingSemantics.parentalGateTVUnlockStyleValue,
            "darkBrandPrimaryWithGradientBorder"
        )
    }

    func test_heroLoadingSemantic_usesAnimatedMarkAndWordmark() {
        XCTAssertEqual(
            PlinxBrandingSemantics.heroLoadingStyleValue,
            "heroAnimatedBeaconWithWordmark"
        )
    }

    func test_launchHeroAsset_usesTheActiveHeroFootprint() {
        let storyboardURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Resources/LaunchScreen.storyboard")
        let storyboard = try? String(contentsOf: storyboardURL, encoding: .utf8)

        XCTAssertNotNil(storyboard)
        XCTAssertTrue(storyboard?.contains("image=\"LaunchHeroIdentity\"") == true)
        XCTAssertTrue(storyboard?.contains("constant=\"184\"") == true)
        XCTAssertTrue(storyboard?.contains("constant=\"260\"") == true)
    }

    /// Zero collection: Trakt and Simkl sync and upstream error reporting were removed, so the
    /// shipped copy must not describe them (docs/security/privacy-and-safety.md).
    func test_stringCatalog_shipsNoTrackerOrErrorReportCopy() throws {
        let catalogURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Resources/Localizable.xcstrings")
        let catalogData = try Data(contentsOf: catalogURL)
        let catalog = try XCTUnwrap(JSONSerialization.jsonObject(with: catalogData) as? [String: Any])
        let strings = try XCTUnwrap(catalog["strings"] as? [String: Any])
        XCTAssertFalse(strings.isEmpty)

        let removedKeyPrefixes = ["settings.privacy.", "integrations.trackers."]
        for key in strings.keys where removedKeyPrefixes.contains(where: { key.hasPrefix($0) }) {
            XCTFail("Removed tracker or error-report copy is back in the string catalog: \(key)")
        }
        let catalogText = String(decoding: catalogData, as: UTF8.self).lowercased()
        XCTAssertFalse(catalogText.contains("trakt"))
        XCTAssertFalse(catalogText.contains("simkl"))

        let missing = "plinx.test.missing-localization"
        XCTAssertNotEqual(
            Bundle.main.localizedString(forKey: "settings.server.connection", value: missing, table: nil),
            missing,
            "The app's compiled string table must be readable for the checks below to mean anything"
        )
        for key in [
            "settings.privacy.trackers",
            "settings.privacy.errorReports",
            "settings.privacy.errorReports.footer",
        ] {
            XCTAssertEqual(
                Bundle.main.localizedString(forKey: key, value: missing, table: nil),
                missing,
                "The app bundle still ships \(key)"
            )
        }
    }

    func test_signInPrimaryButtonStyleSemantic_isLiquidGlassPrimary() {
        XCTAssertEqual(PlinxBrandingSemantics.signInPrimaryButtonStyleValue, "liquidGlassPrimary")
    }

    func test_brandHierarchyMetrics_keepSignInAndHomeIdentityProminent() {
        XCTAssertEqual(PlinxBrandLayoutMetrics.signInCompactLogoWidth, 132)
        XCTAssertEqual(PlinxBrandLayoutMetrics.signInExpandedLogoWidth, 176)
        XCTAssertEqual(PlinxBrandLayoutMetrics.signInCompactTitleSize, 40)
        XCTAssertEqual(PlinxBrandLayoutMetrics.signInExpandedTitleSize, 58)

        XCTAssertEqual(
            PlinxBrandLayoutMetrics.homeHeaderLogoHeight(chromeButtonSideLength: 52),
            52
        )
        XCTAssertEqual(
            PlinxBrandLayoutMetrics.homeHeaderLogoWidth(chromeButtonSideLength: 52),
            195
        )
        XCTAssertEqual(
            PlinxBrandLayoutMetrics.homeHeaderLogoHeight(chromeButtonSideLength: 78),
            56
        )
        XCTAssertEqual(PlinxBrandLayoutMetrics.homeHeaderLogoGapReductionFactor, 0.5)
        XCTAssertEqual(
            PlinxBrandLayoutMetrics.homeHeaderLogoGap(logoHeight: 52),
            21.067,
            accuracy: 0.01
        )
    }

    // MARK: - Design tokens (docs/product/design-system-consolidation.md, "BrandingAssetsTests")

    func test_everyBrandAsset_resolvesInTheAppBundle() {
        for asset in PlinxBrandAsset.allCases {
            XCTAssertNotNil(
                UIImage(named: asset.sourceAssetName),
                "\(asset) should resolve \(asset.sourceAssetName) in the app's asset catalog"
            )
        }
    }

    /// `MediaRatingLabel` names its marks as strings: a typo would draw an empty mark.
    func test_everyRatingMark_resolvesInTheAppBundle() {
        for name in ["rating.imdb", "rating.tmdb", "rating.rt", "rating.rt.rotten", "rating.rt.audience", "rating.rt.spilled"] {
            XCTAssertNotNil(UIImage(named: name), "\(name) should resolve in the app's asset catalog")
        }
    }

    /// Only Plinx brand art, the launch art and the third-party rating marks ship in the app catalog. Upstream art
    /// or a stray color asset that bypasses the tokens (like the deleted `Background.colorset`) fails here.
    func test_assetCatalog_shipsOnlyPlinxAndRatingAssets() throws {
        let catalogURL = Self.appSourceRoot.appendingPathComponent("Resources/Assets.xcassets")
        let entries = try FileManager.default.contentsOfDirectory(atPath: catalogURL.path)
            .filter { $0 != "Contents.json" }
        XCTAssertFalse(entries.isEmpty)
        let allowedNames: Set<String> = ["AppIcon", "AppIconTV"]
        let allowedPrefixes = ["Brand", "Launch", "rating."]
        for entry in entries {
            let name = (entry as NSString).deletingPathExtension
            let allowed = allowedNames.contains(name) || allowedPrefixes.contains { name.hasPrefix($0) }
            XCTAssertTrue(allowed, "Unexpected asset in the app catalog: \(entry)")
        }
    }

    func test_colorTokens_matchBrandValues() {
        XCTAssertTrue(TokenColor(.appBackground).isClose(to: TokenColor(PlinxBrand.shell)))
        XCTAssertTrue(TokenColor(.textSupporting).isClose(to: TokenColor(Color(white: 0.82))))
        XCTAssertTrue(TokenColor(.surfaceSolid).isClose(to: TokenColor(PlinxBrand.surface)))
        XCTAssertTrue(TokenColor(.progressFill).isClose(to: TokenColor(.accentColor)))
        XCTAssertTrue(TokenColor(.selectionAccent).isClose(to: TokenColor(.accentColor)))
    }

    func test_textTokens_meetContrastOnShell() {
        let shell = TokenColor(PlinxBrand.shell)
        for (name, token) in [("textPrimary", Color.textPrimary), ("textSupporting", .textSupporting),
                              ("textSecondary", .textSecondary)] {
            let ratio = TokenColor(token).contrastRatio(over: shell)
            XCTAssertGreaterThanOrEqual(ratio, 7, "\(name) is \(ratio):1 on the shell")
        }
        let tertiary = TokenColor(.textTertiary).contrastRatio(over: shell)
        XCTAssertGreaterThanOrEqual(tertiary, 4.5, "textTertiary is \(tertiary):1 on the shell")
    }

    func test_radiusTokens_matchBranding() {
        XCTAssertEqual(Radius.badge, 6)
        XCTAssertEqual(Radius.compact, 12)
        XCTAssertEqual(Radius.control, 16)
        XCTAssertEqual(Radius.row, 18)
        XCTAssertEqual(Radius.controlLarge, 20)
        XCTAssertEqual(Radius.glass, 22)
        XCTAssertEqual(Radius.hero, 28)
        #if os(tvOS)
            XCTAssertEqual(Radius.card, 18)
            XCTAssertEqual(Radius.overlay, 28)
        #else
            XCTAssertEqual(Radius.card, 14)
            XCTAssertEqual(Radius.overlay, 24)
        #endif
    }

    /// Screens draw with the PlinxUI tokens and components. Each pattern is turned on by the consolidation step that
    /// removes its last use.
    func test_sourcesUseOneDesignSystem() throws {
        let bannedPatterns: [(pattern: String, reason: String)] = [
            ("Color(\"Background\")", "use .appBackground (step 3)"),
            ("UIColor(named: \"Background\")", "use UIColor(Color.appBackground) (step 3)"),
            ("glassSurface(", "use plinxGlass(_:in:) (step 4)"),
            ("videoOverlayGlass(", "use plinxGlass(.video, in:) (step 4)"),
            ("overlayPanelSurface(", "use plinxGlass(.panel, in:) (step 4)"),
            ("liquidGlassBackground(", "use plinxGlass(_:) (step 4)"),
            ("cardFocusStyle(", "use plinxCardFocus(isFocused:cornerRadius:) (step 4)"),
            (".buttonStyle(.cardLift)", "use .plinxCard(cornerRadius:) (step 4)"),
            ("plinxTVCardFocusArtwork(", "use plinxCardFocus(isFocused:cornerRadius:) (step 4)"),
            ("actionButtonStyle(", "use PlinxButtonStyle (step 5)"),
            ("chipAppearance(", "use plinxChip(isSelected:isFocused:) (step 5)"),
            ("FilterChip(", "use a Button with .plinx(.chip(isSelected:)) (step 5)"),
            ("LiquidGlassButton(", "use .plinx(.brand) on the parental gate (step 5)"),
            ("PlinxActionButtonStyle", "use PlinxButtonStyle (step 5)"),
            ("PlinxOnboardingActionButton", "use PlinxButtonStyle (step 5)"),
            ("HomeMediaCardBody", "use MediaItemCard (step 6)"),
            ("PlinxLibraryPortraitMediaCard", "use MediaItemCard (step 6)"),
            ("PlinxLibraryLandscapeMediaCard", "use MediaItemCard (step 6)"),
            ("PlinxLibraryCardPlaceholder", "use PlinxMediaCard.placeholder (step 6)"),
            ("PortraitMediaCard(", "use MediaItemCard (step 6)"),
            ("LandscapeMediaCard(", "use MediaItemCard (step 6)"),
            (" FolderCard(", "use MediaFolderCard (step 6)"),
            ("WatchStatusBadge(", "use MediaWatchBadge or the card's badge (step 6)"),
            ("CardProgressBar(", "use PlinxCardProgress (step 6)"),
            (" SkeletonCard(", "use PlinxMediaCard.placeholder (step 6)"),
            ("PlinxErrorView(", "use PlinxStateView(.error) (step 7)"),
            ("YoutarrExploreStateView(", "use PlinxStateView (step 7)"),
            // Branding hooks are Debug-only, so VoiceOver never reads them in a shipped app.
            ("accessibilityValue(PlinxBrandingSemantics", "use plinxDesignSemantic(_:) (step 9)"),
            ("accessibilityValue(PlinxBrandAsset", "use plinxDesignSemantic(_:) (step 9)"),
            ("accessibilityValue(asset.rawValue)", "use plinxDesignSemantic(_:) (step 9)"),
            ("accessibilityValue(\"darkPlinx", "use plinxDesignSemantic(_:) (step 9)"),
            ("PlinxPlaceholderView(", "deleted: no app caller (step 9)"),
            ("PlinxieLoadingView(", "use PlinxLoadingIndicator (step 9)"),
            ("cardCornerRadius", "use Radius.card (step 9)"),
            (".buttonStyle(.borderedProminent)", "use .plinx(.primary) (step 8)"),
            ("TvPillButtonStyle", "use .plinx(.chip(isSelected:)) or .plinx(.secondary) (step 8)"),
            ("TvHeroExternalRating", "deleted: every title surface draws its ratings with MediaRatingsLine"),
        ]
        // Kid-facing screens draw empty, error, offline and unavailable states with PlinxStateView (step 7).
        // Live TV is unreachable until its own design (decision 9), and Debug test harnesses are not shipped
        // screens. The kid Seerr screens are built (Views/Discover, Views/Requests), so Seerr has no exemption.
        let stateExemptPaths = [
            "Core/Features/LiveTV/",
            "Views/PlinxContentView.swift",
            // Its success confirmation is not one of the four states.
            "Core/Features/Match/MatchSearchView.swift",
        ]
        // A glyph drawn on its own in a Plinx screen takes an IconSize token, not a point literal (step 8). The frozen
        // player chrome keeps its own glyph sizes, and sign-in and the parental gate's keypad are a grown-up's.
        let iconLiteral = try NSRegularExpression(
            pattern: #"Image\(systemName:[^\n]*\)\s*\n\s*\.font\(\.system\(size: *[0-9]"#
        )
        let iconLiteralExemptPaths = [
            "Views/Player/",
            "Views/Auth/SignInView.swift",
            "Views/ParentalGateView.swift",
        ]
        let excludedFolders: Set<String> = ["UnitTests", "UnitTestsTV", "UITests", "UITestsTV", "CoreTests"]
        let root = Self.appSourceRoot
        let enumerator = try XCTUnwrap(FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ))
        var scanned = 0
        for case let url as URL in enumerator {
            let relative = url.path.replacingOccurrences(of: root.path + "/", with: "")
            if let first = relative.split(separator: "/").first,
               excludedFolders.contains(String(first)) || first.hasSuffix(".xcodeproj") {
                enumerator.skipDescendants()
                continue
            }
            guard url.pathExtension == "swift" else { continue }
            let source = try String(contentsOf: url, encoding: .utf8)
            scanned += 1
            for banned in bannedPatterns where source.contains(banned.pattern) {
                XCTFail("\(relative) uses \(banned.pattern): \(banned.reason)")
            }
            if source.contains("ContentUnavailableView"), !stateExemptPaths.contains(where: relative.hasPrefix) {
                XCTFail("\(relative) uses ContentUnavailableView: use PlinxStateView (step 7)")
            }
            if relative.hasPrefix("Views/"), !relative.contains("UITestHarness"),
               !iconLiteralExemptPaths.contains(where: relative.hasPrefix),
               iconLiteral.firstMatch(in: source, range: NSRange(source.startIndex..., in: source)) != nil {
                XCTFail("\(relative) sizes a glyph with a point literal: use an IconSize token (step 8)")
            }
        }
        XCTAssertGreaterThan(scanned, 100, "The scan should see the app sources")
    }

    /// The player overlays and panels draw with PlinxUI tokens, surfaces and button roles (design-system
    /// consolidation, step 8 area 4). The frozen player chrome keeps its own literals, Live TV waits for its own
    /// design (decision 9), and the Debug harnesses are not shipped screens.
    func test_playerOverlaysDrawWithPlinxUI() throws {
        let folders = ["Core/Features/Player/", "Platform/iOS/Player/", "Platform/tvOS/Player/", "Views/Player/"]
        let exemptPaths = [
            "Core/Features/Player/Live/",
            // The frozen chrome (docs/product/design-system-consolidation.md, "Rules This Design Keeps").
            "Views/Player/PlinxPlayerControlsView.swift",
            "Views/Player/PlinxPlayerControlButtons.swift",
            "Views/Player/PlinxPlayerControlButtonsTV.swift",
            "Views/Player/PlinxPlayerControlLayout.swift",
            "Views/Player/PlinxPlayerTimelineView.swift",
            "Views/Player/PlinxPlayerTitleView.swift",
            "Views/Player/PlinxPlayerView.swift",
            "Platform/tvOS/Player/Controls/PlayerControlsView.swift",
        ]
        let bannedPatterns: [(pattern: String, reason: String)] = [
            (".buttonStyle(.bordered", "use PlinxButtonStyle"),
            ("white.opacity(", "use a text, surface or stroke token"),
            ("Color.white", "use .textPrimary or a surface token"),
            ("Color.primary", "use a text or surface token"),
            (".foregroundStyle(.secondary)", "use .textSecondary"),
            (".foregroundStyle(.primary)", "use .textPrimary"),
            ("Material)", "use plinxGlass(_:in:)"),
            (".font(.system(size:", "use a type role"),
            ("ProgressView(", "use the card placeholder or PlinxLoadingIndicator"),
            ("PlayerControlButtonStyle", "deleted: the tvOS player buttons are PlinxPlayerControlButtonsTV"),
        ]
        let literalRadius = try NSRegularExpression(pattern: #"cornerRadius: [0-9]"#)
        let root = Self.appSourceRoot
        var scanned = 0
        for folder in folders {
            let enumerator = try XCTUnwrap(FileManager.default.enumerator(
                at: root.appendingPathComponent(folder),
                includingPropertiesForKeys: nil
            ))
            for case let url as URL in enumerator where url.pathExtension == "swift" {
                let relative = url.path.replacingOccurrences(of: root.path + "/", with: "")
                guard !exemptPaths.contains(where: relative.hasPrefix),
                      !relative.hasSuffix("UITestHarness.swift") else { continue }
                let source = try String(contentsOf: url, encoding: .utf8)
                scanned += 1
                for banned in bannedPatterns where source.contains(banned.pattern) {
                    XCTFail("\(relative) uses \(banned.pattern): \(banned.reason)")
                }
                // The subtitle box follows the parent's subtitle appearance settings, not a Plinx surface.
                let radiusSource = relative.hasSuffix("SubtitleOverlayView.swift")
                    ? source.replacingOccurrences(of: "RoundedRectangle(cornerRadius: 6)", with: "")
                    : source
                let range = NSRange(radiusSource.startIndex..., in: radiusSource)
                if literalRadius.firstMatch(in: radiusSource, range: range) != nil {
                    XCTFail("\(relative) uses a literal corner radius: use a Radius token")
                }
            }
        }
        XCTAssertGreaterThan(scanned, 30, "The scan should see the player sources")
    }

    /// Step 8 of the design-system consolidation removed system bordered buttons, point-size fonts, white
    /// opacities, literal corner radii and system materials from the app's screens. What is left is listed below,
    /// each with the kinds it may keep and why; anything else that brings one back fails.
    func test_screensKeepNoStep8Literals() throws {
        enum Literal: CaseIterable {
            case borderedButton, pointSizeFont, whiteOpacity, cornerRadius, material

            var pattern: String {
                switch self {
                case .borderedButton: #"\.buttonStyle\(\.bordered"#
                case .pointSizeFont: #"\.system\(size: *[0-9]"#
                case .whiteOpacity: #"white\.opacity\(|Color\(white:|white\.withAlphaComponent\("#
                case .cornerRadius: #"[cC]ornerRadius: *(CGFloat = )?[0-9]"#
                case .material: #"Material[),]"#
                }
            }

            var advice: String {
                switch self {
                case .borderedButton: "use PlinxButtonStyle"
                case .pointSizeFont: "use a type role or an IconSize token"
                case .whiteOpacity: "use a text, surface or stroke token"
                case .cornerRadius: "use a Radius token"
                case .material: "use plinxGlass(_:in:)"
                }
            }
        }
        let everything = Set(Literal.allCases)
        let frozenChrome = [
            "Views/Player/PlinxPlayerControlsView.swift",
            "Views/Player/PlinxPlayerControlButtons.swift",
            "Views/Player/PlinxPlayerControlButtonsTV.swift",
            "Views/Player/PlinxPlayerControlLayout.swift",
            "Views/Player/PlinxPlayerTimelineView.swift",
            "Views/Player/PlinxPlayerTitleView.swift",
            "Views/Player/PlinxPlayerView.swift",
            "Platform/tvOS/Player/Controls/PlayerControlsView.swift",
        ]
        var allowed: [(path: String, kinds: Set<Literal>, reason: String)] = frozenChrome.map {
            ($0, everything, "the frozen player chrome")
        }
        allowed += [
            ("Core/Features/LiveTV/", everything, "Live TV waits for its own design (decision 9)"),
            ("Core/Features/Player/Live/", everything, "Live TV waits for its own design (decision 9)"),
            ("Views/PlinxContentView.swift", [.pointSizeFont], "the Debug UI-test routes"),
            (
                "Core/Features/Player/Controls/SubtitleOverlayView.swift", [.whiteOpacity, .cornerRadius],
                "subtitles follow the parent's subtitle appearance settings"
            ),
            (
                "Core/Features/Profiles/ProfilesSettingsView.swift", [.whiteOpacity],
                "the Apple TV name field matches the system form rows it sits above"
            ),
            // A grown-up's screens: the brand layout of sign-in, onboarding and the parental gate keypad.
            ("Views/Auth/SignInView.swift", [.pointSizeFont, .whiteOpacity, .cornerRadius], "sign-in brand layout"),
            ("Views/ParentalGateView.swift", [.pointSizeFont, .whiteOpacity, .cornerRadius], "the gate's keypad"),
            ("Views/Auth/SelectServerView.swift", [.cornerRadius], "onboarding layout"),
            ("Core/Features/Auth/", [.pointSizeFont], "onboarding glyphs"),
            ("Core/Features/Jellyfin/Auth/", [.pointSizeFont, .whiteOpacity], "onboarding glyphs and outline"),
        ]
        let expressions = try Dictionary(uniqueKeysWithValues: Literal.allCases.map {
            ($0, try NSRegularExpression(pattern: $0.pattern))
        })
        let excludedFolders: Set<String> = ["UnitTests", "UnitTestsTV", "UITests", "UITestsTV", "CoreTests"]
        let root = Self.appSourceRoot
        let enumerator = try XCTUnwrap(FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ))
        var scanned = 0
        for case let url as URL in enumerator {
            let relative = url.path.replacingOccurrences(of: root.path + "/", with: "")
            if let first = relative.split(separator: "/").first,
               excludedFolders.contains(String(first)) || first.hasSuffix(".xcodeproj") {
                enumerator.skipDescendants()
                continue
            }
            // Debug harnesses are not shipped screens.
            guard url.pathExtension == "swift", !relative.contains("UITestHarness") else { continue }
            let source = try String(contentsOf: url, encoding: .utf8)
            scanned += 1
            let allowedKinds = allowed.filter { relative.hasPrefix($0.path) }.reduce(into: Set<Literal>()) {
                $0.formUnion($1.kinds)
            }
            let range = NSRange(source.startIndex..., in: source)
            for kind in Literal.allCases where !allowedKinds.contains(kind) {
                if let match = expressions[kind]?.firstMatch(in: source, range: range),
                   let found = Range(match.range, in: source) {
                    XCTFail("\(relative) uses \(source[found]): \(kind.advice) (step 8)")
                }
            }
        }
        XCTAssertGreaterThan(scanned, 100, "The scan should see the app sources")
    }

    /// A title's ratings read one way on every surface: each score beside its source (`MediaRatingsLine`), as
    /// `MediaRating.formattedValue` gives it. A screen that turns a title's own score (`MediaItem.rating`) into text,
    /// as the Apple TV hero's grey star and the playlist row's once did, shows a number no title page shows and no source
    /// names.
    func test_screensDrawNoSourcelessScore() throws {
        // All of `Core` and `App`, not only their views: the playlist row's text came from a model (`listMetadataLine`).
        let folders = ["Views/", "ViewModels/", "Adapters/", "Core/", "App/", "Platform/"]
        // `.rating` read as a value (not `ratings`, `ratingKey` or `rating(of:)`), then a number formatter on the same
        // line or one of the next three.
        let sourcelessScore = try NSRegularExpression(
            pattern: #"\.rating\b(?![(\w])[^\n]*(?:\n[^\n]*){0,3}?(?:String\(format:|\.formatted\(|format: *\.number|\.precision\(|specifier:)"#
        )
        let root = Self.appSourceRoot
        var scanned = 0
        for folder in folders {
            let enumerator = try XCTUnwrap(FileManager.default.enumerator(
                at: root.appendingPathComponent(folder),
                includingPropertiesForKeys: nil
            ))
            for case let url as URL in enumerator where url.pathExtension == "swift" {
                let relative = url.path.replacingOccurrences(of: root.path + "/", with: "")
                let source = try String(contentsOf: url, encoding: .utf8)
                scanned += 1
                let range = NSRange(source.startIndex..., in: source)
                if let match = sourcelessScore.firstMatch(in: source, range: range),
                   let found = Range(match.range, in: source) {
                    let line = source[found].prefix { $0 != "\n" }
                    XCTFail("\(relative) formats a title's sourceless score (\(line)): draw its ratings with MediaRatingsLine")
                }
            }
        }
        XCTAssertGreaterThan(scanned, 100, "The scan should see the screens")
    }

    /// Settings and onboarding keep the values they use (design-system consolidation, "Rules This Design Keeps").
    /// These screens set system text styles that no type role matches on Apple TV: a role there keeps the iPhone and
    /// iPad size but shrinks the text on Apple TV only, where no capture can show it.
    func test_settingsAndOnboardingKeepTheirAppleTVTextSizes() throws {
        let screens: [(path: String, roles: [String])] = [
            // Its step title and wrong-PIN error: 29 and 25 points on Apple TV, not 24 and 20.
            ("Views/Settings/SetPinView.swift", [".facts", ".cardMetadata"]),
            // The child's recovery card and the banner: 38 and 29 points on Apple TV, not 30 and 24.
            ("Views/Auth/PlinxConnectionRecoveryView.swift", [".rowTitle", ".facts"]),
            // The No servers heading: 48 bold on Apple TV, not 30.
            ("Views/Auth/SelectServerView.swift", [".sectionTitle"]),
        ]
        for screen in screens {
            let source = try String(
                contentsOf: Self.appSourceRoot.appendingPathComponent(screen.path),
                encoding: .utf8
            )
            for role in screen.roles where source.contains(".font(\(role)") {
                XCTFail("\(screen.path) uses \(role), which is smaller than its system text style on Apple TV")
            }
        }
    }

    /// The queue's Now Playing badge sits on the current item's artwork. Its label must read at 4.5:1 or better on
    /// the badge pill over the brightest artwork (white), whatever accent a parent picks, so it is not the accent.
    @MainActor
    func test_queueNowPlayingBadgeReadsOverBrightArtwork() {
        let pillOverWhite = TokenColor(.badgeBackground).composited(over: TokenColor(.white))
        let ratio = TokenColor(PlayerQueueCurrentBadge.labelColor).contrastRatio(over: pillOverWhite)
        XCTAssertGreaterThanOrEqual(ratio, 4.5, "The Now Playing label is \(ratio):1 over bright artwork")
    }

    /// The parental gate's wrong-PIN and lockout message sits on the lime-to-teal brand gradient, where red caption
    /// text read at about 2:1. It must read at 4.5:1 or better over every part of the gradient.
    @MainActor
    func test_parentalGateMessageReadsOnTheBrandGradient() throws {
        for (name, stop) in [("lime", PlinxBrand.lime), ("teal", PlinxBrand.teal)] {
            let capsule = TokenColor(ParentalGateMessage.capsuleColor).composited(over: TokenColor(stop))
            let ratio = TokenColor(ParentalGateMessage.textColor).contrastRatio(over: capsule)
            XCTAssertGreaterThanOrEqual(ratio, 4.5, "The gate message is \(ratio):1 over \(name)")
        }
        let source = try String(
            contentsOf: Self.appSourceRoot.appendingPathComponent("Views/ParentalGateView.swift"),
            encoding: .utf8
        )
        XCTAssertFalse(source.contains(".foregroundStyle(.red)"), "The gate draws its messages with ParentalGateMessage")
    }

    /// A held step button of the sync bar and Settings > Audio offset keeps stepping, and its plate is the only cue
    /// that the hold registered. Held, it must differ clearly from rest with every accent a parent can pick, not by a
    /// few percent of white.
    @MainActor
    func test_heldOffsetStepButtonStandsOutWithEveryAccent() {
        let rest = TokenColor(.surfaceRaised).composited(over: TokenColor(.black))
        XCTAssertEqual(TokenColor(PlaybackOffsetStepPlate(isHeld: false).tint).opacity, 0, accuracy: 0.001)
        XCTAssertEqual(TokenColor(PlaybackOffsetStepPlate(isHeld: false).stroke).opacity, 0, accuracy: 0.001)
        for accent in PlinxAccentColor.allCases {
            let plate = PlaybackOffsetStepPlate(isHeld: true, accent: accent.color)
            let held = TokenColor(plate.tint).composited(over: rest)
            let change = held.largestChannelDifference(from: rest)
            XCTAssertGreaterThanOrEqual(change, 0.15, "A held step button changes by only \(change) with \(accent)")
            XCTAssertGreaterThanOrEqual(TokenColor(plate.stroke).opacity, 0.6, "No held outline with \(accent)")
        }
    }

    /// Glyphs with fixed sizes: the tabletop Unlock tile's lock (the touch lock's only way out on a folding device)
    /// keeps its 34 semibold, and a profile's badge glyphs stay inside their fixed 26-point circle at any text size.
    @MainActor
    func test_fixedGlyphsKeepTheirSizes() {
        XCTAssertEqual(PlayerTabletopControlsView.unlockGlyphFont, .system(size: 34, weight: .semibold))
        XCTAssertEqual(ProfileSwitcherView.lockBadgeFont, .system(size: IconSize.badge, weight: .bold))
        XCTAssertEqual(ProfileSwitcherView.selectedBadgeFont, .system(size: IconSize.badge, weight: .heavy))
        XCTAssertNotEqual(ProfileSwitcherView.lockBadgeFont, .badge, "A Dynamic Type glyph outgrows its circle")
    }

    /// `PlinxApp/`, found from this file's location in the source tree.
    private static var appSourceRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }
}

/// A token resolved to sRGB components, for the value and contrast checks above.
private struct TokenColor {
    let red: Double
    let green: Double
    let blue: Double
    let opacity: Double

    init(_ color: Color) {
        let resolved = color.resolve(in: EnvironmentValues())
        red = Double(resolved.red)
        green = Double(resolved.green)
        blue = Double(resolved.blue)
        opacity = Double(resolved.opacity)
    }

    private init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
        opacity = 1
    }

    func isClose(to other: TokenColor, tolerance: Double = 0.004) -> Bool {
        abs(red - other.red) <= tolerance && abs(green - other.green) <= tolerance
            && abs(blue - other.blue) <= tolerance && abs(opacity - other.opacity) <= tolerance
    }

    /// This color drawn over an opaque background.
    func composited(over background: TokenColor) -> TokenColor {
        TokenColor(
            red: red * opacity + background.red * (1 - opacity),
            green: green * opacity + background.green * (1 - opacity),
            blue: blue * opacity + background.blue * (1 - opacity)
        )
    }

    /// How far two opaque colors are apart in their most different sRGB channel, from 0 to 1.
    func largestChannelDifference(from other: TokenColor) -> Double {
        max(abs(red - other.red), abs(green - other.green), abs(blue - other.blue))
    }

    /// WCAG contrast ratio of this color, composited over an opaque background.
    func contrastRatio(over background: TokenColor) -> Double {
        let composite = composited(over: background)
        let lighter = max(composite.luminance, background.luminance)
        let darker = min(composite.luminance, background.luminance)
        return (lighter + 0.05) / (darker + 0.05)
    }

    private var luminance: Double {
        func linear(_ channel: Double) -> Double {
            channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }
}
