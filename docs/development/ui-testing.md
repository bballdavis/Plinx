# UI Testing Strategy

## Approach

Plinx uses layered UI verification:

| Layer | Tool | Scope |
|---|---|---|
| Logic | Swift Testing | Pure layout rules and content-type decisions |
| Component rendering | SnapshotTesting | Pixel-diff rendering for reusable UI across devices |
| Critical user paths | XCUITest | Navigation, launch, branding, and flow verification |
| Live smoke | XCUITest with live Plex data | Real-data rendering checks |

## Package Test Structure

```text
Packages/
  PlinxCore/Tests/PlinxCoreTests/
  PlinxUI/Tests/PlinxUITests/
```

`PlinxUI` tests are organized into:

```text
Tests/PlinxUITests/
├── Fixtures/
├── Logic/
├── Snapshots/
├── Surfaces/
├── Tokens/
├── PlinxUITests.swift
└── SnapshotHarnessTests.swift
```

## What We Verify

### Logic tests

- aspect ratios for poster vs landscape content
- card width/layout rules, and the Apple TV label gap that keeps a focused
  card clear of its labels (`PlinxMediaCardTests`)
- progress clamping: none at zero, a full bar above one
- the request status badge draws in the accent only for Ready to watch
  (`PlinxRequestStatusBadge`)
- fixture integrity before snapshot runs
- design token values (`Tokens/TokenTests`)
- the page header's insets, spacing and a row as tall as a chrome button
  (`Logic/PageHeader_LogicTests`)
- glass role fallbacks and the Apple TV card focus geometry (`Surfaces/SurfaceTests`)

### Snapshot tests

- the shared `PlinxMediaCard`, as the app draws it through `MediaItemCard`:
  movie, TV, clip and Continue Watching cards with their badges, progress,
  rating chip and labels (`MovieCard_`, `TVCard_`, `ClipCard_`,
  `ContinueWatching_`), Home's section rows (`SectionRow_`), the Apple TV card
  focus (`CardFocus_`), and the loading placeholder, artwork stand-ins and
  Discover status lines (`CardPlaceholder_`)
- `PlinxStateView` in each kind, with actions only where the kind allows them
  (`StateView_SnapshotTests`); its action and copy rules are logic tests in
  `PlinxStateViewTests`
- each `plinxGlass` role, normal and with Reduce Transparency
  (`GlassRole_SnapshotTests`; layer snapshots do not render system materials,
  so they pin the strokes, shadows, panel base and opaque fallbacks)
- each `PlinxButtonStyle` role resting, pressed and disabled, and chips
  selected and not (`ButtonRole_SnapshotTests`)
- truncation behavior
- the loading indicator on compact and regular widths

### App UI tests

- launch
- branding surfaces
- tab/navigation behavior
- library browsing
- quick actions
- targeted smoke behavior
- deterministic visual-audit surfaces through `PLINX_UI_TEST_SCREEN`

Before a test checks or presses an element, bring it on screen and uncovered
on every device the suite runs on, from iPhone SE to iPad:

- A Settings page is a list, which makes a row only once it scrolls in. On a
  short iPhone the last rows of a page, such as Delete on a title's Manage
  page, do not exist until the page scrolls, so `ManageUITests` scrolls each
  of a title's actions into view before checking or tapping it.
- Home scrolls under the floating tab bar (`main.navigation.surface`). A card
  can be inside the window yet under the bar, where a press reaches the bar
  instead, so `MediaDetailActionRowUITests` scrolls a card's row clear of the
  bar before long-pressing the card.

### Debug builds only

Every UI-test and screenshot launch hook works only in a Debug build. Run UI
tests and screenshot capture against Debug, which the schemes' test action and
the capture scripts already use. In a Release build these hooks do nothing:

- `--ui-testing` with `PLINX_UI_TEST_SCREEN` (the visual-audit routes below and
  their harness screens);
- `PLINX_UI_TEST_MODE=demo`, which enters the sample library at launch,
  behind the launch loading screen like a family's saved sign-in;
- `PLINX_UI_TEST_DEMO_SERVER_DELAY=<seconds>` (Debug, with the sample
  library), which makes the sample server answer nothing until that many
  seconds after it started, at most 14, like a family server slow to answer
  at launch. `LaunchSmokeUITests/test_launch_serverAnsweringLate_showsLoadingThenHome`
  (2 seconds) checks that launch shows Plinx loading (`launch.loading`) and
  then Home with no sign-in, offline or connection screen in between;
  `test_launch_serverNotAnswering_leavesLoadingAfterTheGracePeriod`
  (14 seconds) checks that the loading screen ends at the five-second grace
  period;
