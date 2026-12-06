# Design System Consolidation

Status: proposal, 2026-11-25, written against `feat/strimr-hard-fork` at
`21904d7`. Build steps land in order. Step 1 (baseline captures), step 2
(tokens moved into `PlinxUI/Tokens`, no visual change) and step 3 (Plinx token
values, radius tokens, `PlinxTheme` and `Background.colorset` retired) and
step 4 (`plinxGlass` roles, `plinxCardFocus`, the focus surface in PlinxUI)
and step 5 (one `PlinxButtonStyle`), step 6 (one `PlinxMediaCard` through
`MediaItemCard`), step 7 (one `PlinxStateView`), step 8 (every area, closed by
a final sweep on 2026-11-25; see the notes under step 8, including what was
left on purpose) and step 9 have landed, and the review of step 8 is
addressed (the area 4 and area 5 notes say what it changed). The Apple TV side
of step 8 is compiled, not run, and waits for the owner's Apple TV Remote pass
in the [fork plan](../maintenance/strimr-hard-fork-plan.md). The code wins over this
page. Each step updated [branding](branding.md) in the same change, and
branding stays the canonical description of the Plinx look.

This page audits where the app still looks like Strimr, or like several apps
at once, and proposes one Plinx design system with an ordered build plan. It
includes the fork plan's shrink item "share one media card"
([fork plan](../maintenance/strimr-hard-fork-plan.md#duplication-and-dead-code)).
It does not change the settings layout, which
[settings structure](settings-structure.md) owns, or the player chrome.

## Summary

- **Three style systems ship today.**
  1. `Packages/PlinxUI`: `PlinxBrand`, `PlinxTheme`, liquid glass, the focus
     surface, loading, and three components (`PlinxErrorView`,
     `PlinxMediaCard`, `plinxRefreshable`).
  2. Plinx pieces in the app target: color tokens, chrome buttons and tvOS
     card focus in `PlinxApp/App/ThemeExtensions.swift`, the action button in
     `PlinxApp/Views/Common/PlinxPageChrome.swift`, and the onboarding and
     settings chrome.
  3. Upstream's design system from Strimr #256 (`be98b80`, triaged in
     [the migration plan](../maintenance/strimr-contributions/15-upstream-main-migration-plan.md)),
     absorbed as `PlinxApp/Core/Views/Theme`: 9 files, 887 lines, used on
     1,053 lines in 130 absorbed files.
- **Plinx screens rarely use upstream tokens directly**: only
  `Motion.crossfade` in the player timeline. But 22 Plinx files depend on
  upstream pieces: artwork views, badges, skeletons, folder cards, carousels,
  the media detail sections and the player screen.
- **Most of the upstream styling is live.** Of the 130 absorbed files, 83 are
  reachable (624 lines). 26 are Seerr files (217 lines), which nothing opens
  until P5. 21 are Live TV files (212 lines), which nothing opens.
- **Plinx duplicates itself too.** Plinx has seven button styles (upstream
  adds three more), four glass recipes (upstream adds three), and three card
  focus treatments on Apple TV. At least seven media-card renderers appear in
  kid-facing flows, and a further PlinxUI card is never rendered by the app.
  `PlinxApp/Views` and `PlinxApp/App` use 18 different corner radii, 82
  hard-coded font sizes and 114 white-opacity literals.
- **Proposal:** one system in `Packages/PlinxUI`, made of tokens, surfaces and
  components, with thin app adapters for app types. Upstream's semantic token
  names stay, because 1,053 lines already use them, but their values become
  Plinx's. After the migration, screens use only tokens and shared components.

## Rules This Design Keeps

- **Kid safety and fail-closed filtering.** The design system adds no content
  path. The "unavailable" state never names a title the boundary refused,
  and the shared card renders only items it is given. It does no lookups.
- **Zero collection.** No component makes network calls or stores anything.
  Remembered UI state stays in local preferences.
- **No external links in kid UI.** No component has a link role. Links stay in
  parent-gated Settings (About and legal).
- **Settings are parent-gated, and their layout belongs to
  [settings structure](settings-structure.md).** Settings get the design
  system only through shared components and tokens, with the values they
  use today. This page does not move, merge or restyle a settings screen.
- **The player chrome is frozen.** These stay exactly as they are:
  - More Actions in the auto-hiding header, immediately before Settings
    (`PlinxApp/Views/Player/PlinxPlayerControlsView.swift:406-407`,
    `PlinxApp/Views/Player/PlinxPlayerControlButtons.swift:226-236`).
  - Every header button uses the Back button's glass, so they match in
    opacity (`PlinxPlayerControlButtons.swift:162-184`).
  - The timeline sits just above the time labels, with the lock row above
    the hump (`PlinxApp/Views/Player/PlinxPlayerControlLayout.swift:23-34`).
  - The hump's played color ends at its peak
    (`PlinxApp/Views/Player/PlinxPlayerTimelineView.swift:439-441`).
  - The tvOS player buttons and layout (`PlinxPlayerControlButtonsTV.swift`,
    `PlinxApp/Platform/tvOS/Player/Controls/PlayerControlsView.swift`).

  In these files, the only allowed edit is replacing a literal with a token
  of the identical value.
- **One implementation per concept** (`AGENTS.md`). Each step deletes what it
  replaces, in the same change.

## Audit

### How it was measured

Token search with `git grep` on the working tree at `21904d7`. "Token" means
a symbol declared in `PlinxApp/Core/Views/Theme` (for example `.textPrimary`,
`.cardMetadata`, `Motion.`, `LayoutMetrics.`, `actionButtonStyle(`,
`glassSurface(`) or in `MediaArtworkMetrics`. Counts are lines, not
occurrences. "Unreachable" means nothing outside the feature references the
screen. As in the fork plan's shrink review, confirm every deletion with a
build.

### 1. Upstream's design system (#256)

| File | Lines | Defines | Absorbed files using it |
|---|---:|---|---:|
| `Core/Views/Theme/Colors.swift` | 78 | Text, surface, stroke, scrim, badge, progress and Live TV colors (`:3-65`), Live TV guide tints (`:67-78`) | 100 |
| `Core/Views/Theme/Typography.swift` | 96 | `Font` roles, Dynamic Type on iOS and fixed sizes on tvOS (`:5-86`), `eyebrowStyle` (`:88-96`) | 94 |
| `Core/Views/Theme/Motion.swift` | 26 | Focus, crossfade, hero, controls, panel and showcase animations, with a Reduce Motion filter (`:3-26`) | 29 |
| `Core/Views/Theme/Metrics.swift` | 267 | `LayoutMetrics` (`:3-186`), `LiveTVGuideMetrics` (`:188-248`), `railBleed` (`:255-267`) | 57 |
| `Core/Views/Theme/GlassSurface.swift` | 79 | `glassSurface` (native Liquid Glass on 26), `videoOverlayGlass` (opaque on the first two Apple TV models), `overlayPanelSurface`, `videoTextShadow` (`:3-78`) | 20 |
| `Core/Views/Theme/ActionButtonStyle.swift` | 87 | Capsule buttons: white primary with black text on iOS (`:69-85`), and on tvOS the system `.borderedProminent` and `.bordered` with the native focus plate (`:13-28`) | 21 |
| `Core/Views/Theme/ChipButtonStyle.swift` | 87 | Option chips that turn white with black text once selected (`:22`, `:30-35`) | 9, plus `FilterChip` |
| `Core/Views/Theme/TileButtonStyle.swift` | 60 | Large rounded tiles for the tabletop (Duo) remote (`:6-49`). iOS only; excluded from tvOS (`PlinxApp/project.yml`) | 1 |
| `Core/Views/Theme/CardFocusStyle.swift` | 107 | Card lift on focus with shadow, no ring (`:4-39`), `cardLift` (`:48-77`), macOS `hoverLift` (`:79-107`) | 11 |

Related upstream pieces outside `Theme/`: `MediaArtworkMetrics` and
`mediaArtworkStyle` (radii 12, 14 and 24, plus a hairline;
`Core/Views/Media/MediaImageView.swift:3-51`), `FilterChip`
(`Core/Views/FilterChip.swift`) and `InsetListStyle`
(`Core/Views/InsetListStyle.swift`). Upstream's macOS branches are still
compiled out but present in `Metrics.swift`, `ActionButtonStyle.swift`,
`ChipButtonStyle.swift` and `CardFocusStyle.swift`.

### 2. Absorbed screens that still use it

There are 130 files: 105 in `PlinxApp/Core` and 25 in `PlinxApp/Platform`.

| Area | Kid-facing | Files | Token lines | Files |
|---|---|---:|---:|---|
| Media detail | Yes (iOS screen; tvOS uses the shared sections) | 16 | 137 | `Platform/iOS/MediaDetail/`: `DetailActionsRow`, `DetailHeroView`, `MediaDetailHeaderSection`, `MediaDetailView`, `SeasonEpisodesSection`. `Core/Features/MediaDetail/`: `CastSection`, `DetailFactsSection`, `DetailHeroTitle`, `DetailPlaybackCard`, `DetailRoundActionLabel`, `ExtrasSection`, `MediaCopyFinder`, `MediaFileInfoView`, `OtherEditionsButton`, `RelatedHubsSection`, `SeasonEpisodeComponents` |
| Person detail | Yes | 1 | 7 | `Core/Features/PersonDetail/PersonDetailView` |
| Shared media views | Yes | 18 | 102 | `Core/Views/Media/`: `ArtworkResourceView`, `Card/LandscapeMediaCard`, `Card/MediaCard`, `Card/MediaListRow`, `Card/PortraitMediaCard`, `EpisodeArtworkView`, `MediaCarousel`, `MediaFactsLine`, `MediaHubSection`, `MediaImageView`, `MediaTypeBadge`, `SkeletonViews`, `TitleLogoView`, `WatchStatusBadge`. `Core/Views/`: `FilterChip`, `FolderCard`, `InsetListStyle`, `ProfileInitialsAvatar` |
| Player overlays and panels (not the chrome) | Yes | 26 | 223 | `Core/Features/Player/`: `NextEpisodeOverlay`, `PauseScreenOverlay`, `PlaybackSettingsTrack`, `PlayerPromptCard`, `SleepTimerPromptOverlay`. `Core/Features/Player/Controls/`: `PlaybackOffsetBar`, `PlaybackStatisticsView`, `PlayerBadge`, `PlayerChapterTrayView`, `PlayerChapterViews`, `PlayerControlButtonStyle`, `PlayerFeedbackView`, `PlayerInfoPanelView`, `PlayerMediaInfoView`, `PlayerQueueView`, `SeekFeedbackView`, `SubtitleOverlayView`. `Platform/iOS/Player/`: `PlayerView`, `PlayerFoldLayout`, `Tabletop/PlayerTabletopControlsView`, `Controls/PlayerSubtitleAppearancePanel`. `Platform/tvOS/Player/`: `PlayerView`, `Controls/PlayerControlsView`, `Controls/PlayerSettingsOptionsView`, `Controls/PlayerSubtitleAppearanceView`, `Controls/PlayerZoomBar` |
| Playlists | Yes, except Add to Playlist (parent) | 4 | 23 | `Core/Features/PlaylistDetail/PlaylistEntryRow`, `PlaylistHeaderDetails`; `Platform/iOS/PlaylistDetail/PlaylistDetailView`; `Core/Features/Playlists/AddToPlaylistView` |
| Downloads and offline | Yes (iOS) | 3 | 44 | `Core/Features/Downloads/DownloadRowViews`, `Platform/iOS/Downloads/ShowDownloadSelectionSheet`, `Core/Offline/Views/OfflineViews` |
| Library | Yes | 2 | 4 | `Core/Features/Library/LibraryBrowseFiltersView` (tvOS filter sheet), `Platform/tvOS/Shared/State/MediaFocusModel` (motion only) |
| Manage and toasts | Parent (toasts also in the player) | 5 | 42 | `Core/Features/Artwork/ArtworkPickerView`, `Core/Features/Match/MatchSearchView`, `Core/Features/MediaDetail/MediaDeletionView`, `Core/Views/TaskPresentation`, `Core/Views/Toast/ToastHost` |
| Settings subpages and profiles | Parent (layout owned by settings structure) | 8 | 42 | `Core/Features/Settings/AccountsSettingsView`, `LibrarySettingsLabel`; `Core/Features/Auth/ServerSelection/CustomServerAddressView`; `Core/Features/Profiles/BorrowConnectionView`, `ProfileDetailView`, `ProfilesSettingsView`; `Core/Features/Auth/ProfileSelection/PINEntryView`, `ProfilePickerComponents` |
| **Reachable total** | | **83** | **624** | |
| Seerr | No: nothing opens it until P5 | 26 | 217 | `Core/Features/Seerr/` (4), `Core/Views/Seerr/` (14), `Platform/iOS/Seerr/` (1), `Platform/tvOS/Seerr/` (4), `Platform/tvOS/Shared/Views/EpisodeSkeletonCard`, `SeasonPillButton`, `SeerrHeroView` |
| Live TV | No: `LiveTVServersView` has no caller | 21 | 212 | `Core/Features/LiveTV/` (17), `Core/Features/Player/Live/` (4) |

These files use system styling that is not Plinx's, even without tokens:

- `ContentUnavailableView` for empty states in 16 Core files and one Platform
  file, for example `HubDetailView.swift:51-58` (since deleted; every
  platform's "see all" page is `PlinxHubDetailView`),
  `PersonDetailView.swift:52-60`, `OfflineViews.swift:120` and
  `ServerScopedView.swift:16`.
- `.buttonStyle(.bordered)` in `MediaDetailTrackSelectionView.swift:99`,
  `OtherEditionsButton.swift:69` and `PlayerQueueView.swift:93`.
- `Color("Background")` (or `UIColor(named: "Background")`) in 9 places in
  6 files: `TaskPresentation.swift:133`, `SeerrRequestsView.swift:76`, two
  tvOS Seerr screens and two Live TV guide files. It reads an asset catalog color that duplicates the shell (see
  [assets](#5-assets)).

### 3. Plinx files that depend on upstream pieces

| Plinx file | Upstream pieces it uses |
|---|---|
| `Views/Home/PlinxHomeCards.swift` | `MediaImageView`, `MediaArtworkPlaceholder` |
| `Views/Home/PlinxTVBrowseHero.swift` | `ArtworkResourceView` |
| `Views/Library/LibraryMediaCards.swift` | `ItemArtworkView`, `WatchStatusBadge`, `PosterSkeletonCard`, `LandscapeSkeletonCard` |
| `Views/Library/LibraryContentViews.swift` | `FolderCard`, `MediaCarousel.Layout`, `ContentUnavailableView` |
| `Views/Library/LibraryTVContentViews.swift` | `FolderCard`, `LibraryBrowseFiltersView`, `ContentUnavailableView` |
| `Views/Library/PlinxLibraryDetailView.swift` | `MediaCarousel.Layout` |
| `Views/Library/PlinxLibraryView.swift` | `ArtworkResourceView` |
| `Views/Search/PlinxSearchView.swift` | `ItemArtworkView` |
| `Views/Collection/PlinxCollectionDetailView.swift` | `MediaImageView`, `ContentUnavailableView` |
| `Views/Playlist/PlinxPlaylistDetailView.swift` | `PlaylistDetailView` (iOS), `ContentUnavailableView` |
| `Views/MediaDetail/PlinxMediaDetailView.swift` | `MediaDetailView` (iOS); on tvOS `CastSection`, `ExtrasSection`, `RelatedHubsSection`, `TitleLogoView`, `EpisodeArtworkView` |
| `Views/Root/RootTabView+Navigation.swift` | `HubDetailView` (since deleted: the route opens `PlinxHubDetailView`), `PersonDetailView` |
| `Views/Downloads/PlinxDownloadsGridView.swift` | `DownloadsStorageSummaryView` |
| `Views/Player/PlinxPlayerView.swift` | `PlayerWrapper` (upstream `PlayerView`) |
| `Views/Player/PlinxPlayerControlsView.swift` | `PlayerBadge` |
| `Views/Player/PlinxPlayerControlButtons.swift` | `PlayerTracksMenu` |
| `Views/Player/PlinxPlayerTimelineView.swift` | `Motion.crossfade` (`:216`, `:249`, `:378`) |
| `Views/Auth/ProfileSwitcherView.swift` | `ProfilesSettingsView` |
| `Views/Auth/ProfileSwitcherView+tvOS.swift` | `ProfilesSettingsView`, `TaskModalNavigationView` |
| `Views/Auth/SelectServerView.swift` | `CustomServerAddressView` |
| `Views/Settings/PlinxAccountsSettingsView.swift` | `AccountsSettingsView`, `ServerDetailView` |
| `Views/Settings/PlinxSettingsView.swift` | `SettingsStorageView` |

The artwork loaders (`MediaImageView`, `ArtworkResourceView`,
`ItemArtworkView`, `TitleLogoView`, `EpisodeArtworkView`) are data plumbing
and stay. Only their placeholders and corner treatment are styling.

### 4. Plinx's own duplicates

| Concept | Implementations today | Notes |
|---|---|---|
| Primary and secondary buttons | `LiquidGlassButton` (`Packages/PlinxUI/.../LiquidGlassButton.swift:33-127`); `PlinxActionButtonStyle` (`Views/Common/PlinxPageChrome.swift:24-84`); the tvOS branch of `PlinxOnboardingActionButton` (`Views/Auth/PlinxOnboardingChrome.swift:262-288`); `PlinxChromeActionButton` (`App/ThemeExtensions.swift:264-295`); `PlinxCompactDestructiveButton` (`PlinxPageChrome.swift:86-110`); `PlinxSettingsActionButtonStyle` (`Views/Settings/PlinxSettingsChrome.swift:156-160`, `:250-271`). Upstream adds `actionButtonStyle`, `ChipButtonStyle` and `TileButtonStyle` | Branding calls `LiquidGlassButton` "the canonical branded button" (`docs/product/branding.md:588`), but only the parental gate uses it (`Views/ParentalGateView.swift:185`). The onboarding screens use `PlinxActionButtonStyle`. iOS media detail's Play uses upstream's white capsule (`Platform/iOS/MediaDetail/DetailActionsRow.swift:212`), although the comment on `PlinxActionButtonStyle` still says media detail uses it (`PlinxPageChrome.swift:19-23`) |
| Icon (chrome) buttons | `PlinxChromeButton` and `PlinxChromeIconLabel` (`ThemeExtensions.swift:152-260`: ultra-thin material, accent stroke 35%, no shadow); `PlayerHeaderButtonChrome` (`PlinxPlayerControlButtons.swift:164-184`: thin material, accent stroke 42%, accent shadow) | Two recipes for the same role |
| Glass | `LiquidGlassModifier` and `LiquidGlassBackgroundModifier` (`LiquidGlassModifiers.swift:17-87`: thin material, white hairline at 45%, highlight and depth shadows); the two chrome recipes above; `PlinxActionButtonStyle`'s accent glass. Upstream adds `glassSurface`, `videoOverlayGlass` and `overlayPanelSurface` | Only upstream's recipes handle Reduce Transparency and the first two Apple TV models |
| tvOS card focus | `plinxTVCardFocusArtwork` (`ThemeExtensions.swift:302-348`: 4-point accent ring outside the artwork, glow, scale 1.08), used by Home and Library; `plinxFocusSurface` used as card focus (`Views/Collection/PlinxCollectionDetailView.swift:224-228`); upstream `cardFocusStyle` (lift and shadow, no ring), used by every detail rail, hub detail and person detail | Branding prescribes the 4-point accent border (`branding.md:942`) |
| Media cards | `HomeMediaCardBody` (`Views/Home/PlinxHomeCards.swift:68-208`); `PlinxLibraryMediaCard` (`Views/Library/LibraryMediaCards.swift:130-240`); upstream `MediaCard` (`Core/Views/Media/Card/MediaCard.swift:3-143`); the search grid card (`Views/Search/PlinxSearchView.swift:334-366`); the collection card (`PlinxCollectionDetailView.swift:221-245`); the downloads poster (`Views/Downloads/PlinxDownloadsGridView.swift:403-428`); `YoutarrVideoCard` (`Views/Youtarr/YoutarrCards.swift:57`). `PlinxMediaCard` in PlinxUI (`Views/PlinxMediaCard.swift`) has no app caller and is used only by PlinxUI snapshot tests | Corner radii 8, 10, 11, 12, 14, 16 and 18. Four watched badges and three progress bars. See [the card comparison](#the-card-comparison) |
| Empty and error states | `PlinxErrorView` (PlinxUI, used by Home, Library and Collection); `ContentUnavailableView` (4 kid-facing Plinx files plus 17 absorbed files); `YoutarrExploreStateView`; `PlinxOnboardingErrorMessage` (`PlinxOnboardingChrome.swift:230-258`) | No shared empty state exists |
| Loading | `PlinxLoadingStateView` (PlinxUI) and `PlinxBrandedLoadingView` (`Views/Common/PlinxBrandedLoadingView.swift`), which wraps it and adds the wordmark; upstream skeletons (`Core/Views/Media/SkeletonViews.swift`) | Mostly consistent. The skeletons are not in branding |
| Theme container | `PlinxTheme` (palette, glass, springs, typography), injected at `App/PlinxApp.swift:194` and read by 4 views | `PlinxTheme.Typography` and `plinxStyle` have no app caller. `Palette.accent` is fixed teal (`PlinxTheme.swift:187`), so the views that read it ignore the parent's accent choice (`PlinxErrorView.swift:30`, `Views/Auth/ProfileSwitcherView+tvOS.swift:412`) |
| Literals | 18 corner radii, 82 `.font(.system(size:))` and 114 `white.opacity(` in `PlinxApp/Views` and `PlinxApp/App`. The absorbed code has 11 and 19 | Mostly in auth, the profile switcher, settings and the downloads grid |

#### The card comparison

| | Home (`PlinxHomeCards.swift`) | Library (`LibraryMediaCards.swift`) | Upstream (`MediaCard.swift`) |
|---|---|---|---|
| Corner radius | 11 iOS, 18 tvOS (`:90-96`) | 14 (`:144`) | 14 (`MediaArtworkMetrics`) |
| Watched badge | Accent rounded square with a checkmark (`:132-148`) | Upstream `WatchStatusBadge`: dark pill or circle (`:200-202`) | `WatchStatusBadge`, hidden when the stored upstream setting is off |
| Progress | 8-point bar flush with the bottom edge, accent on 30% white, black stroke (`:151-166`) | `ProgressView` inset 10 points, accent (`:203-211`) | 4-point capsule inset 10 points, white on 25% white (`:183-199`) |
| Title | `.caption.bold()` iOS, `.subheadline.bold()` tvOS, white (`:98-104`) | `.subheadline`, or `.footnote` on small tvOS cards (`:225-231`) | `.cardTitle`, dimmed to 45% on tvOS while unfocused (`:127-142`) |
| tvOS focus | `plinxTVCardFocusArtwork` with a 14-point halo inset (`:169-173`) | `plinxTVCardFocusArtwork` (`:212-214`) | `cardFocusStyle` lift (`:28-31`) |
| Long press | Quick actions (`:5-66`) | None on the card | Context menu |
| Extras | tvOS labels fade with the artwork's scroll position (`:192-203`) | Tertiary label, offline dimming | Download badge, offline dimming, spoiler-aware labels |

### 5. Assets

| Asset | Origin | Status |
|---|---|---|
| `AppIcon`, `AppIconTV`, `Brand*` (8), `LaunchGradient`, `LaunchHeroIdentity` | Plinx | Canonical (branding). No Strimr art remains |
| `Background.colorset` | Added in `fd84376` so absorbed code compiles | Duplicates `PlinxBrand.shell` (`#0B120E`). Its readers (9 places in 6 files) bypass the token. Delete it once they use `.appBackground` |
| `rating.imdb`, `rating.rt`, `rating.rt.audience`, `rating.tmdb`, `rating.rt.rotten`, `rating.rt.spilled` | Simple Icons (`rating.imdb`, `rating.rt`, `rating.tmdb`, added in `2cab96a`); OpenMoji's popcorn U+1F37F, unchanged (`rating.rt.audience`, CC BY-SA 4.0, credited in the licenses screen); the rotten splat and the spilled popcorn drawn for Plinx | Third-party rating marks beside each score (`MediaRatingLabel` in `Views/MediaRatingLabel.swift`), drawn by `MediaRatingsLine` on the title page, the Apple TV hero and the player's info, and for a playlist row's first score. A Rotten Tomatoes score under 60% takes the rotten or spilled mark. Keep; they are attribution, not links |
| PlinxUI `plinx_loading_logo` | Plinx | Used by the regular loading indicator. Keep |
| Icons | SF Symbols everywhere; no custom icon files | Weights and glyph choices vary. The components below fix one glyph per state and one weight per role |

Strimr appears in shipped UI only as attribution: the licenses list and About
(`Core/Features/Settings/OpenSourceLicense.swift:25-27`,
`Views/Settings/PlinxSettingsView.swift:429-431`). That is required and stays.

### 6. About and licenses

Upstream's About and licenses page (#263) did not come across. The page is
Plinx's own `PlinxLicensesSettingsView`
(`Views/Settings/PlinxLicensesSettingsView.swift`), which reads upstream's
license data (`OpenSourceLicense` and the bundled `License-*.txt`). It is
parent-gated, already uses the Plinx settings rows on tvOS, and its source
links stay inside Settings. The settings design owns its layout, so it is out
of scope here beyond tokens.

### 7. Defects found along the way

These are wrong today, not just inconsistent.

1. **The error state's retry button is nearly unreadable.** The
   `LiquidGlassButton` `.glass` treatment draws its label in
   `palette.onPrimary`, which is the shell color, on dark thin material
   (`LiquidGlassButton.swift:86-89`). `PlinxErrorView`'s "Try again"
   (`Packages/PlinxUI/Sources/PlinxUI/Views/PlinxErrorView.swift:40`) is the
   only caller, on Home, Library and Collection errors. Branding says this
   button has white text (`branding.md:1187`).
2. **`PlinxErrorView` bounces forever and ignores Reduce Motion**
   (`PlinxErrorView.swift:3-12`, `.symbolEffect(.bounce, options: .repeating)`).
   Branding forbids repeated bounce (`branding.md:196-198`).
3. **On Apple TV, upstream buttons show the native white focus plate.** This
   affects the Up Next and sleep-timer prompts (`PlayerPromptCard.swift:92`,
   `:98`), profile management (`ProfilesSettingsView.swift:92`,
   `ProfileDetailView.swift:258`) and parent task sheets
   (`TaskPresentation.swift:207-209`), through `ActionButtonStyle.swift:13-28`.
   Branding forbids that plate (`branding.md:1142-1146`).
4. **Apple TV detail rows use upstream card focus.** Cast, Extras and Related
   on More Info, plus hub and person detail, lift without the accent ring, and
   their titles sit at 45% opacity until focused (`MediaCard.swift:127-142`).
   That contradicts `branding.md:942` and the rule against low-contrast copy
   on kid screens (`branding.md:493`).
5. **iOS media detail Play is upstream's white capsule with black text**
   (`DetailActionsRow.swift:212`, `ActionButtonStyle.swift:69-85`). Every
   other primary action in the app is accent glass.
6. **VoiceOver reads the branding test hooks aloud.** The hooks are
   accessibility values in release builds: "liquidGlassPrimary"
   (`Views/Auth/SignInView.swift:204`), "greenBrandPrimary" and
   "darkOnBrandGradient" (`ParentalGateView.swift:78`, `:142`, `:191`),
   "heroAnimatedBeaconWithWordmark" (`PlinxBrandedLoadingView.swift:75`), and
   asset names on logos (`Views/Common/PlinxBrandLogoView.swift:116`, `:166`).
7. **One branding UI test can no longer pass.**
   `test_playerSettings_usesBrandedSelectionRows_withoutPlaybackSpeed`
   (`PlinxApp/UITests/BrandingUITests.swift:155-172`) looks for English and
   Spanish track rows, but the `playerSettings` route is now a placeholder
   (`Views/PlinxContentView.swift:554-568`).
8. **The PlinxUI snapshot tests cover a card the app never shows**
   (`Packages/PlinxUI/Tests/PlinxUITests/SnapshotHarnessTests.swift:42-86`,
   `Fixtures/TestFixtures.swift:45`, and the five `Snapshots/*` suites).
9. **Some upstream components have no caller.** Each appears only in its own
   file: `MediaListRow` (`Core/Views/Media/Card/MediaListRow.swift:77`; its
   metrics and highlight are used by `PlaylistEntryRow`), `ListRowSkeleton`
   (`SkeletonViews.swift:156`), `PINEntryPad` (`PINEntryView.swift:5`),
   `DownloadRow` and `DownloadsOfflineBanner` (`DownloadRowViews.swift:48`,
   `:56`). In `ProfilePickerComponents.swift`, `ProfilePickerBackground`,
   `ProfileAvatarView`, `ProfileNameLabel`, `ShakeEffect`,
   `CenteredFlowLayout` and `ProfileEntranceView` are unused. PlinxUI has the
   same problem with `PlinxPlaceholderView`, `PlinxieLoadingView` and
   `BabyLockModifier`.

## Target: One Plinx Design System

### Layers

```text
Packages/PlinxUI                         (no app types, snapshot-tested)
  Tokens/      PlinxBrand, color roles, type roles, radii, metrics, Motion
  Surfaces/    plinxGlass(role), plinxFocusSurface, plinxCardFocus
  Components/  PlinxButtonStyle, PlinxMediaCard (+ badge, progress,
               placeholder), PlinxStateView, PlinxLoadingStateView and
               PlinxLoadingIndicator, PlinxRequestStatusBadge
        |
PlinxApp/Views/Common                    (adapters that know app types)
  MediaItemCard            MediaDisplayItem -> PlinxMediaCard
  PlinxChromeButton        chrome size preference + localized labels
  PlinxBrandedLoadingView  app transition with the wordmark asset
  PlinxBrandingSemantics   test hooks, Debug builds only
        |
PlinxApp/Core, Platform, Views           (screens: tokens and components only)
```

The rule: a screen does not declare its own colors, corner radii, fonts,
glass or button styles. If a screen needs one that is missing, add a token or
a component variant and document it in branding.

### Tokens

**Names.** Keep upstream's role names (`.textPrimary`, `.surfaceSubtle`,
`Font.cardTitle`, `Motion.focus`, `LayoutMetrics.pageMargin`), declared
`public` in PlinxUI. 1,053 lines already use them, they describe roles rather
than values, and keeping them keeps future hand-ports from upstream cheap.
See [decision 1](#1-where-the-tokens-live-and-what-they-are-called).

**Colors.** Proposed values; changes are in bold.

| Role | Today | Plinx value | Why |
|---|---|---|---|
| `textPrimary` | white | white | |
| `textSupporting` (new; replaces `brandSecondary`) | `Color(white: 0.82)` in `ThemeExtensions.swift:26` | `Color(white: 0.82)` | Rename only. Onboarding and supporting copy (`branding.md:294-300`) |
| `textSecondary` | white 65% | white 65% | Metadata |
| `textTertiary` | white 45% (4.4:1 on the shell) | **white 55% (6.1:1)** | Kid screens need no low-contrast helper copy (`branding.md:493`). See [decision 8](#8-text-levels) |
| `selectionAccent` | `.brandPrimary`, the accent | `.accentColor` | |
| `surfaceSubtle` | white 9% | **white 8%** | Settings rows already use 7% and 8% (`PlinxSettingsChrome.swift:191`, `:262`) |
| `surfaceRaised` | white 14% | white 14% | |
| `surfaceSolid` (new) | `PlinxBrand.surface` literal in 13 Plinx files | `PlinxBrand.surface` | Opaque surface on Apple TV and behind focus |
| `strokeSubtle` | white 18% | white 18% | |
| `strokeAccent` (new) | literals from 35% to 68% | accent 42% (resting) | The chrome and button stroke |
| `overlayScrim` | black 60% | black 60% | |
| `badgeBackground` | black 65% | black 65% | |
| `progressTrack` | white 25% | **white 30%** | Matches Home (`PlinxHomeCards.swift:154`) |
| `progressBuffered` | white 55% | white 55% | |
| `progressFill` | white | **`.accentColor`** | Home and Library already fill with the accent; progress is state (`branding.md:1166-1167`). The player timeline does not use this token |
| `destructive` (new) | `.red` literals | `Color.red` | Log out, delete, remove |
| `warning` (new) | `.yellow` in `PlinxTheme`, orange in onboarding | `.orange` | One caution color (`PlinxOnboardingChrome.swift:243-254`) |
| `appBackground` | token, plus `Color("Background")` in 6 files | `PlinxBrand.shell` | Delete `Background.colorset` |
| `liveIndicator`, `recordingIndicator`, `LiveTVCategory.guideTint` | shared tokens | Move next to the Live TV code | Not shared roles |

`PlinxTheme.Palette` is retired. The accent is always the root `.tint`
(`App/PlinxApp.swift`), and nothing reads a fixed teal "accent".

**Type.** Role-based, with Dynamic Type on iPhone and iPad and fixed sizes on
Apple TV. Everything renders SF Rounded through the root
`.fontDesign(.rounded)` (`App/PlinxApp.swift:204`).

| Role | iPhone and iPad | Apple TV | Replaces |
|---|---|---|---|
| `heroTitle` | `.largeTitle.bold()` | 56 bold | `PlinxTheme` `display` |
| `sectionTitle` | **`.title3.bold()`** (was semibold) | **30 bold** (was 36 semibold) | Home's section title (`Views/Home/PlinxHomeView.swift:639-645`, `branding.md:899-900`) |
| `tileTitle` | `.title2.bold()` | 38 bold | |
| `rowTitle` | `.headline` | 30 semibold | `PlinxTheme` `heading`; tvOS settings rows (`branding.md:1039-1040`) |
| `cardTitle` | `.subheadline.weight(.semibold)` | **24 semibold** (was medium) | Home and Library title fonts |
| `cardMetadata` | `.caption` | 20 | Home `.caption2`, Library `.footnote` |
| `bodyText` | `.body` | 26 | `PlinxTheme` `body` |
| `facts` | `.subheadline` | 24 | |
| `eyebrow` | `.caption2.weight(.semibold)`, uppercase | 18 semibold | The onboarding "grown-up" eyebrow |
| `badge` | `.caption2.bold()` | 18 bold | |
| `buttonLabel` (new) | `.title3.bold()` primary, `.headline` secondary | 28 bold primary, 24 bold secondary | `PlinxActionButtonStyle` (`PlinxPageChrome.swift:51`), tvOS onboarding (`PlinxOnboardingChrome.swift:271`), tvOS settings actions (`PlinxSettingsChrome.swift:256`) |

`PlinxTheme.Typography` and `plinxStyle` are retired; see
[decision 3](#3-type-scale). Brand-moment sizes that are really layout,
such as the 40 and 58-point sign-in headline and the home lockup, stay in
`PlinxBrandLayoutMetrics`. Monospaced digits stay allowed.

**Corner radii.** Nine tokens replace 18 literals.

| Token | Value | Use |
|---|---:|---|
| `badge` | 6 | Small status marks |
| `compact` | 12 | Compact glass, small controls, search fields |
| `card` | 14 iPhone and iPad, 18 Apple TV | Media artwork ([decision 6](#6-card-geometry-and-focus)) |
| `control` | 16 | Secondary buttons, tvOS header controls, settings action buttons |
| `row` | 18 | tvOS settings rows, list rows, the focus surface default |
| `controlLarge` | 20 | Primary buttons, tvOS onboarding actions |
| `glass` | 22 | Default glass |
| `overlay` | 24 iPhone and iPad, 28 Apple TV | Panels over video (Up Next, info panel) |
| `hero` | 28 | Hero glass |

`PlinxPlayerControlLayout.headerCornerRadius` stays where it is (frozen).

**Metrics.** Move `LayoutMetrics`' platform-generic values (page margin, chip
spacing, rail insets and spacing, cast sizes) to PlinxUI. Card sizes move into
`PlinxMediaCard`. `LiveTVGuideMetrics` moves next to Live TV, and the macOS
branches go. Where `LayoutMetrics` and the Plinx shell disagree (for example,
the 16 or 24-point page margin against `PlinxPageHeaderMetrics`' 20 or 42),
the shell wins, because it owns the leading guide (`branding.md:918-931`).

**Motion.** Keep `Motion` and its Reduce Motion filter. Set `focus` to a
0.18-second ease-out (`branding.md:196`; it is 0.12 today). Add `press`
(spring 0.25/0.8, from `PlinxActionButtonStyle`) and `interactive` (spring
0.3/0.7, from `PlinkButtonStyle`). `PlinxTheme.Springs` is retired; `bouncy`,
`gentle` and `snappy` have no caller.

### Surfaces

`plinxGlass(_ role:)` is one modifier with four roles. Every role falls back
to an opaque surface under Reduce Transparency, a fallback that only
upstream's recipes have today.

| Role | Recipe | Replaces |
|---|---|---|
| `.chrome(isActive:)` | Thin material, `strokeAccent` (85% when active), accent shadow 14% radius 10 y 6. Glyph in the accent on the shell, white over video | `PlinxChromeIconLabel`, `PlayerHeaderButtonChrome` ([decision 4](#4-chrome-glass)) |
| `.control(.standard / .compact / .hero)` | Thin material, white hairline, highlight and depth shadows from today's `PlinxTheme.Glass` variants (`branding.md:538-563`) | `liquidGlassStyle`, `liquidGlassBackground` |
| `.panel` | Black 50% base, thin material, white hairline, black 35% shadow radius 30 y 8 | `overlayPanelSurface`, the quick-action sheet glass |
| `.video` | `.panel` over playing video; opaque black 88% on Apple TV HD and the first Apple TV 4K | `videoOverlayGlass`; keeps upstream's `DeviceCapabilities` check |

Focus:

- `plinxFocusSurface(isSelected:isFocused:style:)` stays for buttons, rows and
  chips. `PlinxFocusSurfaceStyle.tvSettings` moves from
  `PlinxSettingsChrome.swift:141-154` into PlinxUI next to `calmPremium`,
  unchanged.
- `plinxCardFocus(isFocused:)` is today's `plinxTVCardFocusArtwork`, moved
  unchanged. It is the only card focus on Apple TV.
- Upstream's `CardFocusStyle`, `cardLift` and `hoverLift` are deleted.

### Components

#### Media card

`PlinxMediaCard` lives in PlinxUI and is presentation only. Artwork comes in
as a view, so the package needs no app types. The app adapter
`MediaItemCard` turns a `MediaDisplayItem` into a card. See
[decision 7](#7-where-the-shared-card-lives).

| Part | Specification |
|---|---|
| Shapes | `.poster` (2:3), `.landscape` (16:9), `.folder` (replaces `FolderCard`) |
| Artwork | Clipped to the `card` radius with a 1-point white 8% hairline. While loading or unavailable: a `surfaceSubtle` block with a 20% white type glyph (replaces `MediaArtworkPlaceholder` and the gray rectangle in `ItemArtworkView`) |
| Badge (top trailing, 8-point inset) | `PlinxCardBadge`: `.watched` (checkmark in a `badgeBackground` circle), `.unwatched(count)` (count in a `badgeBackground` capsule), `.downloaded` and `.downloading(progress)` (iOS only), or none. Continue Watching shows no watched badge |
| Progress | `PlinxCardProgress`: a capsule inset 10 points from the artwork's bottom edge, 4 points tall (6 on Apple TV), `progressFill` on `progressTrack`. Its accessibility value is a percentage |
| Labels | Up to three lines: `cardTitle` in `textPrimary`, then `cardMetadata` in `textSecondary`, each on one line. They are never dimmed on Apple TV. An option fades them with the artwork's scroll position on tvOS (Home today) |
| Focus | `plinxCardFocus` on the artwork only, with a reserved halo. Labels do not move |
| Interaction (adapter) | Tap opens. Long press opens quick actions and never also opens the item (`PlinxHomeCards.swift:5-66`). tvOS reports focus to `MediaFocusModel` |
| State (adapter) | Offline dimming on iOS. Ignores the stored upstream interface settings (poster size, watch badges, card labels, spoiler protection), which drive no Plinx screen ([settings structure](settings-structure.md)) |
| Identifiers | Passed in by the caller, so `home.card.<section>.<index>` and `home.thumbnail.<section>.<index>` survive for the UI tests |
| Placeholder | `PlinxMediaCard.placeholder(shape:width:showsLabels:)`, the same footprint in `surfaceSubtle` (replaces `PosterSkeletonCard`, `LandscapeSkeletonCard` and `PlinxLibraryCardPlaceholder`) |

```text
iPhone poster, resting              Apple TV poster, focused
                                    (ring outside the artwork; x1.08;
                                     accent glow; labels stay white)
 +--------------+                    ##################
 |          (v) |  <- watched        #+--------------+#
 |              |     badge          #|          (3) |#  <- unwatched
 |   ARTWORK    |                    #|              |#     count
 |              |                    #|   ARTWORK    |#
 |              |                    #|              |#
 | [=====-----] |  <- progress       #| [=====-----] |#
 +--------------+     inset 10       #+--------------+#
  Moana             <- cardTitle     ##################
  2016 - PG         <- cardMetadata    Moana
                                       2016 - PG

Landscape, Continue Watching         Placeholder (same footprint)
 +---------------------------+        +--------------+
 |                           |        |..............|
 |          ARTWORK          |        |..............|  <- surfaceSubtle
 |                           |        |..............|
 | [===========------------] |        +--------------+
 +---------------------------+         ________          title height, 80%
  The Big Race                         ____              metadata, 50%
  S2 - E4 - 12 min left

Folder
 +---------------------------+
 |  [ ]                      |  <- folder glyph, surfaceRaised fill
 |      Holiday Specials   > |     rowTitle, chevron in textSecondary
 +---------------------------+
```

#### Buttons

`PlinxButtonStyle` is one style with roles and a platform branch. On iPhone
and iPad it is today's `PlinxActionButtonStyle` with the `PlinkButtonStyle`
press and a haptic. On Apple TV it is a `surfaceSolid` fill with
`plinxFocusSurface`, and the native focus plate is disabled (from
`PlinxOnboardingChrome.swift:262-288` and
`Views/Common/PlinxTVFocusButton.swift:7-23`).

| Role | iPhone and iPad | Apple TV | Replaces |
|---|---|---|---|
| `.primary` | Ultra-thin glass with 30% accent fill, `controlLarge` radius, minimum height 64, white `buttonLabel`, accent glow | `surfaceSolid` with 32% accent fill, white, minimum height 72 | `PlinxActionButtonStyle(.primary)`, upstream `.primary`, iOS detail Play |
| `.secondary` | Ultra-thin glass with 18% accent fill, `control` radius, minimum height 52, label in the accent | `surfaceSolid`, white label | `PlinxActionButtonStyle(.secondary)`, upstream `.secondary` |
| `.destructive` | `.secondary` geometry with a `destructive` stroke and label | Same, with a destructive glyph tint | `PlinxCompactDestructiveButton`, upstream red labels |
| `.brand` | Lime-to-teal gradient, shell label. **Parental gate only** | Shell fill with a gradient border (unchanged) | `LiquidGlassButton(treatment: .brand)` |
| `.chip(isSelected:)` | Capsule; resting `surfaceRaised` with a white label; selected 30% accent fill, accent stroke, white label and a checkmark | Same, with focus from `plinxFocusSurface` | `ChipButtonStyle`, `chipAppearance`, `FilterChip` |
| `.tile(isProminent:)` | `row` radius tile, `surfaceRaised`; prominent uses the `.primary` fill | n/a | `TileButtonStyle` (tabletop remote) |

Icon buttons stay `PlinxChromeButton` (app layer, for the size preference and
labels), drawn with `plinxGlass(.chrome)`.

```text
iPhone and iPad

 Primary: one per screen
 +==========================================+
 ||  >  Play                               ||   accent glass, 30% fill
 +==========================================+   1.5pt accent stroke, glow
                                                pressed: x0.96, 2pt stroke
 Secondary                  Destructive
 +--------------------+     +--------------------+
 |  v  Watched        |     |  x  Remove         |  red stroke and label
 +--------------------+     +--------------------+

 Chips                                     Chrome icon button
 ( All )  ( v Movies )  ( Shows )          +------+
   ^ resting  ^ selected: accent fill      |  <   |  52pt, radius 14
             + stroke + checkmark          +------+  thin glass, 42% accent
                                                     stroke, accent glyph

Apple TV

 Resting                            Focused
 +----------------------------+     #==============================#
 |  >  Play                   |     #  >  Play                     #  3pt lime-to-teal
 +----------------------------+     #==============================#  ring, lime glow,
  surfaceSolid + 32% accent          fill +12% accent, x1.035,         no native plate
  white label

Parental gate only (unchanged)
 +==========================================+
 |##############  Unlock  ##################|   lime-to-teal fill, shell label
 +==========================================+
```

#### Glass surfaces

```text
Panel over video (Up Next, sleep timer, info panel): plinxGlass(.panel or .video)
 +--------------------------------------------------------+
 |  +----------+   UP NEXT                    <- eyebrow   |
 |  |  thumb   |   The Big Race               <- tileTitle |
 |  +----------+   S2 - E4 - starts in 8s     <- facts     |
 |                        [  Play now  ]  [ Not now ]     |
 +--------------------------------------------------------+
  black 50% base + thin material + white hairline,
  radius 24 (28 on Apple TV), black 35% shadow r30 y8.
  Apple TV HD, first Apple TV 4K, Reduce Transparency: opaque black 88%.

Toast: plinxGlass(.panel), radius 24
 +---------------------------------------+
 |  (v)  Metadata refreshed              |   rowTitle, textPrimary
 |       The Big Race                    |   facts, textSecondary
 +---------------------------------------+
```

#### Empty, error, offline, unavailable and loading

`PlinxStateView(kind:title:message:action:)` lives in PlinxUI. It shows one
static glyph and never repeats an animation. It takes
`LocalizedStringResource` text. A retry action appears only on errors, and an
offline action only when Downloads exists.

| Kind | Glyph | Default copy (Plinx table) | Action |
|---|---|---|---|
| `.empty` | `sparkles.tv` | "Nothing here yet" / "Ask a grown-up to add videos." | None |
| `.error` | `wifi.exclamationmark` | "We couldn't reach your videos" / "Check the Wi-Fi, then try again." | Secondary "Try again" |
| `.offline` | `wifi.slash` | "You're offline" / "Your downloads still work." | Secondary "Go to Downloads" (iOS) |
| `.unavailable` | `eye.slash` | "This isn't available" | None. Never shows the requested title |

```text
Empty                                Error
        +-------+                            +-------+
        |   *   |  64pt glyph, accent,       |  !))  |
        +-------+  surfaceSubtle circle      +-------+
     Nothing here yet   <- sectionTitle   We couldn't reach your videos
  Ask a grown-up to add <- bodyText,      Check the Wi-Fi, then try again.
         videos.           textSecondary      +-----------------+
                           max 320pt          |  ~  Try again   |  secondary
                                              +-----------------+

Loading inside a screen              Inline, in a row or button
        +------+                          [::] Loading more   compact 20pt
        | [::] |  regular beacon,                             (30 on tvOS),
        +------+  appears after 0.18s                         no logo
     Loading Movies   <- optional label

App transition (unchanged): hero beacon with the full-color loop and the
white wordmark, centered on the ambient shell (branding "Loading system").
```

Loading keeps today's roles (`PlinxLoadingStateView`: app transition,
content, inline, playback). `PlinxBrandedLoadingView` stays the only app
transition entry, because the wordmark asset lives in the app catalog. Card
grids and rails use the card placeholder for their first page; whole screens
use the content beacon. Add the placeholder rule to branding's loading
hierarchy.

#### Request status

The status model belongs to the app: `KidRequestStatus`, proposed in
[Seerr in Discover](seerr-discover.md#shared-request-status). PlinxUI supplies
only the visual: `PlinxRequestStatusBadge`, a `badgeBackground` capsule with
one glyph and a short label for each status. The statuses are "Waiting for a
grown-up", "On its way", "Ready to watch" (the only one in the accent), "Not
this time" and "Something went wrong". Hidden titles get no badge, because
they are not shown. Youtarr uses the badge first; Seerr uses it at P5.
Built: `PlinxRequestStatusBadge` draws every status in My asks, and
`KidRequestStatus.badge` maps the app's model onto it.

For Seerr discover, the card gains two optional parts: a rating chip on the
artwork, so a kid can always see the rating that let the title through, and
a status line under the artwork (Ask, Watch, Asked, On its way, Video). It
also gains a title-only artwork tile for when Seerr's image proxy is off.
All three follow the same tokens.

### Mapping: what happens to each piece

| Piece | Where | Action |
|---|---|---|
| Color, type and motion roles | `Core/Views/Theme/Colors.swift`, `Typography.swift`, `Motion.swift` | **Move** to `PlinxUI/Tokens` with Plinx values; Live TV colors move to Live TV |
| `LayoutMetrics`, `railBleed`, `railPageMargin` | `Core/Views/Theme/Metrics.swift` | **Move** the generic part; card sizes go into the card; Live TV metrics go to Live TV |
| `glassSurface`, `videoOverlayGlass`, `overlayPanelSurface`, `videoTextShadow`, `DeviceCapabilities` | `Core/Views/Theme/GlassSurface.swift` | **Replace** with `plinxGlass` roles; move `videoTextShadow` and the device check |
| `actionButtonStyle`, chips, `FilterChip`, `TileButtonStyle` | `Core/Views/Theme/ActionButtonStyle.swift`, `ChipButtonStyle.swift`, `TileButtonStyle.swift`, `Core/Views/FilterChip.swift` | **Delete**; use `PlinxButtonStyle` |
| `CardFocusStyle`, `cardLift`, `hoverLift` | `Core/Views/Theme/CardFocusStyle.swift` | **Delete**; use `plinxCardFocus` |
| `MediaCard`, `PortraitMediaCard`, `LandscapeMediaCard`, `CardProgressBar`, `WatchStatusBadge` | `Core/Views/Media/Card/`, `Core/Views/Media/WatchStatusBadge.swift` | **Delete**; use `MediaItemCard` |
| `MediaArtworkMetrics`, `mediaArtworkStyle`, `MediaArtworkPlaceholder` | `Core/Views/Media/MediaImageView.swift:3-60` | **Restyle**: radii become tokens; the artwork style and placeholder fold into the card |
| Skeleton cards, `RailsSkeleton`, `SectionSkeleton`, `CarouselSkeleton` | `Core/Views/Media/SkeletonViews.swift` | **Restyle** on top of the card placeholder; **delete** `ListRowSkeleton` |
| `MediaListRow` | `Core/Views/Media/Card/MediaListRow.swift` | **Delete** the struct; keep and restyle the metrics and highlight `PlaylistEntryRow` uses |
| `FolderCard` | `Core/Views/FolderCard.swift` | **Delete**; use the card's `.folder` shape |
| `MediaCarousel`, `PosterGrid`, `MediaHubSection` | `Core/Views/Media/` | **Keep** the layout; render `MediaItemCard`; titles use `sectionTitle` |
| `ToastHost`, `TaskPresentation`, `ProfileInitialsAvatar`, `InsetListStyle` | `Core/Views/` | **Restyle** with tokens, `plinxGlass(.panel)` and `PlinxButtonStyle` |
| `PlinxTheme` (struct and environment) | `PlinxUI/LiquidGlass/PlinxTheme.swift`, `App/PlinxApp.swift:65`, `:194` | **Retire**: tokens replace it; the glass variants become `.control` variants |
| `LiquidGlassButton`, `PlinkButtonStyle`, `liquidGlassStyle`, `liquidGlassBackground` | `PlinxUI/LiquidGlass/` | **Fold** into `PlinxButtonStyle` and `plinxGlass`; `PlinkButtonStyle` becomes the press inside the style |
| `brandPrimary`, `brandSecondary`, `appBackground` | `App/ThemeExtensions.swift:20-36` | **Move** to tokens as `selectionAccent` (the accent), `textSupporting` and `appBackground` |
| `PlinxAccentColor`, size and animation preferences | `App/ThemeExtensions.swift:42-150` | **Keep** in the app; they are settings |
| `PlinxChromeButton`, `PlinxChromeIconLabel`, `PlinxChromeActionButton` | `App/ThemeExtensions.swift:152-295` | **Keep** in the app; draw with `plinxGlass(.chrome)` and `PlinxButtonStyle` |
| `plinxTVCardFocusArtwork` | `App/ThemeExtensions.swift:297-348` | **Move** to PlinxUI as `plinxCardFocus` |
| `PlinxActionButtonStyle`, `PlinxCompactDestructiveButton` | `Views/Common/PlinxPageChrome.swift` | **Move** into `PlinxButtonStyle` |
| `PlinxOnboardingActionButton`, `plinxTVFocusButton` | `Views/Auth/PlinxOnboardingChrome.swift`, `Views/Common/PlinxTVFocusButton.swift` | **Fold** into the style's tvOS branch; keep the modifier for custom labels |
| `PlinxSettings*` styles | `Views/Settings/PlinxSettingsChrome.swift`, `PlinxSettingsControls.swift` | **Keep** (settings-owned layout); draw their fills and rings with tokens of the same value |
| `HomeMediaCardBody`, `PlinxLibrary*MediaCard`, `PlinxLibraryCardPlaceholder` | `Views/Home/PlinxHomeCards.swift`, `Views/Library/LibraryMediaCards.swift` | **Delete**; use `MediaItemCard` |
| `PlinxMediaCard` (PlinxUI) | `PlinxUI/Views/PlinxMediaCard.swift` | **Rewrite** as the shared card |
| `PlinxErrorView`, `YoutarrExploreStateView` | PlinxUI, `Views/Youtarr/` | **Delete**; use `PlinxStateView` |
| `PlinxOnboardingErrorMessage` | `Views/Auth/PlinxOnboardingChrome.swift:230-258` | **Keep** as an inline message; use tokens (`warning`, `surfaceSolid`, `control` radius) with today's values |
| `PlinxPlaceholderView`, `PlinxieLoadingView`, `BabyLockModifier` | PlinxUI | **Delete** (no app caller) |
| `Background.colorset` | `Resources/Assets.xcassets` | **Delete** after its 6 reading files move to `.appBackground` |
| Youtarr cards | `Views/Youtarr/YoutarrCards.swift` | **Restyle** onto the card (video: `.landscape`; channel: `.folder` with an avatar) |

## Build Plan

The steps run in order. Each one builds and passes the full suite before the
next starts. None may change the frozen player chrome or a settings layout.
The branch has not run a test on a simulator yet (fork plan, "What remains"),
so steps 1 to 3 need a machine with simulator runtimes.

### Step 1: Baseline the frozen surfaces (no code)

- Capture screenshots with the existing harnesses:
  - player chrome in portrait and landscape (`PlayerTimelineUITests`, and
    `LaunchSmokeUITests/test_playerFitFillSurvivesHiddenControls` for the
    header);
  - the tvOS player controls (`AppleTVInteractionUITests`);
  - the settings root and one subpage on both platforms
    (`VisualAuditUITests/test_captureSettings`);
  - Home, Library and media detail.
- Add `VisualAuditUITests/test_capturePlayerChrome` (the `playerTimeline`
  route) if the existing captures don't show the header.
- **Done when** the attachments are kept as the comparison set for steps 2
  to 8.

### Step 2: Move the tokens into PlinxUI (no visual change)

- Create `Packages/PlinxUI/Sources/PlinxUI/Tokens/`:
  - `ColorRoles.swift`, `TypeRoles.swift`, `Motion.swift`, `Metrics.swift`
    and `Radius.swift`, from `Core/Views/Theme/Colors.swift`,
    `Typography.swift`, `Motion.swift` and the generic part of `Metrics.swift`;
  - the brand colors from `App/ThemeExtensions.swift:20-36`.

  Make them `public` and drop the macOS branches. Values do not change in
  this step.
- Move the Live TV colors and metrics to
  `Core/Features/LiveTV/LiveTVStyle.swift`.
- Add `import PlinxUI` to the files that need it (about 130). Explicit
  imports are preferred over one `@_exported import`.
- Delete `Core/Views/Theme/Colors.swift`, `Typography.swift` and `Motion.swift`.
- **Tests:** both app targets build; a new PlinxUI `TokenTests` pins every
  value; the full suite passes; the screenshots match step 1.

### Step 3: Give the tokens Plinx values

- Apply the bold changes in the token tables and add `textSupporting`,
  `surfaceSolid`, `strokeAccent`, `destructive`, `warning` and the radius
  tokens.
- Replace the 9 `Color("Background")` reads (6 files) with `.appBackground` and delete
  `Background.colorset`.
- Retire `PlinxTheme`:
  - remove the environment (`App/PlinxApp.swift:65`, `:194`) and its 4 readers
    (`SignInView.swift:21`, `SetPinView.swift:8`, `ProfileSwitcherView.swift:49`,
    `ProfileSwitcherView+tvOS.swift:39`);
  - use `.accentColor` where they read `palette.accent`;
  - update the package internals (`LiquidGlassButton`, `PlinxErrorView`,
    `PlinxMediaCard`).
- **Done when** the reachable absorbed screens show Plinx text, surface and
  progress values, and the player chrome and settings screenshots are
  unchanged.
- **Tests:** update `TokenTests`; add the
  [BrandingAssetsTests token and contrast checks](#brandingassetstests);
  compare the frozen-surface screenshots.

### Step 4: Glass and focus

- Add `PlinxUI/Surfaces/PlinxGlass.swift` with the four roles and
  `DeviceCapabilities`.
- Move `plinxTVCardFocusArtwork` to `PlinxUI/Surfaces/PlinxCardFocus.swift`
  as `plinxCardFocus`, and move `PlinxFocusSurfaceStyle.tvSettings` to
  PlinxUI.
- Replace `glassSurface` (4 files), `videoOverlayGlass` (11),
  `overlayPanelSurface` (4), `liquidGlassBackground`
  (`Views/Common/PlinxQuickActionMenu.swift:90`,
  `Views/KidsMainTabPicker.swift:167`) and `PlinxChromeIconLabel`'s recipe.
- `PlayerHeaderButtonChrome` reads the `.chrome` constants only if its
  screenshot stays identical. Otherwise the file is left alone and `.chrome`
  copies its numbers.
- Delete `Core/Views/Theme/GlassSurface.swift`, `CardFocusStyle.swift` and
  `PlinxUI/LiquidGlass/LiquidGlassModifiers.swift`.
- **Tests:**
  - PlinxUI snapshots for each glass role, normal and with Reduce
    Transparency;
  - a `CardFocusTests` unit test (scale resolves to 1 under Reduce Motion;
    the ring sits outside the artwork bounds);
  - `UnitTestsTV/AppleTVBrowseFocusRoutingTests`;
  - the player screenshots are unchanged.

### Step 5: One button style

- Add `PlinxUI/Components/PlinxButtonStyle.swift` with the six roles.
- Replace these:
  - upstream `actionButtonStyle` (14 reachable files, plus Seerr and Live
    TV mechanically);
  - chips and `FilterChip` (3 reachable files, plus Seerr and Live TV);
  - `.tile` (the tabletop controls);
  - `PlinxActionButtonStyle` (5 files) and `PlinxOnboardingActionButton`;
  - `PlinxCompactDestructiveButton` and `PlinxChromeActionButton` (2 files);
  - `LiquidGlassButton` in the parental gate, which becomes `.brand` with
    the same semantics.
- iOS media detail Play becomes `.primary`, and the round actions become
  secondary icon buttons ([decision 2](#2-the-primary-button)).
- Settings styles keep their layout and draw with tokens.
- Delete `ActionButtonStyle.swift`, `ChipButtonStyle.swift`,
  `TileButtonStyle.swift`, `Core/Views/FilterChip.swift` and the button types
  in `PlinxPageChrome.swift`. Remove the `TileButtonStyle.swift` exclude from
  `PlinxApp/project.yml`.
- **Tests:**
  - PlinxUI snapshots per role in each state: resting, pressed, disabled,
    focused (tvOS) and selected (chip);
  - the parental gate test still sees `greenBrandPrimary`;
  - the [new branding UI tests](#brandinguitests) for detail Play and the
    tvOS prompt buttons.

### Step 6: Share one media card

- Rewrite `PlinxUI/Views/PlinxMediaCard.swift` as
  `PlinxUI/Components/PlinxMediaCard.swift`, together with `PlinxCardBadge`,
  `PlinxCardProgress` and the placeholder.
- Add `Views/Common/MediaItemCard.swift`. It takes over the interaction
  modifier from `PlinxHomeCards.swift:5-66` and the artwork-kind environment
  from `LibraryMediaCards.swift:5-9`.
- Replace the call sites:
  - Home (`PlinxHomeView.swift:612-636`);
  - Library (`LibraryContentViews.swift`: 5 sites;
    `LibraryTVContentViews.swift`: 6 sites);
  - the playlist grid (`PlinxPlaylistDetailView.swift:193`);
  - `MediaCarousel` (detail Extras and Related, both platforms) and
    `PosterGrid` (hub and person detail);
  - collection (`PlinxCollectionDetailView.swift:221-245`);
  - search (`PlinxSearchView.swift:334-366`, `:418-430`);
  - folder tiles.
- The downloads poster keeps its download status layout but takes the
  card's radius, badge and progress. The Youtarr cards follow.
- Delete `Views/Library/LibraryMediaCards.swift` and `HomeMediaCardBody`
  (move `decodeHomeStringArray` next to its caller). Also delete
  `Core/Views/Media/Card/MediaCard.swift`, `PortraitMediaCard.swift`,
  `LandscapeMediaCard.swift`, `Core/Views/Media/WatchStatusBadge.swift`,
  `Core/Views/FolderCard.swift`, the `MediaListRow` struct and
  `ListRowSkeleton`.
- Update the fork plan: "share one media card" is done.
- As built: search keeps its list rows (the unified search in
  [Seerr in Discover](seerr-discover.md#unified-search) turns them into card
  rows) and draws each row's thumbnail with the card and its rating with the
  card's chip. Collection pages use the library grid and show card labels.
  Upstream's card context menu (`MediaCardContextMenu`), which no Plinx
  screen ever enabled, is deleted with `MediaCard`; long press opens Plinx
  quick actions wherever a screen offers them. The downloads poster and the
  Youtarr cards were not yet on the card then; the Youtarr cards moved with
  the Seerr kid flow and the downloads poster in step 8, area 5.
- **Tests:**
  - Rewrite the PlinxUI snapshot suites (`MovieCard_`, `TVCard_`, `ClipCard_`,
    `ContinueWatching_`, `SectionRow_`) for the new API. Add
    `CardFocus_SnapshotTests` and `CardPlaceholder_SnapshotTests`. Keep
    `ContentTypeLayout_LogicTests`.
  - Add a `MediaItemCardModelTests` unit test covering the badge rules,
    progress clamping and Continue Watching.
  - Keep passing: `HomeScreenSectionUITests`, `LibraryTabUITests`,
    `QuickActionMenuTests` (a long press opens quick actions and never
    playback), `DownloadThumbnailLayoutUITests`,
    `LibraryCardLayoutPolicyTests` and `ArtworkSelectionPolicyTests`.
  - tvOS: Home, Library and detail Extras and Related show the accent ring
    (see [tests](#other-tests)).

### Step 7: State views

- Add `PlinxUI/Components/PlinxStateView.swift`.
- Replace `PlinxErrorView` (Home, Library, Collection), the kid-facing
  `ContentUnavailableView`s (Library on both platforms, Collection, Playlist,
  `HubDetailView` (since deleted), `PersonDetailView`, `PlaylistHeaderDetails`,
  `OfflineViews`, `ServerScopedView`, `LibraryBrowseFiltersView`) and
  `YoutarrExploreStateView`.
- Then the parent screens: Manage sheets, profiles, `ServerDetailView`,
  `SubtitleSearchView`, `AddToPlaylistView`, `ItemSettingsView`,
  `MetadataEditorView`.
- Wherever the boundary answers "not found", use `.unavailable`.
- Delete `PlinxErrorView.swift`, `PlinxieLoadingView`, `PlinxPlaceholderView`
  and `BabyLockModifier`.
- As built: `BabyLockModifier` stays, because the app applies it through
  `.babyLock(isEnabled:)` (`App/PlinxApp.swift`); the audit missed that
  caller. Kid screens use the default copy and never a server's error text;
  parent screens pass their own title and the service's message. Seerr and
  Live TV keep their system empty states until their own designs
  ([decision 9](#9-unreachable-seerr-and-live-tv-screens)), as do the Debug
  test harnesses and the Match sheet's success confirmation, which is not one
  of the four states. No screen offers Go to Downloads: offline, the app
  already switches to Downloads. The unused kid offline state
  (`OfflineUnavailableView` and `unavailableWhenOffline()`, which no screen
  applied) was deleted after step 8; `PlinxStateView` keeps the action for a
  screen that needs it later. The Youtarr screens keep their copy and
  identifiers through the view's title, message and identifier options, and
  their empty states lose the refresh button (retry is for errors only).
- **Tests:** PlinxUI snapshots for each kind (and no animation under Reduce
  Motion); the [state gallery UI test](#brandinguitests).

### Step 8: Restyle the absorbed screens, by area

Steps 2 to 7 do most of the work. This step removes the remaining literals
and system styles, one area per change:

1. **iOS media detail** (16 files): the hero, facts, playback card, seasons,
   cast and file information.
2. **Apple TV detail sections**: `CastSection`'s `CastCard` and the section
   titles.
3. **Hub, person and iOS playlist**: `PlaylistEntryRow` and
   `PlaylistHeaderDetails`.
4. **Player overlays and panels** (26 files, not the chrome): `PlayerPromptCard`
   on tvOS moves off the system bordered styles; the info panel, queue,
   chapters, media info, feedback, badges, subtitle appearance, the tvOS
   settings menus and the zoom bar.
5. **Everything else reachable**: downloads and offline (3), the tvOS library
   filters, toasts, `TaskPresentation`, Manage sheets, and the profile and
   settings subpages (tokens and components only; no layout change).
6. **Seerr**: nothing beyond the token and button changes above, until P5.
   **Live TV**: nothing ([decision 9](#9-unreachable-seerr-and-live-tv-screens)).

- **Tests:** the area's UI tests and screenshots, plus the frozen-surface
  comparison in every change.

**Area 3 landed (2026-11-25):** the iOS playlist entry row and header take
the shared list-row metrics (`MediaListRowMetrics`: the compact thumbnail
radius, the card's hairline, badge and line spacing) and show the content
beacon while entries load. Hub and person pages share `PosterGridMetrics`
instead of their own spacing and padding, and show Plinx loading beacons. The
Apple TV playlist and collection pages share one context row
(`PlinxTVPageContextRow`) whose Back button is `PlinxButtonStyle(.secondary)`
and whose title is `tileTitle`; the playlist's Play and Shuffle moved from a
hand-drawn focus button to `PlinxButtonStyle(.primary)` and `.secondary`.
Left as they are: spacing and padding that are layout, not a token; the
list-row highlight's own focus treatment, which no Apple TV screen shows (the
Apple TV playlist is a card grid). The Apple TV changes are compile-checked
only. `DesignAreaCaptureUITests` captures the hub and person pages on iPhone;
no screen of the sample library links to a playlist, so the playlist page has
no capture.

**Area 4 landed (2026-11-25):** the player overlays and panels draw only with
PlinxUI ([branding](branding.md#player-overlays-and-panels)). PlinxUI gained
`PlinxVideoScrim` (the controls, info-panel and pause-screen gradients, with
their old values), `plinxRowSurface` and `PlinxFocusSurfaceStyle.tvButton`
(the focus `PlinxButtonStyle` already drew on Apple TV) and the
`tileGlyph`, `tileGlyphProminent` and `tileGlyphLabeled` type roles of the
touch remote (the last keeps the Unlock tile's lock at its 34 semibold).
`PlayerPromptCard` was already on `PlinxButtonStyle` (step 5); the sync and
zoom bars' Done and reset, which still showed the native Apple TV plate, now
are too, and their repeat buttons and the Apple TV Settings and subtitle
appearance rows lost their white focus plate for one Plinx row and focus
surface (`plinxRowSurface` with the `.tvSettings` focus). The audio and
subtitle panel, which already had a Plinx row, moved to it as well and
changed with it: 18-point corners (was 20), an opaque plate (was 92%), an 18%
hairline (was 10%), and a selection ring of 0.72, glow of 10 and focus fill
of 0.14 (was 0.62, 16 and 0.10). The info panel's close and restart are chips, the
queue's Now Playing and the current chapter's mark use the badge tokens (Now
Playing's label is `textPrimary` after an accent dot, so it reads on bright
artwork with any accent), the iPhone and iPad step buttons take the accent
tint and outline while held (their only press cue), and
chapter thumbnails show the card placeholder rather than a spinner. Deleted
with no caller: the queue's drawer layout (with `PlayerQueueView`'s bordered
button), upstream's round `PlayerControlButtonStyle` (iOS had no caller and
Apple TV excluded it for a same-named replacement) and the upstream
buffering spinner, which Plinx always turned off. The new Debug
`playerOverlays` route and `PlayerOverlayCaptureUITests` capture each overlay,
and `BrandingAssetsTests.test_playerOverlaysDrawWithPlinxUI` keeps the area
free of the literals it removed. Left on purpose: the frozen chrome and the
indicator dot it draws on Tracks; subtitle text, its caption box and the
appearance preview's stand-in video, which follow the parent's subtitle
settings; system text styles where no role has the same size on Apple TV;
the black behind video and the tabletop halves; the iOS reset glyph, which
also sits in the Settings audio offset row; and the player Settings sheet's
system list. The Apple TV changes are compiled, not run (no tvOS runtime);
they are in the owner's Apple TV Remote pass in the fork plan.

**Area 5, downloads and offline, landed (2026-11-25):** the Downloads poster
is the shared card's artwork (radius, hairline, the downloaded badge and the
card's progress capsule for a running transfer, through
`DownloadPosterCardModel`), as step 6 planned, inside the Downloads layout.
Its empty state is `PlinxStateView`, its header uses `sectionTitle` and
`PlinxPageHeaderMetrics`, and its layout and Edit buttons gained spoken
labels. The connection recovery card and banner draw on `plinxGlass(.panel)` and their
Try Again is `PlinxButtonStyle(.primary)` (it was the system bordered style on
iPhone and iPad and a hand-drawn focus button on Apple TV). Status colors use
the new `success` token and `warning` and `destructive`; the new
`strokeHairline` token names the card hairline. Left as they are: Downloads'
layout metrics, glyph sizes, and the system `ProgressView`s, which the app's
root `PlinxProgressViewStyle` already draws as the Plinx beacon.

A review then corrected the area. The poster draws the transfer's capsule
itself, measured as a download (`PlinxCardProgress.Measure.downloading`), so
VoiceOver says "Downloading" rather than the card's "Watched so far", and a
transfer with no fraction yet shows an empty track, as its bar did before.
`PlinkButtonStyle`, the press of every card and of Downloads' cells and rows,
now drops its squeeze under Reduce Motion. A Go to Downloads action this area
added for the kid offline state was deleted, together with that state
(`OfflineUnavailableView`, `unavailableWhenOffline()`), because no screen ever
drew it: offline with downloads, the shell already shows the offline
Downloads root. The recovery card's title and message keep their system text
styles (headline and subheadline), since `rowTitle` and `facts` are smaller on
Apple TV.

**Area 5, the rest, landed (2026-11-25):** toasts, Apple TV task modals,
the Apple TV library filters, the Manage sheets, the profile switcher and
profile pages, onboarding and sign-in, and the settings subpages draw with
tokens and components; settings layout did not change. Set PIN's system
bordered button became `PlinxButtonStyle(.primary)`, so no source uses
`.borderedProminent` and `BrandingAssetsTests` now fails on it. The profile
picker's hand-drawn lime Retry became the onboarding error message with a
secondary Retry; its badges, PIN field and copy use tokens. Onboarding
headlines moved to `PlinxBrandLayoutMetrics`, and the Apple TV provider and
Jellyfin headlines use `heroTitle` (the same 56 bold). The Apple TV profile
switcher and settings chrome took only tokens of the same value (radii,
`surfaceSolid`, `destructive`, the button label fonts), apart from the
settings row fill (7% to `surfaceSubtle`'s 8%) and the off toggle glyph (58%
to `textTertiary`'s 55%). Settings also changed value in three more places,
which [settings structure](settings-structure.md#implementation-order) records
as accepted: the Manage title header poster's radius (8 to `Radius.badge`'s
6), Set PIN's primary button height, and the Audio offset stepper it shares
with the player's sync bar. Set PIN's step title and error, the connection
recovery card and server choice's No servers heading keep their system text
styles, which no type role matches on Apple TV
(`BrandingAssetsTests.test_settingsAndOnboardingKeepTheirAppleTVTextSizes`).
Task-modal reading cards on Apple TV now focus with
`.tvSettings` instead of a white outline. Left as they are, with the reason:
text in system List and Form rows keeps `.secondary` and `.tertiary`, which
follow a focused Apple TV row; row buttons inside lists keep `.plain` or
`.borderless` (no Plinx role fits an inline row control); glyph sizes and
spacing that are layout; shadows, which have no token; the Apple TV sign-in
portal and the Apple TV profile switcher's hand-drawn focus treatments, which
cannot be checked without an Apple TV runtime; Match and subtitle search's
`.tint(.secondary)` search buttons. All Apple TV changes are compile-checked
only.

**Icon sizes landed (2026-11-25):** a lone glyph's point size is now an
`IconSize` token in `PlinxUI/Tokens`, with every value unchanged:
`PlinxStateView`'s glyph (`state`), Search's prompts (`prompt`), the blocked
title page (`notice`), the Downloads list row's play glyph (`rowAction`), the
library tile placeholder and File Information's empty glyph (`placeholder`),
the folder tile (`tile`), the Apple TV title page's Back
(`control`), and the touch lock's and the Apple TV profile's badges
(`badge`); the Apple TV hero's rating source used `fact` until its ratings
moved to `MediaRatingsLine`, which removed the token. `TokenTests` pins the
values, and
`BrandingAssetsTests` fails a screen under `Views/` that sizes a lone glyph
with a literal. Left with literals, with the reason: the frozen player chrome
and the player panels (area 4), and sign-in and onboarding
(`Views/Auth/SignInView.swift`, `Core/Features/Auth`) and the parental gate's
keypad, which are a grown-up's. The media card's artwork placeholder glyph is
sized from the card, not a literal. The blocked
title page still draws its own state instead of `PlinxStateView`, so it keeps
its own layout and orange glyph.

**Step 8 complete (2026-11-25):** after the player lane was merged, a sweep
of the whole app for what this step removes (system bordered buttons, point
sizes, white opacities, literal corner radii and system materials) converted
what was left in kid screens:

- Dead code went: the unused `MediaDetailTrackEllipsisMenu` (with its
  `.bordered` style and string), the Apple TV branch of `OtherEditionsButton`
  (only the iPhone and iPad hero shows it), the unused `MediaTypeBadge` and
  its strings. No `.buttonStyle(.bordered)` remains outside Live TV.
- The Apple TV title page and library pages lost their own hand-drawn pill
  button (`TvPillButtonStyle`): Back and Read more are
  `PlinxButtonStyle(.secondary)`, the library filters are `.chip`, and the
  season pills use `plinxChip`, so each focuses with the shared Plinx focus
  surface. Their focus bindings and move commands did not change. The Type
  and Sort toggles are never a selected chip (a selected chip's checkmark is a
  choice in effect); an open panel turns their chevron up. The chips are about
  50 points tall where the pills were 58.
- Text on the Apple TV title page, the Apple TV hero, the library tiles, the
  quick-action menu, the tab picker and the header rows takes the text
  tokens; the title page's badges take `surfaceRaised` and `strokeSubtle`,
  its progress ring `progressTrack`, and its errors `destructive` and
  `warning`. Home and library section titles use `sectionTitle`, the Apple TV
  hero's fallback title `heroTitle`, and its ratings are now the title page's
  `MediaRatingsLine` (they were compact glass badges). The
  quick-action backdrop is `overlayScrim`, the Apple TV backdrop's dim
  `heroShade`, the tvOS text entry the `.tvSettings` focus it already
  copied, and the library tab picker's unselected tabs the chrome glass of
  the Back button beside them. The library tile placeholder is the card's
  `PlinxCardArtworkPlaceholder`.
- The iPhone and iPad Play button's resume ring was black, left over from
  the white Play button; it now follows the label (`textPrimary` on
  `progressTrack`), so it reads on the accent glass.
- Radii of the same value became tokens (`Radius.control`, `.row`,
  `.controlLarge`, `.glass`, `.overlay`, `.hero`, `.card`), including the
  focus styles of the Apple TV onboarding screens.

`BrandingAssetsTests.test_screensKeepNoStep8Literals` scans every app source
and fails on these patterns outside an allowlist that names each file, the
kinds it may keep and why:

- the frozen player chrome (eight files) and Live TV
  ([decision 9](#9-unreachable-seerr-and-live-tv-screens)): everything;
- subtitles (`SubtitleOverlayView`): the parent's subtitle appearance
  settings choose their colors and box;
- the Apple TV profile name field: it matches the system form rows above it;
- a grown-up's screens: sign-in, the onboarding provider, server and
  Jellyfin screens and the parental gate keypad keep their brand layout and
  glyphs;
- the Apple TV profile switcher: its hand-drawn focus treatment waits for an
  Apple TV run, so it took only same-value swaps;
- the Debug UI-test routes in `PlinxContentView` and the `*UITestHarness`
  files.

Also left on purpose, because no pattern bans them and each is layout or a
system control: computed per-platform metrics (button heights, paddings and
the tab picker's per-size radii), shadows and the gradients and blurs over
artwork, which have no token; `Color.black` behind video; hierarchical
`.secondary` in system `List` and `Form` rows, which follows a focused Apple
TV row; the Apple TV episode cards' own focus lift, whose caption offset
depends on it; and the Apple TV title page's action buttons, which keep the
shared `plinxTVFocusButton` for their custom labels. The Apple TV changes are
compiled, not run, and are in the owner's Apple TV Remote pass.

### Step 9: Delete leftovers and update the docs

- Delete what remains of `Core/Views/Theme`. `ThemeExtensions.swift` shrinks
  to the accent palette, the preferences and the chrome button.
- After a build confirms them, delete the unused upstream types listed under
  [defects](#7-defects-found-along-the-way).
- Make the branding hooks Debug-only (a `plinxDesignSemantic(_:)` helper that
  sets the accessibility value only in Debug builds). UI tests run in Debug
  and keep passing.
- Update the docs:
  - `docs/product/branding.md`: canonical sources, token tables, button,
    card, glass, type, state and loading rules, and the test list;
  - `docs/architecture/overview.md`: the PlinxUI description;
  - `docs/development/testing.md`: snapshot coverage;
  - the fork plan's Status;
  - `AGENTS.md` change routing: "visual tokens and shared components live in
    PlinxUI; screens don't declare their own".
- Add this page to `website/sidebars.ts`.
- **Tests:** the full app and package suites; the website documentation tests,
  type-check and production build.

**Landed (2026-11-25):** `Core/Views/Theme` is gone (the
rail metrics that need `MediaCarousel.Layout` moved next to the rail, and
screens read `Radius.card`; the `LayoutMetrics.cardCornerRadius` alias went
when the upstream Seerr screens were deleted). A build confirmed and removed
the unused profile-entrance views, `DownloadRow`, `DownloadsOfflineBanner` and
`LibraryViewModel.manageActions(for:)`; `MediaListRow`, `ListRowSkeleton`,
`PlinxPlaceholderView` and `PlinxieLoadingView` were already gone. Two items
in the defect list were wrong and stay: `PINEntryPad` draws `PINPrompt`, and
`BabyLockModifier` is the touch lock the app root applies through
`.babyLock(isEnabled:)`. Every branding hook goes through the Debug-only
`plinxDesignSemantic(_:)`, the `designGallery` route and its two UI tests
exist, and the player settings test drives the real Tracks menu (defect 7).
The lock and loading-indicator snapshot references were re-recorded; see
`docs/development/ui-testing.md` ("Re-Recording Snapshots"). The
documentation site lists this page under Product & Safety, next to
[Settings structure](settings-structure.md) and
[Seerr in Discover](seerr-discover.md).

**Merged with the Seerr kid flow (2026-11-25):** after the design branch was
merged into the hard fork, the Seerr, Discover, Search, My asks and Youtarr
screens were checked for local literals. The new Seerr screens already drew
with the tokens, `PlinxMediaCard`, `PlinxButtonStyle` and `PlinxStateView`.
The rest now does too: the Search field and prompts follow the root accent
(no fixed green), its no-results and error states are `PlinxStateView`, Video
Details draws its request with `PlinxButtonStyle` and its facts with the
tokens, its header artwork is the shared card artwork, and the Youtarr
settings footers are plain. `BrandingAssetsTests` no longer exempts Seerr from
the `PlinxStateView` rule and fails on `cardCornerRadius`.

## Branding Tests

### BrandingAssetsTests

`PlinxApp/UnitTests/BrandingAssetsTests.swift` keeps all its current tests.

Add these:

- `test_everyBrandAsset_resolvesInTheAppBundle`: every
  `PlinxBrandAsset.allCases` resolves `UIImage(named: asset.sourceAssetName)`.
  Today only the raw names are checked, so a missing image or a broken
  `stackedOnLight` mapping goes unnoticed.
- `test_assetCatalog_shipsOnlyPlinxAndRatingAssets`: read
  `Resources/Assets.xcassets` from the source tree, as the storyboard test
  does, and allow only `AppIcon`, `AppIconTV`, `Brand*`, `Launch*` and
  `rating.*`. It fails on `Background.colorset` after step 3, or on any
  returning upstream art.
- `test_colorTokens_matchBrandValues`: resolve the tokens with
  `Color.resolve(in:)` and check that `appBackground` is `PlinxBrand.shell`,
  `textSupporting` is 0.82 white, `progressFill` and `selectionAccent` follow
  the environment accent, and `surfaceSolid` is `PlinxBrand.surface`.
- `test_textTokens_meetContrastOnShell`: the WCAG contrast of `textPrimary`,
  `textSupporting` and `textSecondary` over the shell is at least 7:1, and
  `textTertiary` is at least 4.5:1.
- `test_radiusTokens_matchBranding`: `card` is 14 (18 on tvOS), `control` 16,
  `row` 18, `controlLarge` 20, `glass` 22, `overlay` 24 (28 on tvOS) and `hero`
  28.
- `test_sourcesUseOneDesignSystem`: scan `PlinxApp/**/*.swift`, as the string
  catalog test scans its file, and fail on `actionButtonStyle(`,
  `glassSurface(`, `cardFocusStyle(`, `Color("Background")`, `LiquidGlassButton(`
  outside PlinxUI, and `ContentUnavailableView` in kid-facing folders. Turn on
  each pattern in the step that removes it.

Added after step 8's review:

- `test_settingsAndOnboardingKeepTheirAppleTVTextSizes`: Set PIN, the
  connection recovery card and server choice don't use a type role that is
  smaller than their system text style on Apple TV.
- `test_queueNowPlayingBadgeReadsOverBrightArtwork`: the queue's Now Playing
  label reads at 4.5:1 or better on its pill over white artwork.
- `test_heldOffsetStepButtonStandsOutWithEveryAccent`: a held step button of
  the sync bar and Settings > Audio offset changes clearly from rest, with an
  outline, for every accent a parent can pick.
- `test_fixedGlyphsKeepTheirSizes`: the tabletop Unlock glyph keeps 34
  semibold, and a profile card's badge glyphs are fixed `IconSize.badge`
  glyphs, not Dynamic Type.

### BrandingUITests

`PlinxApp/UITests/BrandingUITests.swift` keeps the parental PIN, parental
gate, home and app-transition loading, content loading, home header, sign-in,
loading gallery, player buffering and player loading tests. The player
loading test's 63-point Back button check is part of the frozen chrome.

Change one:

- `test_playerSettings_usesBrandedSelectionRows_withoutPlaybackSpeed`: point
  it at the real tracks menu. Add an iOS `playerTracks` route next to the tvOS
  one, or open Tracks in the `playerTimeline` harness. Keep the assertions:
  the selected and unselected values, and no Speed.

Add these:

- `test_designGallery_buttonsExposePlinxRoles`: a new Debug `designGallery`
  route renders each `PlinxButtonStyle` role. Each is hittable, primary is at
  least 64 points tall and secondary at least 52, and each exposes its role
  through the Debug semantic.
- `test_designGallery_mediaCardShowsBadgeProgressAndLabels`: the gallery card
  exposes `card.badge.watched`, a `card.progress` element with a percentage
  value, and its title. The Continue Watching variant has no watched badge.
- `test_stateGallery_showsOneCompositionPerKind`: a `stateGallery` route.
  Each kind shows one glyph, a title and a message, with no activity
  indicator. Only `.error` has Try again. `.unavailable` shows no item title.
- `test_mediaDetailPlay_isPlinxPrimary`: on the App Store media detail route
  (`AppStoreScreenshotBootstrap.mediaDetailScreen`), Play exposes
  `plinxPrimary`.
- `test_playerChrome_headerOrderAndSizeUnchanged`: in landscape. Back,
  Tracks, Fit/Fill, More Actions and Settings appear in that order, More
  Actions sits directly before Settings, each is at least 63 points, and the
  lock sits above the timeline. This guards the frozen chrome for every step.
  Landed on the `demoPlayer` route (the production player), because the
  `playerTimeline` harness shows no Fit/Fill or More Actions.

### Other tests

- **PlinxUI** (`Packages/PlinxUI/Tests`): `TokenTests`, the glass, button,
  card and state snapshot suites above, and `CardFocusTests`.
- **Apple TV** (`PlinxApp/UITestsTV/AppleTVInteractionUITests.swift`): the
  focused card on Home, Library and the detail Extras row exposes the
  `plinxCardFocus` semantic; the Up Next prompt's focused button exposes the
  Plinx focus semantic, not a system one.
- **Must keep passing:** `PlinxPlayerControlLayoutTests`, `PlayerTimelineTests`,
  `PlayerTimelineUITests`, `KidsMainTabPickerTests`,
  `AppleTVBrowseFocusRoutingTests`, `LaunchSmokeUITests` (including
  `test_kidModeOffersNoManageMenu`) and `VisualAuditUITests`.

## Owner Decisions

### 1. Where the tokens live and what they are called

- **A. Move upstream's role names into PlinxUI with Plinx values.** Delete
  `Core/Views/Theme` and `PlinxTheme`. Call sites keep their names and gain an
  import.
- **B. Rename everything to Plinx-prefixed names** (`PlinxColor.textPrimary`,
  `PlinxFont.cardTitle`) across about 130 files and 1,053 lines.
- **C. Keep two layers**, with upstream's re-pointed to Plinx values.

Recommendation: **A**. It gives one system with the least churn and keeps
hand-ports from upstream cheap. B adds a large rename that collides with the
settings and Manage work. C leaves two systems.

### 2. The primary button

- **A. Accent glass** (today's `PlinxActionButtonStyle`) for every primary,
  including media detail Play. The brand gradient stays on the parental gate
  only.
- **B. The brand gradient for every primary.**
- **C. Keep upstream's white capsule** for media Play only.

Recommendation: **A**. It follows the parent's accent (`branding.md:401-407`),
matches onboarding, and keeps the gradient as the gate's distinct signal. B
floods content screens with the gradient. C keeps a Strimr look on the most
used kid action.

### 3. Type scale

- **A. Role-based type:** upstream's roles with Dynamic Type on iPhone and
  iPad and fixed sizes on Apple TV. Retire `PlinxTheme.Typography`, which no
  app view uses.
- **B. Keep the fixed Plinx scale** (display 36, title 24 and so on) and map
  the roles onto it.

Recommendation: **A**. It is already what the absorbed screens use, it
supports Dynamic Type, and the fixed scale exists only in the package.
Branding's typography table changes to the role table.

### 4. Chrome glass

- **A. One recipe, the player header's:** thin material, 42% accent stroke,
  accent shadow. `PlinxChromeButton` moves from ultra-thin and 35% to this.
- **B. Two recipes:** shell chrome (ultra-thin, 35%) and player chrome.

Recommendation: **A**. The player recipe is the most recently tuned and is
frozen, so everything else matches it. The shell buttons get slightly more
opaque.

### 5. Native Liquid Glass on iOS and tvOS 26

- **A. Plinx material glass on every OS version**, keeping upstream's Reduce
  Transparency and old-Apple-TV fallbacks.
- **B. Native `glassEffect` on 26 and later** for panels and chips (as
  upstream does today), material below 26.

Recommendation: **A** while the minimum is 18. One look on every supported
device; revisit when the minimum reaches 26.

### 6. Card geometry and focus

- **A. Radius 14 on iPhone and iPad and 18 on Apple TV,** with the accent-ring
  focus on every card and titles never dimmed.
- **B. Radius 14 everywhere,** with the accent ring.
- **C. Keep upstream's lift on detail rows.**

Recommendation: **A**. It matches today's Apple TV Home (18) and Library
(14) and gives Apple TV's larger cards a softer corner. Home on iPhone moves
from 11 to 14. C keeps the inconsistency in defect 4.

### 7. Where the shared card lives

- **A. A presentation card in PlinxUI** (artwork passed in) plus an app
  adapter, `MediaItemCard`.
- **B. An app-only card**, deleting the PlinxUI card and its snapshot tests.
- **C. Restyle upstream's `MediaCard`** and use it on Home and Library.

Recommendation: **A**. The existing snapshot harness then tests the card the
app actually shows (fixing defect 8), and the package stays free of app types.
C ties Home's touch contract to upstream's context-menu card.

### 8. Text levels

- **A. Four levels:** primary 100%, supporting 82%, secondary 65%, tertiary
  55%.
- **B. Three levels,** folding supporting and secondary into one 72%.

Recommendation: **A**. No visible regression on onboarding (82% today) or
metadata (65%), and the floor rises from 45% to 55% for kid legibility.

### 9. Unreachable Seerr and Live TV screens

- **A. Mechanical changes only.** Seerr takes the token and button changes
  that come with steps 2 to 5, and its real restyle happens in P5 with these
  components. Live TV gets no restyle, and its tokens move next to it.
- **B. Restyle both now.**

Recommendation: **A**. Nobody can open either screen today, and both need
their own design (the Seerr kid model; the P8 privacy and safety review).
Whether to delete the Live TV views is a P7 or P8 call, not this design's.

## Cross-Cutting With The Settings And Seerr Designs

**Settings** ([settings structure](settings-structure.md)):

- The settings design restores upstream's tvOS split layout (`SettingsView`,
  `SettingsNavigation`, `SettingsList`, `SettingsPicker`, `settingsFocus`)
  from `32d0881` and gives it the Plinx focus surface (settings structure,
  "Apple TV: upstream's split layout"). Those files come back written
  against upstream's tokens. They should land after step 2, or be rebased
  onto the PlinxUI tokens, and draw rows with `PlinxFocusSurfaceStyle.tvSettings`
  and `surfaceSubtle`, not upstream's white focus fill.
- The settings design deletes `PlinxSettingsNavigationCoordinator`,
  `PlinxAccountsSettingsView`, `TvRatingChooser` and the private tvOS row
  types. This page restyles none of them; steps 4 and 5 only change shared
  pieces they use.
- The new Manage area (`ParentManageView` and its pages, P6) uses
  `PlinxButtonStyle` (`.destructive` for delete, unmatch and empty trash),
  `PlinxStateView` (no manageable server; unreachable server), toasts on
  `plinxGlass(.panel)`, and `MediaItemCard` for the "find a title" results.
- The settings design hides upstream's interface settings (poster size, watch
  badges, card labels, spoiler protection). `MediaItemCard` ignores them, so
  the card does not change with a setting nobody can see.
- Settings rows keep their geometry. If the settings design wants a
  different row radius or fill, it changes the `row` and `surfaceSubtle`
  tokens or adds a row variant here, never local literals.

**Seerr** (P5 kid flow):

- [Seerr in Discover](seerr-discover.md) draws Discover cards with a rating
  chip and one state line (Ask, Watch, Asked, On its way, Video). Build them
  as a Seerr adapter over `PlinxMediaCard`, using the optional rating chip,
  status line and title-only tile above, not a separate Seerr card. Until a
  title's certification is known and allowed, show the card placeholder,
  never the artwork (fork plan: "never show a title until its certification
  is known").
- "Ask" uses `PlinxButtonStyle(.primary)` on the title page and the chip
  style in rows. `KidRequestStatus` (Seerr design, `PlinxApp/Views/Requests/`)
  is drawn with `PlinxRequestStatusBadge`, so Youtarr and Seerr share one
  visual as well as one model.
- Seerr's empty, offline and "not available" cases use `PlinxStateView`; a
  title that becomes blocked is simply removed, never shown as blocked.
- Trailers and external links stay out of kid UI. No component offers a link
  role.
- The 26 Seerr files get only mechanical token changes before P5; the Seerr
  design owns their layout.

## Risks

- **No simulator runs yet.** The branch has only been compiled (fork plan,
  "What remains"). The screenshot baselines in step 1 need a machine with
  simulator runtimes, and every later step depends on them.
- **Step 3 changes 83 screens at once.** Keep steps 2 and 3 separate so the
  value change is reviewable on its own. The tvOS `sectionTitle` (36 to 30)
  and `cardTitle` changes are the most visible.
- **Frozen chrome.** The `.chrome` glass role must reproduce
  `PlayerHeaderButtonChrome` exactly. If any doubt remains, leave the player
  file untouched.
- **Apple TV layout.** The radius, the halo reserve (`branding.md:942`) and the
  card title size interact with grid fit and focus clearance. Run
  `LibraryCardLayoutPolicyTests` and the remote-walk UI tests after step 6.
- **Dynamic Type.** Role fonts grow with the user's text size. Card labels
  stay on one line, and the onboarding caps (`.dynamicTypeSize(...accessibility1)`)
  stay.
- **Upstream ports cost more for cards.** Deleting `MediaCard` means upstream
  card fixes must be redone in `MediaItemCard`. Keeping the token names
  (decision 1A) keeps everything else cheap.
- **Parallel work.** The settings redesign and Manage (P6) edit
  `PlinxSettingsChrome.swift`, `PlinxSettingsView.swift` and the profile
  screens. Adding `import PlinxUI` to about 130 files touches many files at
  once. Land step 2 early and on its own.
- **Accessibility hooks.** Moving the branding hooks to Debug-only changes no
  test outcome, but any release-build tooling that reads them must change
  too. None is known.