- `PLINX_UI_TEST_DEMO_LIBRARIES=family` (Debug, with the sample library),
  which leaves the two rating-test libraries out of the library list.
  `AppStoreCaptureUITests` sets it so a store screenshot shows a family's
  three libraries; reviewers and every other test see all five;
- `PLINX_UI_TEST_MANAGE=admin`, the Manage fixture: with `--ui-testing` and
  the sample library, the sample account owns its server, so Settings >
  Manage lists it with administrator rights (media deletion allowed), and the
  sample server answers the management calls (scan, refresh, analyze, empty
  trash, unmatch, delete) with success without changing its catalog. Without
  it, as in the App Review demo, the sample server is not owned and Manage
  only explains itself;
- `PLINX_UI_TEST_SEERR=fixture`, the Seerr fixture (`SeerrUITestFixture`):
  with `--ui-testing` and the sample library, the sample server also answers
  Seerr 3.5.2's API and image proxy, and the demo profile gets the fixture's
  Seerr local user, so Discover runs the real Seerr sign-in and
  `SafeSeerrCatalogService`. Its catalog has allowed titles next to an R
  movie, an NR-only movie, an adult-flagged G movie and a TV-MA show, and one
  pending request of another family member. For unified search, "garden"
  also finds an R movie and Hidden Gardens, which the sample library item
  `hidden-gardens` matches by TMDB ID while the fixture runs (it gains a
  `tmdb://` Guid). `PlinxFeatureFlags.seerrKidRequests` is on in every build
  now, so a kid sees Seerr wherever the fixture gives them a working link;
  `PLINX_SEERR_KID_REQUESTS=1` and the
  `-plinx.debug.seerrKidRequestsPreview NO` argument
  `SeerrDiscoverUITests` and `UnifiedSearchUITests` pass only matter if
  `seerrKidRequestsInRelease` is set back to `false`. Their kid-flow-off
  tests skip until then: the UI-test target compiles `PlinxFeatureFlags` to
  read the constant;
- `PLINX_UI_TEST_SEERR=fixture-admin`, the same fixture, except that the
  Seerr user it links to the demo profile is an administrator. The sign-in
  succeeds and the fixture would answer that user's searches and lists, so
  only the permission review keeps Seerr away from the child: Discover and
  Search must show nothing from Seerr;
- the live Plex sign-in used by live smoke tests;
- screenshot capture mode, its network mutation blocker, and the screenshot
  orientation override;
- the design semantics UI tests read as accessibility values, such as
  `plinxPrimary` on a primary button or a logo's asset name. Views set them with
  `plinxDesignSemantic(_:)`, so VoiceOver never reads them in a shipped app.

The `downloadsGrid` route seeds download fixtures, which replaces the real
downloads folder. Seeding needs both a Debug build and `--ui-testing`; setting
`PLINX_UI_TEST_SCREEN=downloadsGrid` alone does nothing. A Release build never
seeds fixtures. The `offlineDownloads` route seeds the same fixtures and draws
the grid as the offline Downloads root (connection banner, no Back button) for
`OfflineDownloadsRootUITests`. `PLINX_UI_TEST_DOWNLOADS=empty`, with the same
Debug build and `--ui-testing`, instead removes every download at launch, its
record in the offline store as well as its files, before the app lists them.
`MediaDetailActionRowUITests` sets it, so its sample title is not downloaded
yet when the test downloads it, even after an earlier run on the same
simulator.

### Visual-audit fixtures

`VisualAuditUITests` captures real Plinx views without changing normal app
startup. The following `PLINX_UI_TEST_SCREEN` values are available only when
the app also receives `--ui-testing`:

- `signIn`
- `parentalGate`
- `settings`
- `profileSwitcher`
- `profileSwitcherModal`
- `playerControls`
- `playerTracks` (Apple TV): the track selection panel
- `playerSettings` (iPhone and iPad): the player's real Settings button and
  panel, with Audio and Subtitles on top and fixture audio and subtitle tracks
- `playerOverlays` (iPhone and iPad): one production player overlay or panel,
  chosen by `PLINX_PLAYER_OVERLAY` (`pauseScreen`, `upNext`,
  `sleepTimerPrompt`, `infoPanel`, `chapters`, `queue`, `offsetBar`,
  `subtitleAppearance` or `feedback`), with fixture media over a stand-in video
  frame. Its services belong to a server that was never connected, so artwork
  shows the card placeholder and nothing reaches the network
- `quickActions`
- `libraryLoading`
- `selectServer`
- `downloadsGrid`
- `loadingGallery`
- `stateGallery`
- `designGallery`: every `PlinxButtonStyle` role and the shared media card,
  with their Debug design semantics
- `homeLoading`
- `playerBuffering`
- `playerLoading`
- `refreshLoading`
- `appStoreMediaDetail`

On Apple TV, `profileSwitcher` and `profileSwitcherModal` show fixture
profiles with no profile remembered as last active, so every choice needs the
parental gate. The harness gives the picker its own parental gate, already
unlocked as when Settings presents the picker, so choosing the PIN-protected
fixture opens its PIN keypad. That gate has no PIN, keeps its attempt counts
in its own `UserDefaults` suite, and never changes the app's gate.

`settings` shows unlocked Settings without the gate. On iPhone it opens the
section-menu layout on Kids and content; on iPad in regular width, the sidebar
layout. `VisualAuditUITests/test_captureSettings` captures whichever layout the
device shows, and `SettingsNavigationUITests` drives both.

`ManageUITests` drives Settings > Manage on iPhone and iPad through the sample
library (PIN 2468). Without the Manage fixture it checks the explanation shown
when no server can be managed. With `PLINX_UI_TEST_MANAGE=admin` it opens the
server, its Family Movies library and the library actions (Scan runs after its
confirmation without a PIN; Empty Trash asks for confirmation, refuses a wrong
PIN and runs with the right one), finds Moonbound with Find a Title, checks
that its Manage page offers Unmatch and Delete from Server and no Play, that
Unmatch and Delete each confirm first and then ask for the PIN, and that the
right PIN deletes it. It also checks that, even on the administered server,
a card's quick actions in kid mode offer no Manage entry. Its screenshots are
named `manage-*`.

Keep these routes deterministic and free of credentials or personal data.
When a visual-audit route needs account-backed content, capture loading or
empty states unless the test explicitly opts into the existing live-test mode.
On tvOS, the `signIn` route must not request or render a live Plex link QR
code. It renders a deterministic, credential-free preview QR payload so the
plate, hierarchy, and initial Refresh Code focus state can be captured without
network access.

`loadingGallery` renders the compact inline, regular glass, and hero video
variants together. `stateGallery` renders every `PlinxStateView` kind, each
handed both actions and the unavailable state a title it must not show;
`BrandingUITests/test_stateGallery_showsOneCompositionPerKind` checks that only
the error offers Try again, only offline offers Go to Downloads, and nothing
spins. `designGallery` renders every `PlinxButtonStyle` role and two shared
media cards whose badge and progress come from `MediaItemCardModel`;
`test_designGallery_buttonsExposePlinxRoles` checks that each role is hittable,
keeps its minimum height and exposes its Debug semantic, and
`test_designGallery_mediaCardShowsBadgeProgressAndLabels` that the standard card
shows the watched badge, a percentage progress value and its labels while the
Continue Watching card has no watch-state badge. On iPhone and iPad,
`playerSettings` hosts the player's real Settings button and panel;
`test_playerSettings_usesBrandedSelectionRows_withoutPlaybackSpeed` checks that
Audio and Subtitles come first, opens Audio, checks the selected and unselected
rows, chooses the other track and sees the selection move in place, checks the
sync and appearance rows, and checks that nothing offers playback speed. `playerBuffering` renders the actual Plinx-owned video
overlay against a deterministic colorful frame. Branding UI tests assert that
these fixtures contain the expected Plinx accessibility identifiers and no
native activity indicator. `playerLoading` renders the immediate playback
preparation surface with the high-contrast playback beacon and kid-friendly
back control.
`homeLoading` renders the production full-screen hero identity: the existing
animated rounded-square beacon at hero scale, with the full-color loop centered
inside, the outlined white wordmark beneath it, and no visible loading caption.
Its motion-enabled branding test samples the hero beacon before and after a
full 1.35-second perimeter cycle to ensure the animation never changes its
origin or size. Component tests cover fixed chase phase policy without
wall-clock timing; record portrait pixel baselines only after visual review.
`refreshLoading` provides a deterministic pull-to-refresh surface for visual
inspection of the branded refresh indicator and hidden native spinner.

The deterministic visual-regression inventory is captured under
`screenshots/fixtures/app-store/` by
`scripts/capture_app_store_screenshots.sh`. A localhost fixture service returns
fictional Plex and Youtarr data plus original abstract artwork, while the app
renders its production views and behavior. The only screenshot-specific
production-view harness is `appStoreMediaDetail`, which supplies the selected
fixture item to the real media-detail view model. The loading capture uses
`homeLoading`; all other captures use normal production routes or live fixture
loading. Keep the fixture service credential-free and capped at PG/TV-PG.
The command validates fixture density, rating ceilings, unique identifiers,
square channel artwork, and 16:9 video artwork before generating the Xcode
project and building. It builds once and captures both device sets. For a
fixture-only refresh, retain the existing inventory and capture only the
affected production screens:

```bash
./scripts/capture_app_store_screenshots.sh --only home,youtarr
```

Simulator readiness is bounded to 120 seconds and checks the simulator's
booted state without waiting indefinitely on a runtime service. The
presentation-only status bar override is also bounded and cannot block a
capture when the simulator is otherwise ready.

### tvOS focus rules

- one persistent shell owns the Plinx lockup, Home, Search, Library, optional
  Discover, and Settings; child screens must not add a second root picker
- the tvOS shell is a top-layer overlay, not a layout row or full-width material
  band; each screen keeps its background full-bleed and gives only foreground
  controls enough initial top clearance. The shell's page title (Search,
  Discover, a library) is the page's only title there: a page opened inside a
  tab (My asks, See all, a Youtarr channel) puts its own title below the
  shell, and a scroll view whose content can reach the top (Search, a title
  page, a Seerr title) applies `plinxTVScrollsBelowShell()`, which hides the
  shell's band of it, so nothing scrolls under the shell title. Backdrops
  behind the scroll view still reach the top edge
- only the active tab stack is mounted and eligible for focus
- every primary tvOS action must be reachable with remote UDLR navigation
- do not rely on touch, pointer, or click-only interactions on Apple TV
- every media card (`MediaItemCard`) is a real plain Button with the one card
  focus (`plinxCardFocus`) on its artwork; disable the native focus plate and
  never stack a second ring or independently scaled outline inside the
  artwork
- Profile selection, its modal presentation, profile PIN controls, logout,
  player controls, track choices, and quick actions must likewise suppress the
  native white focus plate and preserve readable white content on dark surfaces.
  A button that draws its own body takes `plinxTVFocusButton`, which applies
  PlinxUI's `PlinxFocusSurfaceButtonStyle`: the style reads `isFocused` inside
  the button, where tvOS sets it (a modifier outside the button never sees
  focus, so nothing showed it). The surface adds only a fill, ring, glow and
  scale, so a button keeps its layout size and place.
  `test_profileSwitcher_usesDarkFocusSurfaces_andThemesEveryPINControl`
  checks that the focused profile card and PIN key draw larger than their
  unfocused twins. Chrome buttons (`PlinxChromeButton`) and the Search and
  Youtarr clear buttons use it too
- no SwiftUI `TextField` or `.searchable` on Apple TV: both paint a white plate
  or open the system keyboard over the shell. Text entry is
  `PlinxTVTextEntry` (Search, Youtarr's Discover search and channel search,
  Manage's Find a Title, the Settings fields)
- holding Select on a Plex card opens quick actions without firing the card's
  normal action; Menu dismisses the sheet and restores the originating focus,
  and Download is never exposed in the tvOS sheet. In the sample library,
  `test_homeQuickActions_menuAndMoreInfoReturnToTheHeldCard` holds a Home card
  past the first screenful and checks that Menu, and Menu from the More Info
  page the sheet opened, both return to that card. The Apple TV player has no
  quick actions: a held Select there belongs to the focused control (a sync
  step repeats), never to a sheet over the video
- keep retry and refresh affordances focusable when they are part of the recovery path
- verify the default focus path for any screen that has a single primary action
- on Home, Search, Library, and Discover, pressing up from the first local region
  returns focus to that screen's selected header item instead of always jumping
  to Home
- moving left or right in the header changes live focus only; it does not change
  the active screen or the content region used by Down
- selecting a header destination synchronizes the visible screen, persistent
  selection, and live focus; a hover remembered from another screen must never
  survive that transition
- pressing down from any header item restores the last valid object for the
  active screen, then falls back to the nearest sibling, first content item, or
  selected header
- returning up from content assigns the owning header target atomically; the
  focus trace must not contain an intermediate Library target when another page
  owns the visible content
- a library detail page has its chips row and no Back (Up from a chip
  returns to the shell's Library destination); every page pushed on top of a
  tab (a collection, a playlist, a See all page, a person, My asks, a Discover
  section page, a Youtarr channel) starts with the Back/title band
  (`PlinxTVPageContextRow`) on the content edge, and a title page (Plinx and
  Seerr) with the labeled Back alone. The band is one focus section, so Up
  from any card of the first row reaches Back, and Up from Back reaches the
  shell's tab. Youtarr's Video details sheet uses the same band with no shell
  above it (`clearsShell: false`); Menu or its Back closes the sheet. An empty
  My asks still focuses Back, and Menu pops exactly one local level, so Menu
  there returns to Discover
  (`test_seerrMyAsks_emptyFocusesBack_andMenuReturnsToDiscover`) instead of
  leaving the app. Down from a library's filter chips reaches the rows even
  when no card sits under the chips: the rows are one focus section
- a pushed page with content focuses its first item when it opens (a
  playlist: Play), or the item the child left when it comes back from a title;
  an empty one (My asks with no asks) focuses Back, and so does a page whose
  content is still loading. Each page also names that target with
  `.defaultFocus`, so tvOS's own pick when the push settles is never Back by
  accident. The Video details sheet is the exception: it opens on Back and
  never moves the focus to Ask, because Ask sends the request at once with no
  confirmation step.
  `test_youtarrVideoDetails_opensOnBack_andOpeningDoesNotAsk` checks that Back
  still has the focus once the details have loaded, that Down from Back
  reaches Ask and Up returns to Back, and that Menu closes the sheet with
  nothing sent. By the same design, untested, a second Select that lands
  while the sheet opens lands on Back, which closes it
- a Plinx title page opens on Play (Resume). A series' Play is disabled until
  its next episode is found, so focus waits on Back and moves to Play once it
  can be pressed, if that is within one second of the wait beginning
  (`PlinxTVPageFirstFocus.handOffWindow`) and the child has not moved first.
  The wait begins when the page places its focus, when a player that Play
  opened closes, and when a reload disables a focused Play; a Play that
  becomes pressable later leaves Back focused. Focus entering from
  outside (a Down from the shell, a closed player that Play opened) lands on
  Play; Up from Play reaches Back, and Up from Back the shell. A Seerr title
  page opens on its action (Ask a grown-up, Watch), or on Back while it loads
  or when there is nothing to press; a Down from the shell lands on the
  action, Up from it reaches Back, and Up again the shell's active tab
- empty and loading states of a tab's own page leave focus in the header until
  a real destination exists, and content arrival must not steal focus, except
  from the Back that an Apple TV page focused while it loaded. On a page with
  the Back/title band, first content that arrives within one second of the
  page appearing (`PlinxTVPageFirstFocus.handOffWindow`) moves the focus from
  Back to the first item, and only while Back still holds it and no item has
  had it. Later content leaves Back focused, so a Select already on its way
  to Back never opens a title (`AppleTVBrowseFocusRoutingTests.test_pushedPageFirstContent_takesBackFocusOnlyJustAfterAppearing`).
  The Video details sheet is the documented exception to this hand-off: Ask
  sends its request at once, so the sheet never hands the focus to Ask, even
  within the one-second window. Its Back keeps the focus, and the child moves
  to Ask. When a focused Ask turns disabled after the child asks, the focus
  should land on Back, the sheet's `.defaultFocus` target (not covered by a
  test).
  A Plinx title page's series Play follows the same one-second rule (above),
  and so does a Seerr title page: its action takes the focus from the loading
  page's Back only when the title loads within a second of the page
  appearing. A title that loads later leaves the loaded page's Back focused,
  so a Select already on its way to Back never asks, watches or withdraws an
  ask; a reload of a page already open leaves the focus where the child left
  it
- opening parent-gated Settings records the invoking screen and focus, and
  focuses the selected sidebar row (Kids and content). Settings is upstream's
  split layout (`PlinxTVSettingsSplitView`): a sidebar of sections and a
  detail column whose pages push inside it with a breadcrumb. Moving through
  the sidebar previews each section after 150 ms; Right enters the detail
  column at its first control, Left from the detail returns to the selected
  sidebar row through the divider's focus gate, and the detail column
  restores each page's last focused control. Menu on a subpage pops exactly
  one page, Menu on a section's first page moves focus to the sidebar, and
  Menu in the sidebar closes and immediately relocks Settings, then focuses
  the shell tab of the page underneath. The sidebar has no title of its own
  (the shell names Settings) and clips its rows to its frame
- Settings has no tvOS X control. Moving up from the first sidebar row
  reaches the selected Settings header action; moving down returns to the
  selected sidebar row. Selecting Home, Library, Search, or Discover closes
  and relocks Settings and restores that destination's saved stack/focus
  without resetting it
- a Settings control joins the detail column's focus through
  `plinxSettingsFocus` (the shared rows, links, choices and toggles do it
  themselves). A page with no registered control, such as one that starts with
  a text field, falls back to the Back button after 400 ms
- Manage pages are Settings pages: server, library, result, season and episode
  rows, and every action row, register with the settings focus system. A
  server page opens on its Find a Title field (`manage.search`, registered as
  the page's default control); Down reaches its libraries. The parent PIN
  prompt of Delete, Unmatch and Empty Trash is a dialog with the parental
  gate's digit pad in its dark-panel look (`managePIN.key.<digit>`,
  `managePIN.unlock`) focused on 1; the pad's Confirm key is the only Confirm,
  and the action bar keeps Cancel. Menu on Empty Trash's PIN pad closes it and
  focuses the Empty Trash row again. The confirmation before it is the system
  alert, which focuses Cancel and sets two buttons side by side, so Right
  reaches the action; `ManageTVUITests` steps toward the action by the
  buttons' frames, fails when their frames overlap and give no direction, and
  requires its focus before Select. Delete from Server's dialog focuses Cancel
  first. A disabled settings row draws its label at half opacity
- a screen's own accessibility identifier goes on an accessibility container
  (`.accessibilityElement(children: .contain)` before
  `.accessibilityIdentifier`). On a plain stack the identifier is copied onto
  every descendant that is not inside another container (a `ScrollView` or
  lazy grid) and replaces their own: the Settings split, the profile picker
  and its PIN stage, and account setup lost their rows', pages', Back's and
  provider cards' identifiers this way until the first tvOS run. A custom
  focusable control built from an icon and a label (`.focusable` with a tap
  action, like sign-in's Refresh Code and Explore the Demo Library) combines
  into one element with its icon hidden, so VoiceOver and UI tests see one
  button, not two with the same identifier
- playback preparation exposes a default-focused Back action, supports Menu
  cancellation, and returns to the originating card after failure or exit
- the tvOS parental gate Select action enters the focused digit and never submits or dismisses the gate; only the explicit Unlock action submits
- account setup opens on the welcome screen, and Continue leads to provider
  choice with Plex and Jellyfin as two equal options.
  `LaunchSmokeUITests/test_firstLaunchWelcomeContinuesToProviderChoice`
  checks this on iPhone and iPad (equal button sizes, no cancel at first
  launch, Back returns to the welcome screen) without starting a plex.tv
  sign-in. On Apple TV,
  `AppleTVInteractionUITests/test_accountSetup_welcomeThenProviderChoiceBeforePlexSignIn`
  checks Continue's default focus, the demo entry below it, Plex focused first
  with Jellyfin below it at the same size, Menu back to the welcome portal,
  and Plex opening the QR code portal
- `AppleTVInteractionUITests` sends real Siri Remote UDLR and Select events
  through deterministic, network-free browse fixtures. Navigation changes must
  assert the exact focused accessibility identifier for Home, Library root,
  empty content, and Library detail.

Pure focus-state tests cover action-item selection, per-shape focus geometry,
no-scale Settings focus, active-destination resolution, modal restoration,
removed items, content fallback, nearest-sibling fallback, and Settings-to-tab
transition policy. The network-free tvOS harness uses the production shell
header, coordinator transition policy, and production-style plain-button cards.
Current Remote tests cover Home Down/Up, repeated Home/Library switching,
header hover without selection, visible Library focus, populated and empty
browse states, Library drill-down, Search field Down/Up with shell-focus trace,
Settings sidebar Down/Up to the header, navigation-based Settings exit and
focus restoration, absence of `settings.close`, the high-contrast parental
gate, Settings subpage, first-page and sidebar Menu behavior, the sidebar
selecting sections with About's addresses shown as text, Manage in the
sidebar with its explanation and, on the Manage fixture, the server, a library,
its actions and Empty Trash's PIN digit pad (`ManageTVUITests`), Youtarr dark
single-surface entry focus reached through Requests, the rating chooser page, playback preparation, profile/PIN focus surfaces, player controls,
Plex-card long-press quick actions, Home quick actions (Menu and More Info)
returning to the held card in the sample library, Youtarr Video Details
opening on Back and sending nothing, and localized library loading copy.
Search keyboard/results beyond the field handoff, Settings reordering,
optional Discover states, and playback buffering/failure/exit remain required
parts of the manual release-candidate navigation matrix until deterministic
fixtures are added for those flows.

The Home artwork, Library tile, Search field, Youtarr entry, Youtarr Video Details and Settings row Remote
tests attach 4K focus
captures named `tvOS-4K-home-focused-artwork`,
`tvOS-4K-home-focused-artwork-reduce-motion`,
`tvOS-4K-library-focused-tile`, `tvOS-4K-search-dark-field`,
`tvOS-4K-youtarr-dark-single-surface-fields`,
`tvOS-4K-youtarr-details-opens-on-back`, and
`tvOS-4K-settings-focused-row`. Inspect
them for one aligned outer ring, readable white content, no shell overlap, and
reclaimed header space. With Reduce Motion enabled, focused media must retain
its ring/fill cue while its scale remains 1.0.

### Apple TV Remote driver

`AppleTVRemoteWalkUITests/test_remoteDriver` drives the Apple TV app with the
Siri Remote while it runs, so a walk can follow what each screen shows. It is
a developer tool, skipped unless `TEST_RUNNER_PLINX_REMOTE_DRIVER_DIR` names a
directory on the Mac that runs the simulator. Start it in the background:

```bash
mkdir -p /tmp/plinx-driver
TEST_RUNNER_PLINX_REMOTE_DRIVER_DIR=/tmp/plinx-driver \
xcodebuild test -project PlinxApp/Plinx.xcodeproj -scheme Plinx-tvOS \
  -destination 'platform=tvOS Simulator,name=Apple TV 4K (3rd generation)' \
  -only-testing:Plinx-tvOS-UITests/AppleTVRemoteWalkUITests/test_remoteDriver
```

Send a batch of commands, one per line, by writing a temporary file and
renaming it to `command` in that directory. The driver runs the batch and
writes `response`, which ends with the focused element; read and delete it
before the next batch. The commands:

- `launch [KEY=VALUE ...] [-argument value ...]` relaunches the app with
  `--ui-testing --disable-animations` and those environment values and
  arguments, for example `launch PLINX_UI_TEST_MODE=demo` (the sample library,
  parent PIN 2468), `PLINX_UI_TEST_MANAGE=admin`, the Seerr fixture flags, or
  `PLINX_UI_TEST_SCREEN=<route>`;
- `press up|down|left|right|select|menu|playPause|home [count]`,
  `hold [seconds]` (a long Select) and `wait <seconds>`;
- `shot <relative/name>` saves a screenshot to `shots/<relative/name>.png`;
- `tree [name]` saves the accessibility hierarchy to `<name>.txt`;
- `find <identifier>` and `focus` describe an element and the focused one;
- `quit` ends the test, as do 30 idle minutes
  (`TEST_RUNNER_PLINX_REMOTE_DRIVER_IDLE` in seconds).

Only Remote presses reach the app. Something a walk changes stays changed on
that simulator until a walk changes it back. The Seerr preview switch is
hidden while `seerrKidRequestsInRelease` is `true`; if it is set back to
`false`, every `--ui-testing` launch keeps the switch in a scratch store
emptied at launch (`PlinxFeatureFlags.seerrPreviewStore`), and a walk turns
Seerr on with the fixture's `PLINX_SEERR_KID_REQUESTS=1`.

The release-candidate visual checklist targets tvOS 4K, iPhone portrait, and
iPad landscape for authentication, loading, home chrome, browse/detail,
Settings, player, empty, and error states. Also verify Reduce Motion, Increase
Contrast, large Dynamic Type on iOS/iPad, VoiceOver order and labels, and Siri
Remote or Switch Control traversal. A physical Apple TV smoke pass remains
required before release.

### Live smoke checks

- live home content renders expected sections
- Other Videos content keeps landscape geometry and uses each item's Plex thumbnail on Home plus Library Recommended and Browse
- Movies/TV content keeps portrait geometry
- section types remain visually distinct

## Device Coverage

The loading-indicator and lock snapshots in `SnapshotHarnessTests`
span three device sizes:

- compact iPhone width
- standard iPhone width
- large iPad width

This catches regressions that only appear at one size class. The token,
glass, button and card suites render each component at a fixed size on the
dark shell instead, so a reference changes only when the component does.

Every reference image is recorded at 3x on an iPhone simulator (the scripts
use iPhone 17 Pro Max). A 2x simulator, such as an iPad, renders each image at
two thirds of the reference size, so the snapshot suites inherit
`PlinxSnapshotTestCase`, which skips them there with that reason. Run them on a
3x iPhone simulator to compare: any 3x iPhone matches, so no dedicated
snapshot simulator is needed (the references pass on iPhone 18 Pro Max with
iOS 27.2, the iPhone the local test runs use).

## Common Commands

```bash
./scripts/ui_tests.sh --core
./scripts/ui_tests.sh --ui
./scripts/ui_tests.sh --snapshots
./scripts/ui_tests.sh --record
./scripts/ui_tests.sh --live
```

## Documentation screenshots

The README and product tour share images in `docs/assets/screenshots/`.
Capture the built-in demo through
`LaunchSmokeUITests/test_demoModeRendersProductionHomeAndRealPlayback` on both
iPhone and iPad. This test enters through Sign-in information, opens the
production Home and detail screens, and starts the real player with original
bundled sample video. It saves named screenshot attachments at each step.
`test_playerFitFillSurvivesHiddenControls` adds landscape Fit/Fill captures.

Use an available simulator ID from `xcrun simctl list devices available`:

```bash
source scripts/build_environment.sh
xcodebuild test \
  -project PlinxApp/Plinx.xcodeproj -scheme Plinx-iOS \
  -destination "platform=iOS Simulator,id=$PLINX_CAPTURE_DEVICE_ID" \
  -derivedDataPath "$PLINX_XCODE_DERIVED_DATA_PATH" \
  -resultBundlePath /tmp/plinx-demo-capture.xcresult \
  -only-testing:Plinx-iOS-UITests/LaunchSmokeUITests/test_demoModeRendersProductionHomeAndRealPlayback
xcrun xcresulttool export attachments \
  --path /tmp/plinx-demo-capture.xcresult \
  --output-path /tmp/plinx-demo-attachments
```

Let the build sign the app for the simulator
([signed simulator builds](testing.md#signed-simulator-builds)): an unsigned
build can't keep the sample sign-in in the Keychain and goes back to the
welcome screen. Use a fresh result path for each run. After the test passes, inspect the named
images and copy the selected captures to the shared documentation directory.
The attachments use the full display to avoid rotated app-window crops on
iPad. Normalize image orientation before stripping metadata; otherwise removing
the orientation tag can leave a landscape capture sideways.
Keep captions explicit that these are sample-library screenshots. Strip PNG
metadata with `scripts/release/strip_png_metadata.py` before committing.
Docusaurus copies these assets with `docs/`; do not duplicate them in
`website/` or promote regression mock artwork into release screenshots.

## Re-Recording Snapshots

Use recording mode only when a visual change is intentional:

```bash
./scripts/ui_tests.sh --record
```

Review the generated images before committing them. Before re-recording a
failing reference, check `git log` of the component: if it is unchanged since
the reference was made, the difference is renderer or OS output and
re-recording is right; if it changed, decide which side is wrong first. In
November 2026 the lock references were re-recorded for text antialiasing
alone, and the loading-indicator references for the canonical Plink Loop mark
and 184-point hero beacon, which they predated.

## What Is Intentionally Out Of Scope

- generic network/server correctness beyond the mocked test boundary
- AetherEngine internals
- complete live-service coverage in CI

Use live parity tests and manual verification when a change crosses those boundaries.
