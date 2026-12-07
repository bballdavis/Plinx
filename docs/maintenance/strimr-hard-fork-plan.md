# Strimr Hard-Fork Plan

Decision date: 2026-11-23. Phases P0 to P3 are done on the
`feat/strimr-hard-fork` branch; see [Status](#status). The pairing machinery is
gone, `AGENTS.md` carries the fork rules, and the
[upstream provenance page](upstream-strimr.md) records the absorbed base and
how each downstream patch was settled. The rest of this page is the plan as
decided, kept for its reasoning; where the branch differs, the status notes
say so.

## Status

Status as of 2026-11-25, on `feat/strimr-hard-fork`.

**Done:**

- **P0, decisions.** D1 to D9 as recommended. D10 changed: the absorbed code
  lives in `PlinxApp/Core` and `PlinxApp/Platform/<platform>` instead of a
  `Strimr/` subtree, and upstream changes are ported by hand rather than
  cherry-picked with `-X subtree`. `config/release-dependencies.env` keeps
  only `STRIMR_FORK_BASE`; the package pins live in `PlinxApp/project.yml`.
- **P1, fork day.** Strimr upstream `0235d27` imported and absorbed. macOS,
  the Top Shelf extension, Trakt and Simkl, Sentry and the Strimr app shells
  are deleted. External players are disabled, and Live TV is replaced by a
  service that is never available. The sibling checkout, pin, seam verifier,
  Strimr runners and CI clone steps are removed, and `branch-pairing.md` is
  deleted.
- **P2, safety boundary.** `ContentSafetyGate` and `SafeMediaServices` in
  `PlinxApp/Core/Safety`, wrapped in `MediaServices.init`, with
  `reviewedRequirements` and the `SafeMediaServicesTests` conformance test.
  `ContentRatingNormalizer` in `PlinxCore` (adult-only ratings always
  rejected). The six `Safe*ViewModel` decorators, `StrimrAdapter` and the
  `PlinxContentRules` copy of the gate's rules are deleted; callers with an
  explicit policy use `ContentSafetyGate(policy:)`. Launcher and player-load
  authorization cover every queue member.
- **P3, one implementation per concept.** The Plinx timeline (with chapters,
  skip segments, scrub preview, end time and tvOS swipe scrub), iOS player
  controls, tvOS player buttons and track selection, the launcher, sign-in,
  server and profile selection, root tabs, backdrop gradient, rating label
  and downloads settings each have one implementation. The tvOS system
  player style and the upstream tvOS timeline it used are deleted, so the
  Plinx timeline is the only one. The Plinx screens run
  on the upstream view models, and the downstream patches are rebuilt in
  place (see [upstream provenance](upstream-strimr.md)).
- **Also landed early:** Jellyfin provider choice at onboarding (P4),
  account and server management in parent settings (P6), and from the shrink
  review: the offline-session coordinator and `DownloadOwnershipStore`
  retired in favor of upstream's offline system and `ownerID`, the Top Shelf
  session export removed, the sample library running through the real
  session stores and boundary, and `TvHeroIdentityView` deleted. The
  filtered **My Favorites** Home row from the feature plan
  (`HomeFavoritesStore`) replaces upstream's Favorites screen, which no Plinx
  screen opened.

**What remains:**

- **Verification of P1 to P3.** Where the branch stands: both apps and all
  four test bundles build (the tvOS ones for arm64 only, since `libdovi.a` has
  no x86_64 slice). On an iPhone simulator the whole iOS unit suite passes
  (`Plinx-iOS-UnitTests`: 619 XCTest tests, 16 of them skipped, and 1,110
  Swift Testing tests from `PlinxApp/CoreTests`, including
  `SafeMediaServicesTests`, `OfflineSessionAccessTests`,
  `DownloadOwnershipMigrationTests` and `SetPinFlowTests`). The whole
  `Plinx-iOS-UITests` target, with Youtarr's contract server running, ran on
  iPhone and on iPad: 106 tests each, with 82 passed and 23 skipped on iPhone
  and 81 passed and 24 skipped on iPad. The skips are the live-server tests
  (`LibraryTabUITests`, `LiveRenderSmokeUITests`, `QuickActionMenuTests`,
  `YoutarrLiveSmokeUITests`) and the Settings layout of the other device
  class. The one failure on both was
  `HomeScreenSectionUITests.test_homeScreen_rendersAtLeastOneSection`, which
  needed a live Plex server: the scheme passes an unset token as an empty
  string, which the class's own check took for a credential, so it failed
  instead of skipping. The class now checks Home's rows in the sample library
  and needs no server. `SeasonDownloadOfflineUITests` failed on iPad until it scrolled
  the form-sheet episode picker to its episodes; a `DesignBaselineUITests`
  failure on one iPad run passed on rerun. Still open:
  - **Apple TV.** The tvOS 27.2 simulator runtime is installed now, and the
    whole `Plinx-tvOS` scheme passes on an Apple TV 4K simulator, twice in a
    row: 75 tests (42 unit, 33 UI), 6 skipped (the live parity tests, and
    `AppleTVRemoteWalkUITests`, which runs only with a script; its Remote
    driver, added since, skips the same way), with
    `AppleTVInteractionUITests` and `ManageTVUITests` among them. The first
    run failed eight, all on app bugs, now fixed: a screen identifier on a
    plain stack (the Settings split, the profile picker and its PIN stage,
    account setup) replaced its controls' identifiers, and sign-in's Refresh
    Code read as two buttons. `ManageTVUITests`' admin walk also expected the
    Empty Trash alert's buttons in a column, where tvOS sets two side by
    side; it now steps to the action by frame. Still open on Apple TV:
    - the hands-on Remote pass in the checklist below, for what no test
      drives (Discover, the player's menus and panels, title and library
      pages). A simulator pass with the Remote driver
      ([Apple TV Remote driver](../development/ui-testing.md#apple-tv-remote-driver))
      on the sample library, the Seerr fixture and the Manage fixture walked
      Home, Library, a title page, Search, Discover, the player's panels,
      Settings, Manage and the profile picker. What it found is fixed, and a
      second driver pass checked each fix on the simulator:
      `plinxTVFocusButton` now shows its focus (PlinxUI's
      `PlinxFocusSurfaceButtonStyle` reads focus inside the button; the
      frozen player buttons keep their sizes and places); My asks, See all, a
      Youtarr channel, Search, a title page and a Seerr title page no longer
      print under the shell's title (`plinxTVScrollsBelowShell()` and page
      bands below the shell), and Youtarr's Discover has no second Discover
      heading; My asks and Video Details' Close take focus; Menu on an empty
      My asks, or in the header over a pushed page, goes back instead of
      leaving the app; Library > Collections' card is reachable from the
      chips, a library's hero no longer shows another library's title, and
      its rows run to the screen's bottom edge; Youtarr search, channel
      search and Find a Title use the Plinx entry with no white plate or
      system keyboard over the shell; the Seerr alerts read dark on their
      white focus plate; episode stills take the card focus; Menu in the
      Settings sidebar focuses the shell tab; Menu on Empty Trash's PIN pad
      returns to its row; Delete focuses Cancel first; the PIN dialog has one
      Confirm on a dark pad; disabled settings rows dim; the Settings sidebar
      has no second title and clips its rows; the title page, track panels,
      server choice and profile PIN use the PlinxUI type roles, and Read
      more shows only when the summary is cut; the player has no Select-hold
      quick actions, one Select steps a sync value, subtitle sync reads in
      seconds like its buttons, and player messages stand at the top, clear
      of subtitles. Still open from that pass: when the End of Episode
      sleep timer pauses a second before the end and the child resumes, the
      player stays on the last frame showing Pause (an end the timer claims
      without its pause point now shows the paused state and the timer's
      message); and Menu on a sync, zoom or track panel leaves no focused
      element reported to UI tests for a moment, though the control under it
      draws focused.
      Fixed since, on every platform: Set Parental PIN checks the current
      PIN at its first step (counted toward the gate's lockout) and says
      when a save did not change the PIN, and the gate's wrong-PIN and
      lockout messages read on the gradient.
      Not reached: the library Type and Sort chips (the sample library has
      none), a collection or playlist page, the queue, chapters and Up Next
      (the sample library has no play queue, so an episode's end closes the
      player), and the connection recovery card (no Apple TV route).
  - **Archive validation** must show no Sentry, Trakt or Simkl strings.
    `validate_testflight_archive.sh` fails on any Trakt or Simkl text,
    including UTF-16 values in compiled string tables, and on Sentry artifacts
    and DSN markers. It does not scan for bare "sentry", which matches Swift
    identifiers such as `previousEntryID`. It has not run on this branch.
  - **Live parity tests** must pass on Plex (and Jellyfin, P4). No live
    server is reachable here.
- **Tests.** The pairing-era `StrimrUpgradeSeamTests` is deleted;
  `OfflineSessionAccessTests` (download ownership and the first offline
  launch after the update, `PlinxLegacyOfflineSession`) and
  `DownloadOwnershipMigrationTests` pass, and `PlinxApp/CoreTests` runs inside
  `Plinx-iOS-UnitTests`. The live parity tests are the ones left to run.
- **Seerr kid flow (P5).** The Seerr protocol is done (P2):
  `SeerrCatalogService`, its raw repository, `SeerrCertificationStore` and the
  gate's Seerr judgment, wrapped by `SafeSeerrCatalogService` through
  `SeerrServices` and covered by `SafeMediaServicesTests`. The per-profile
  Seerr session is built too: `SeerrProfileSession` signs in as the profile's
  own Seerr user with no owner-token fallback and logs out on profile switch
  and Log Out ([Seerr in Discover](../product/seerr-discover.md), steps 2 and
  3). It fails closed on what it cannot read: a Seerr user sent without its
  permissions, Seerr's owner and a Plex Home user whose admin flag is unknown
  are refused. Log Out deletes the certification cache, and a leftover
  `connect.sid` in the shared cookie jar is deleted once per install. The navigation
  split is built (step 1): the tab is **Discover**, and its stack pushes typed
  `DiscoverRoute`s per source, so Seerr and Youtarr no longer share a pushed
  type; Seerr routes are refused while the kid flow is off. Parent settings
  are built (step 4): Settings › Requests › Seerr sets the server, checks its
  version and public settings, shows each profile's Seerr user, permissions,
  request limits and local user, and links to Seerr's approvals. The kid
  screens are built (step 5): one Discover page with chips, the Seerr title
  page with Ask a grown-up, the proxy-only artwork, the Seerr card on
  `PlinxMediaCard`, and My asks shared with Youtarr through one status model
  (`KidRequestStatus`); a Debug Seerr fixture drives them in
  `SeerrDiscoverUITests`. The upstream Seerr screens, their view models and
  the clients built on a bare `URLSession` are deleted, and the Home hero's
  trending reads the safe catalog. Unified search is built (step 6): the
  Search tab shows Watch now, Ask a grown-up and Videos, and a title the
  library has shows under Watch now only (`UnifiedSearchUITests`). Per-profile
  gating is built (step 7): the sanitizer's Seerr switch and the upstream
  Seerr tab setting are gone, and each profile is judged on its own link
  (`SeerrKidAccess`). Live verification remains (step 8): the owner runs
  `scripts/tests/live_seerr_tests.sh` (`SeerrLiveTests`) against a live Seerr
  3.4 or later server, then checks the kid flow on devices. On 2026-11-29 the
  owner turned Seerr on (`seerrKidRequestsInRelease = true`) so the live
  test runs in internal TestFlight builds, before the checklist below was
  finished; see [Turning Seerr on](#turning-seerr-on).
- **Owner's verification checklist.** Seerr stays off for kids until items
  1 to 3 pass. All of it runs on the family's own servers and devices.
  1. **Live Seerr test.** In `test_creds.yaml` at the repository root
     (ignored by git) set:

     ```yaml
     PLINX_SEERR_URL: "https://your-seerr"     # https, or http on the home network
     PLINX_PLEX_TOKEN: "your-plex-token"       # only to switch to the kid on plex.tv
     PLINX_SEERR_KID_PROFILE: "Kid"            # the kid's Plex Home user, by name
     # PLINX_SEERR_KID_PIN: "1234"              # only if that Home user has a PIN
     ```

     Run `scripts/tests/live_seerr_tests.sh`. It must end with
     `test_liveSeerr_kidSignsInSeesOnlyAllowedTitlesAndLogsOut passed`; the
     `[seerr-live]` lines show the version, image caching, local sign-in and
     the kid's Seerr user. To check one real request, add
     `PLINX_SEERR_REQUEST_TMDB_ID: "movie:<TMDB id of a G movie>"` and run it
     with `--request`, then approve or decline that request in Seerr.
  2. **Devices.** Any build lists Seerr while `seerrKidRequestsInRelease` is
     `true` (with it `false`, use a Debug build and turn on **Seerr requests
     (preview)** first). In Settings > Requests (parent PIN), set the Seerr
     address under Seerr and read each profile's link. On the owner's server the page must
     show both notices: posters need Seerr's image caching (kids see plain
     title tiles until it is on), and a Seerr local user only works once
     password sign-in is on in Seerr. Then, as each kid, use Discover (chips
     and rows), Search (**Ask a grown-up**), a title page, **Ask a grown-up**
     and My asks, and check in Seerr's Requests that each request names that
     kid's own Seerr user and stays **Pending** until you approve it:
     - a **Plex Home kid with an email**: links as their own Plex user;
     - a **managed Plex kid** (no email): note whether their own Plex
       sign-in links (not yet verified, and doubtful: Seerr finds users by
       email); if it does not, link a Seerr local user for them;
     - a **local-user kid**: in Seerr, turn on local (password) sign-in in
       the user settings and create a local user without Admin or
       Auto-Approve; add it under that kid in Settings > Requests > Seerr. The
       link must read as linked, not "password sign-in is off".

     For each kid: nothing over their ceiling, unrated or adult shows; the
     kid pages have no trailer or outside link; **Stop allowing** or removing
     the local user takes Seerr away from that kid at once. A Jellyfin kid
     (Quick Connect) needs a Jellyfin-backed Seerr, which the owner's server
     is not.
  3. **Apple TV Remote pass** (an Apple TV, or a Mac with a tvOS simulator
     runtime). With the Remote only: Settings opens on the split (sections
     left, page right) and every section, including Requests (and its preview
     switch while the constant is `false`), is reachable and returns with
     Back; **Manage** lists the
     servers, and Delete, Unmatch and Empty Trash ask for a fresh PIN; in
     Discover, focus moves through the chips, the rows, a Seerr title page
     and **Ask a grown-up**, and Back returns to the row.
     `ManageTVUITests` passes on the tvOS simulator; run it on the Apple TV
     too. In the player, focus moves through the
     Settings menu and its submenus, the audio and subtitle panels, subtitle
     appearance, the sync and zoom bars (a held step button repeats) and the
     Up Next and sleep-timer prompts, each focused control showing the Plinx
     ring and never the white plate. The audio and subtitle panels changed
     look with the other panels (tighter corners, a brighter outline, a
     smaller focus glow and a stronger focus fill): check that a focused row
     and the current choice still read apart. On a title page, Back, Read
     more, the season pills and the episode cards take focus in order and Up
     from Back reaches the header; on a library page the filter chips do the
     same (about 50 points tall, where the pills were 58; Type and Sort show
     an up chevron while their panel is open, never a checkmark), and the
     hero's ratings and the search field's text read cleanly. Text that
     must keep its Apple TV size: Settings > Parental PIN's step title and
     wrong-PIN error, the connection recovery card's title and message, and
     server choice's No servers heading.
  4. **Turn it on.** Once 1 to 3 pass, set
     `PlinxFeatureFlags.seerrKidRequestsInRelease` to `true` in
     `PlinxApp/App/PlinxFeatureFlags.swift`: that one constant ships Seerr to
     kids in Release. Update the test and docs listed under
     [Turning Seerr on](#turning-seerr-on) in the same change.
- **Jellyfin (P4).** End-to-end kid flow and live parity on a Jellyfin server.
  Seasons and episodes now must pass on their own rating and their series'
  rating, and one with no rating of its own is judged by its series
  (`f2542cdf`). Confirm on a real Jellyfin library, where unrated episodes are
  common, that a normal family still sees episodes. Read Jellyfin's parental
  policy.
- **Parent tools (P6), built; Apple TV verification open.** Every step of the
  [settings structure](../product/settings-structure.md) ("Implementation
  order") has landed: one section list on every platform, the iPhone menu,
  the iPad sidebar, the restored Apple TV split, the merged Libraries,
  Playback and audio and Accounts pages, the Youtarr and per-download
  confirmations, the fresh-PIN rule, and **Manage**:
  - Settings > Manage (`ParentManageView`) is the one parent entry to server
    administration on iPhone, iPad and Apple TV. It lists the servers whose
    `services.authorization` allows management, explains an empty list
    (with Switch profile when the account owns a server the active profile
    cannot manage), and shows offline servers disabled.
  - Each server page searches titles through `MediaServices` (policy-filtered,
    without the profile's hidden libraries) and lists every movie and TV
    library with the restored `LibraryManageController` actions. A title's
    Manage page runs `MediaQuickActions.manageActions(for:)` with
    `MediaManageController`, `mediaManagePresentation` and toasts, and lists
    a show's seasons and a season's episodes.
  - Delete, Unmatch and Empty Trash confirm, then ask for a fresh parent PIN.
    `ParentPINApprover` enforces it below the views: the actions consume a
    single-use, target-bound, 60-second approval minted only from
    `ParentalAccessCoordinator.unlock(withPIN:)` and void once the gate
    locks, and fail closed with no PIN, no approver, an unreadable Keychain
    or a lockout.
  - `ParentPINApprovalTests`, `ParentManageViewModelTests`, the additions to
    `MediaQuickActionsTests` and `LibraryManageActionsTests`, two new
    `SafeMediaServicesTests`, and the three existing gate tests pass, as do
    `ManageUITests` on iPhone and iPad through a Debug-only admin fixture
    (`PLINX_UI_TEST_MANAGE=admin`).
  - `ManageTVUITests` and the Apple TV Settings split's Remote tests pass on
    a tvOS simulator. Still open: a Remote pass over Manage on an Apple TV
    before release. Seerr request management is a separate task.
- **Re-check the review fixes (`f2542cdf`).** They landed after the last
  review and have only been compiled. Check that:
  - judging seasons and episodes by their series' rating keeps episodes
    visible for a normal family, and an unknown series rating fails closed;
  - Jellyfin items take the stricter of the official and custom ratings,
    and 19, R21 and similar age ratings count as adult-only;
  - the lease that keeps the gate open during a Plex sign-in from Settings
    ends on every exit path, and switching profiles with no remembered
    profile asks for the PIN without locking a family out;
  - the update keeps every profile's hidden libraries (family-wide
    fallback), the first offline launch after the update shows the right
    child's downloads (`PlinxLegacyOfflineSession`), and old resume points
    carry over;
  - a volume cap above 70% applies, background audio and Picture in Picture
    work only when a parent enables them, and tvOS scrubbing still works
    after the system player was deleted.
- **Earlier UI fixes.** Confirm on devices that the fixes from `5cf81cc0`
  and `f068ac43` survived the port:
  - at launch, a loading state (not offline) shows while connecting;
  - a failed download offers Redownload and Remove;
  - library grids spread their cards evenly;
  - More Actions sits in the auto-hiding player header;
  - the header buttons match the Back button;
  - the timeline sits just above the time labels, with the lock row above
    the hump;
  - the played color stops at the hump's peak;
  - the library Recommended tab shows every row, not only Recently Added.
- **Owner decisions.**
  - Downloads made before per-child ownership that have no ownership record
    are parent-only.
  - Jellyfin search returns nothing once any Jellyfin library is hidden.
  - Choose which AetherEngine fork to follow.
  - Decide whether the marketing copy (README intro, website hero, App Store
    description) should name Jellyfin.
  - The new audio background mode needs an App Review note.
  - Jellyfin LAN discovery on iPhone and iPad needs the multicast
    entitlement, which only the developer account holder can request.
- **Shrink (P7).** Done so far:
  - the upstream settings, home, library, search and collection screens,
    the second demo system, the external-player code, and the
    `StrimrAdapter`, `PlinxContentAuthorization` and
    `SafePlaylistPlaybackSelection` aliases are deleted;
  - the UI-test hooks build only in Debug;
  - every platform has one "see all" page, `PlinxHubDetailView`, for
    library rows and related rows, and the absorbed `HubDetailView` is
    deleted (see below);
  - every kid-facing media card is one card: PlinxUI's `PlinxMediaCard`,
    drawn through the app's `MediaItemCard` adapter. Home's and Library's
    cards, upstream's `MediaCard`, `PortraitMediaCard`, `LandscapeMediaCard`,
    `FolderCard`, `WatchStatusBadge`, the skeleton cards and the
    never-activated upstream card context menu are deleted
    ([design-system consolidation](../product/design-system-consolidation.md),
    step 6);
  - the absorbed upstream theme (`Core/Views/Theme`) is deleted: visual tokens
    and shared components live in PlinxUI, and the rail metrics that need app
    types sit next to `MediaCarousel` (consolidation step 9, 2026-11-25). The
    unused upstream views its audit listed (the profile-entrance views, the
    old download rows and offline banner) and `LibraryViewModel.manageActions(for:)`
    are deleted. The branding accessibility hooks are Debug-only
    (`plinxDesignSemantic(_:)`), and the Debug `designGallery` route covers
    every button role and the shared card. Step 8 (restyling the absorbed
    screens by area) is complete: all five areas (media detail, the Apple TV
    cast row, the hub, person and playlist pages, the player overlays and
    panels, downloads and offline, and everything else reachable), lone
    glyphs on `IconSize` tokens, and a final sweep that removed the Apple TV
    pill button style and the last kid-screen literals.
    `BrandingAssetsTests.test_screensKeepNoStep8Literals` keeps them out,
    allowing only the frozen chrome, Live TV, subtitles, a grown-up's
    screens, the Apple TV profile switcher and the Debug routes. A review of
    step 8 is addressed (`b647958`): Apple TV text sizes kept on Set PIN, the
    recovery card and server choice; legible Now Playing and held step
    buttons with any accent; fixed tabletop Unlock and profile badge glyphs;
    the card press drops its squeeze under Reduce Motion; a labeled transfer
    capsule on every running download; Asked for a Youtarr duplicate whose
    answer carries no request; and the unreachable kid offline state
    (`OfflineUnavailableView`, `unavailableWhenOffline()`) and its Go to
    Downloads action are deleted;
  - the design work and the Seerr kid flow are on one branch: the Seerr,
    Discover, Search, My asks and Youtarr screens draw only with PlinxUI
    tokens and components (Video Details' request uses `PlinxButtonStyle`,
    and My asks draws each status with `PlinxRequestStatusBadge`).

  Still to do: close the remaining dead-code items below.
- **P8** is unchanged: Live TV allowlist, a filtered Top Shelf, and in-app
  approvals.

### Turning Seerr on

Kid-facing Seerr is behind `PlinxFeatureFlags.seerrKidRequests`
(`PlinxApp/App/PlinxFeatureFlags.swift`):

- **Release builds:** the constant `seerrKidRequestsInRelease`, `true` since
  2026-11-29 so the owner can set Seerr up and test it in internal
  TestFlight. Settings › Requests lists Seerr. Setting it back to `false`
  turns Seerr off in every Release build.
- **Debug builds:** while the constant is `false`, the parent-gated **Seerr requests (preview)** switch in
  Settings › Requests, off by default, or `PLINX_SEERR_KID_REQUESTS=1` with
  `--ui-testing` for the UI-test fixture (`SeerrUITestFixture`, with
  `PLINX_UI_TEST_SEERR=fixture` in the sample library) and the live test.
- **Either way,** a profile sees Seerr only with a working link: its own
  identity or a parent's local user, Seerr 3.4.0 or later, and a permission
  review that passed (`SeerrKidAccess`). Settings › Requests › Seerr shows
  each profile's link.

Live verification (step 8 of [Seerr in Discover](../product/seerr-discover.md))
is the owner's, on the family's Seerr server:

1. Fill in the Seerr keys of `test_creds.yaml` (see
   [Live Seerr test](../development/testing.md#live-seerr-test)) and run
   `scripts/tests/live_seerr_tests.sh`: the named Plex Home kid signs in as
   themselves, the permission review passes, nothing over a strict ceiling,
   unrated or adult shows, and the kid's requests are their own.
2. Optionally, with `PLINX_SEERR_REQUEST_TMDB_ID` set, run it with
   `--request`: this creates a real pending request; check in Seerr that it
   is the kid's and waits for you.
3. In any build while the constant is `true` (with it `false`, a Debug build
   with **Seerr requests (preview)** on), check Discover,
   Search, the title page and My asks on iPhone, iPad and Apple TV for each
   kind of kid the family has (Plex Home, managed Plex, Jellyfin, Seerr
   local user).

To ship Seerr to kids after the owner's live verification (step 8 of
[Seerr in Discover](../product/seerr-discover.md)): set
`seerrKidRequestsInRelease` to `true`. That one constant turns the flag on in
every build, lists the Seerr settings in Release and hides the preview
switch. In the same change, update
`SeerrParentSettingsTests` (`Release builds ship Seerr, still behind each
profile's own link` checks the constant), the privacy pages and the parent guide.
Setting it back to `false` brings back the kid-flow-off UI tests in
`SeerrDiscoverUITests` and `UnifiedSearchUITests`, which skip while it is
`true`; run them on iPhone and iPad in that change.

## Decision

Plinx will **hard fork Strimr**: Strimr's source moves into the Plinx
repository and becomes Plinx code. The sibling checkout, the Strimr pin, the
`dev-plinx` pairing branch, and the source-token seam contract all go away.
Upstream Strimr becomes a feature feed that Plinx reviews and ports from on
purpose.

**Why:**

- **Shape-matching overrides break on every upgrade.** Plinx compiles about
  22k (iOS) to 23k (tvOS) lines of Strimr into its app module. It overrides
  Strimr by excluding files and declaring same-named types, with 27 type-name
  collisions and 42 seam tokens. Any upstream rename or new parameter breaks
  the build. In the 2026-11 audit, only 5 of 25 trial cherry-picks applied
  cleanly.
- **Plinx is no longer a thin skin.** Plinx owns about 28.5k lines of app code
  and 10.9k lines of tests, more than the Strimr code it compiles.
- **Owning the code makes safety structural.** Plinx can delete what it will
  never ship, and filter every content source at one boundary instead of in
  six view-model wrappers plus view-level checks.

**Fork base:** current upstream (audited at `0235d27`, 2026-11-21), not the
current pin. Plinx now wants most of upstream, including Jellyfin, Seerr and
the Manage menu. Porting the provider layer onto the old pin would redo the
whole migration piece by piece. The [commit triage](strimr-contributions/15-upstream-main-migration-plan.md)
classifies all 282 commits since the old base.

## Decisions Before Fork Day

| # | Decision | Recommendation | Why |
|---|---|---|---|
| D1 | OS minimums | Raise to iOS 18, iPadOS 18 and tvOS 18 | Upstream (#192) and its AetherEngine revision require 18. iOS 18 and tvOS 18 run on the same iPhones and Apple TVs as iOS 17 and tvOS 17; iPadOS 18 drops only the 7th-generation iPad. Confirm against Apple's current support lists before writing release notes |
| D2 | Xcode | Already 27.2 (`51c556e`) | No action needed |
| D3 | Trakt and Simkl | Exclude | Sends children's viewing history to third parties. Zero collection is the baseline, and `AGENTS.md` requires an explicit privacy decision before adding trackers |
| D4 | External players | Exclude | Policy: handing playback to another app bypasses content checks and the volume cap |
| D5 | Live TV | Exclude in v1. Later, parent-approved channels only | Program and channel models carry no rating, so per-item filtering cannot fail closed |
| D6 | Top Shelf | Exclude in v1. Later, read a filtered cache | Upstream's extension fetches over HTTP directly, bypassing every filter |
| D7 | macOS | Exclude | No product scope |
| D8 | Seerr | Adopt with the kid model below | Requested feature. Needs certification filtering and per-kid attribution |
| D9 | Manage menu | Adopt behind the parental gate | Requested feature. All settings are already parent-gated |
| D10 | Fork location | Plinx repository, under `Strimr/` | One repository, one source offer, no pairing |

## Target Architecture

### Repository layout

```text
PlinxApp/            app shells, Plinx screens, App Review demo
Strimr/              vendored upstream, edited in place (no shadows, no seams)
  Shared/  Strimr-iOS/Features/  Strimr-tvOS/  LICENSE  UPSTREAM.md
Packages/PlinxCore   safety policy, rating normalization, parental logic
Packages/PlinxUI     brand, theme, loading, focus
```

`Strimr/UPSTREAM.md` records the fork base commit, the date of the last
feature review, and a link to the triage. `config/release-dependencies.env`
keeps the AetherEngine pin, and a `STRIMR_FORK_BASE` value replaces the
`STRIMR_*` pairing keys so the documentation dependency loader still renders
the base revision.

Keep upstream's directory layout under `Strimr/` for the first two or three
feature reviews. Then `git cherry-pick -x -X subtree=Strimr <commit>` still
applies most upstream fixes directly. Restructure only after that window (see
"Later: module boundaries").

### One safety boundary

Upstream now has a provider seam: `MediaServices`
(`Shared/Services/MediaServices.swift`), assembled from the protocols in
`Shared/Services/Protocols/MediaServiceProtocols.swift`. Each provider builds it
in one place: Plex in `PlexMediaServices.swift`, Jellyfin in
`JellyfinMediaServices.swift`.

Add a Plinx `SafeMediaServices` that wraps every content-returning service at
those construction points, on **every platform** (upstream's offline decorators
skip tvOS):

| Service | Plinx filtering |
|---|---|
| Home, library, search, hub detail | Drop items that fail `SafetyInterceptor`; drop hubs that end up empty; compact pagination |
| Detail (seasons, episodes, collections, person filmography, extras) | Same filter. A detail lookup for a blocked item returns "not found" |
| Favorites, playlists | Filter entries; writes are allowed only where the feature table says so |
| Playback (queue, autoplay, post-play) | Every queue member re-checked; `PlinxPlaybackLauncher` stays the final check |
| Downloads | Ownership scoping (server plus profile or user) plus the current policy |
| Live TV, DVR | Not wired in v1 |
| Management | Present only while the parental gate is unlocked |

Seerr has no service protocol upstream; its view models build repositories
directly (`SeerrDiscoverViewModel`, `SeerrMediaDetailViewModel`,
`FeaturedTrendingLoader`, and others). Add a `SeerrCatalogService` protocol so
Seerr goes through the same wrapper.

This replaces six `Safe*ViewModel` decorators (676 lines), most of
`StrimrAdapter` (205), the `itemFilter`/`hubFilter` seams, and the view-level
filtering. New upstream screens are then filtered without any extra work. When
a parent changes the rating ceiling, the wrapper publishes an invalidation and
upstream's fresh-data refresh reloads the visible screens.

**Conformance test:** a fake provider returns one allowed item and one
over-ceiling or unrated item from every protocol method. A table-driven test
asserts that the blocked item never leaves `SafeMediaServices`. Any new
protocol method that isn't listed in the table fails the test.

### Rating normalization

`MediaItem.contentRating` already carries Plex `contentRating` and Jellyfin
`OfficialRating`. Upstream never filters on it.

- `PlinxRating` parsing moves to a normalizer in `PlinxCore` that accepts US
  movie and TV systems, common prefixes (`US-`, `Rated `), and the forms Plex
  and Jellyfin produce. Anything else is rejected, which keeps today's
  fail-closed default.
- Add other national systems only with tests and a parent-visible mapping.
- Map Jellyfin tags to Plinx labels so label-gated libraries work the same way
  on Jellyfin.

## Feature Plan

Apply the "kid app, but useful" test to every feature.

| Feature | Stance | Kid-facing behavior | Work |
|---|---|---|---|
| **Jellyfin** (#148 and follow-ups) | Adopt | Same filtered browsing as Plex | Onboarding source picker. Quick Connect first on Apple TV. Normalize ratings. Read `Policy.MaxParentalRating` and `BlockUnratedItems` (not decoded upstream) and suggest a kid Jellyfin user with server-side limits as a second layer |
| **Multi-server** (#200) | Adopt | Merged home across servers, each item filtered | Key download ownership by account plus server. Generalize `OfflineSessionSnapshot` from Plex-only to an account |
| **Seerr** (#235 and later) | Adopt | "Ask a grown-up" requests | See the Seerr kid model below |
| **Manage menu** (#337–#349) | Parent-only | Never rendered in kid mode | Entries render only while `ParentalAccessCoordinator` is unlocked. Delete, empty trash and unmatch need a fresh PIN and confirmation every time |
| Chapters, scrub thumbnails, skip segments, end time (#117, #119, #120, #316) | Adopt | Yes | Fold into the Plinx timeline (see below) |
| Multi-version, editions, track memory, subtitle styling, ASS (#190, #303, #175, #373, #128) | Adopt | Yes | `swift-ass-renderer` license review |
| Sleep timer, default sleep timer (#206, #341) | Adopt | Yes | Offer as a parent "bedtime" setting |
| Night mode, dialogue boost (#358) | Adopt | Yes | Kid-friendly audio |
| Theme music (#229) | Adopt | Yes | Parent toggle |
| Autoplay and post-play (#159) | Adopt | Yes, every next item re-checked | Parent toggle; `PlaybackLauncherTests` blocks a queue whose next episode is over the ceiling |
| Favorites (#161) | Adopt | Yes, a filtered "My favorites" row | Writes allowed; harmless |
| Playlist management (#257) | Parent-only | Kids see filtered playlists only | Edits gated |
| Remove from Continue Watching (#336) | Adopt | Yes | Harmless account write |
| Subtitle search and auto-apply (#133, #376) | Parent-only | No | Writes to the server |
| Picture in Picture, background audio (#145, #367) | Parent setting, default off | Only if a parent enables it | — |
| 15-minute profile re-prompt (#419) | Through the parental gate, or disabled | Never offers adult profiles | — |
| Offline mode, downloads before sign-in (#186, #154) | Adopt one offline system | Only the active profile's downloads | Upstream offline (`Shared/Offline`, 4.3k lines) overlaps Plinx's offline access coordinator; keep one (see Shrink) |
| iPhone Duo, pinch zoom, auto-rotate, PiP (#258–#260, #251, #250) | Adopt | Yes | — |
| Home hero carousel, extras, person pages, folder tree, shared items (#365, #174, #121, #202, #328) | Adopt | Yes, filtered by the boundary | No extra seams needed once the boundary exists |
| tvOS system player style (#413) | Exclude | Plinx player only | Bypasses Plinx chrome and the timeline; its controls, menus, timeline and setting are deleted |
| Default playback speed (#334) | Exclude | — | Plinx removed speed control |
| About, licenses, privacy (#263) | Parent-only | No external links in kid UI | Reuse the license list for compliance |
| Screenshot demo mode (#272) | Evaluate | — | See the demo item under Shrink |
| Trakt, Simkl, external player, Sentry, macOS | Exclude | — | Delete on fork day (see below) |
| Live TV, Top Shelf | Later | Parent-approved channels; filtered cache | Phase 8 |

### Seerr kid model

What upstream does (from source at `0235d27`):

- **Authentication** is a cookie session. Plinx posts to `auth/plex` with a Plex
  token, `auth/local`, or `auth/jellyfin`; there's no API key. The cookie lives
  in `HTTPCookieStorage.shared`.
- **Request payloads** carry no user field, so a request is attributed to the
  signed-in Seerr user (inferred from source, not yet verified on a live
  server).
- **Permissions** are a bitmask (`SeerrPermissionService`); admin overrides
  everything.
- **Discover and search models** expose no certification, adult flag or rating.

Plinx model:

1. **One Seerr user per kid.** Plinx signs in to Seerr with the *active
   profile's* identity: the kid's Plex Home token or the kid's Jellyfin user. A
   request is therefore owned by the kid's Seerr user, not by the parent.
2. **Keep profiles separate.** Use a separate cookie storage per profile
   instead of `HTTPCookieStorage.shared`, and clear it on profile switch and
   sign-out.
3. **Show the Seerr user to parents.** Parent settings show the signed-in Seerr
   user and its permissions. Warn when that user can auto-approve, manage
   requests, or is an admin. Recommended setup: request permission only, so
   every request waits for a parent.
4. **Filter discovery and fail closed.** Fetch each title's certification from
   Seerr's detail endpoints (movie release-date certifications and TV content
   ratings, for the Seerr region). Upstream models don't decode these fields,
   so verify them against the deployed Seerr version. Cache by TMDB ID. Never
   show a title until its certification is known and allowed. Always drop
   TMDB-adult results. Expect one detail request per uncached discover item;
   prefetch and cache per page.
5. **No outside links.** Trailers and external links are hidden in kid UI.
6. **Approvals.** In v1, parents approve in Seerr itself, through a link from
   parent settings. Later, add in-app approvals using a separate parent Seerr
   session. Upstream's approve and decline screens
   (`SeerrManageRequestsViewModel`) were deleted with the other upstream
   Seerr screens; port them by hand from upstream Strimr when P8 starts.
7. **Fold Youtarr in.** Plinx's Youtarr request flow (about 4.5k lines in
   `App/Youtarr` and `Views/Youtarr`) is the same "kid asks, parent approves"
   pattern. Share one request-status model and UI between Seerr and Youtarr.

### Player timeline

After the fork, the Plinx raised-hump timeline *becomes* `PlayerTimelineView`.
Edit Strimr's file in place instead of shadowing it. Accept upstream's full
parameter list:

- chapters
- skip segments
- scrub preview
- end time
- the tvOS scrub interaction (`onCancel`, `swipesScrub`, `onIdleSwipe`)

Render chapters and skip segments as spans along the curve. The tabletop (Duo)
layout becomes another caller. The timeline section of the
[triage](strimr-contributions/15-upstream-main-migration-plan.md) lists the
details.

## Fork Day

1. Ship the current test build first.
2. `git remote add strimr-upstream https://github.com/wunax/strimr`, then
   `git subtree add --prefix=Strimr strimr-upstream <base> --squash`.
3. Delete, rather than gate:

   | Path | Lines |
   |---|---|
   | `Strimr-macOS` | 5,867 |
   | `StrimrTopShelf` | 508 |
   | `Shared/Trackers` | 2,082 |
   | `Shared/Features/LiveTV` (v1) and the Live TV services | 3,753 plus services |
   | `ExternalPlayerApps`, `ExternalPlaybackCallbackHandling`, `CustomExternalPlayerView` | — |
   | Sentry `ErrorReporter` and the `sentry-cocoa` package | — |
   | Strimr app entry points, `ContentView`, `MainTabView` (Plinx owns the shells) | — |
   | `fastlane`, Strimr CI workflows | — |
   | `Screenshots` | 6.4 MB of images |

4. Remove the tracker call sites in about 15 files (`SessionManager`,
   `PlayerViewModel`, `MediaQuickActions`, offline progress, settings, app
   entry points) instead of stubbing them. In a fork, deleting is cleaner than a
   no-op `TrackerCoordinator`.
5. Replace hard-coded `Strimr` product identity strings with the host-app
   identity. Keep Strimr attribution in licenses.
6. Point `project.yml` at `Strimr/`. Delete every `excludes` entry that existed
   only to shadow a type, and merge each Plinx replacement into the original
   file.
7. Remove the pairing machinery: see "Pairing machinery" under Shrink.
8. **Exit criteria:** iOS and tvOS build and pass tests; archive validation shows
   no Sentry, Trakt or Simkl strings and the privacy manifest is unchanged.

## Shrink Review

Measured on 2026-11-23. Line counts are from `wc -l`. Dead-code findings are
from token search, so confirm each with a build before deleting.

### What gets smaller

| Area | Today | After | How |
|---|---|---|---|
| Shadow replacements | ~2.2k Strimr lines excluded and replaced by ~5.7k Plinx lines; 27 type-name collisions | One implementation per type | Merge Plinx versions into the originals: timeline, player controls and buttons (both platforms), track selection, launcher, `MediaBackdropGradient`, `MediaRatingLabel`, sign-in, profile and server selection, settings downloads view |
| Safety plumbing | 6 `Safe*ViewModel` decorators (676) + `StrimrAdapter` (205) + filter seams + view-level filters | One `SafeMediaServices` plus a conformance test | See the safety boundary above |
| Unreachable Strimr screens | 22 compiled files (3,154 lines) with no outside reference (Strimr Home, Library, Search, Collection, Playlist, Seerr and tvOS equivalents) | Deleted | Reachable only through Strimr entry points Plinx excludes. Confirm with a build |
| Excluded upstream areas | — | ~12.2k lines not carried | macOS, Top Shelf, Trackers, Live TV (figures above) |
| Pairing machinery | `verify_strimr_integration_contract.sh` (147), Strimr keys in `release-dependencies.env`, `verify_release_dependency_state.sh` (44), `scripts/strimr/run_ipad_sim.sh` (159), CI clone steps in `build.yml` and `xcode-project.yml`, `docs_guard`/tooling assertions, `branch-pairing.md` (143), 16 contribution plans, `StrimrUpgradeSeamTests` (81) | Removed or archived | Docs move to "Maintaining the fork" |
| `ErrorReporter` | Sentry version excluded, no-op copy declared | Call sites removed | A fork doesn't need the indirection |
| `PlinxSettingsSanitizer` | Forces Strimr defaults at launch | Defaults set in the source | Edit `AppSettings` defaults directly |

### What moves out of the release binary

About 2.56k lines in 15 harness, fixture and screenshot files ship in the app
today. They're gated only at runtime by environment variables and launch
arguments, with no `#if DEBUG` anywhere in `PlinxApp`. Examples:

- `AppleTVBrowseFocusUITestHarness` (482)
- `AppleTVPresentationUITestHarness` (254)
- `DownloadUITestFixtures` (172)
- `LivePlexUITestBootstrap` (126)
- `SeasonDownloadUITestBootstrap` (110)
- `PlayerTimelineUITestHarness` (110)
- the Youtarr test bootstraps
- `ParentalGateUITestHarness` inside `PlinxContentView.swift`

Move them behind `#if DEBUG` or a UI-test-only source group. Keep the App
Review demo (`DemoFixtureBootstrap`, `DemoMediaServer`), which is a product
feature.

### Demo simplification

Plinx's demo runs a loopback HTTP server (`DemoMediaServer`) that mimics Plex.
After the fork, a demo provider can implement `MediaServices` in-process, as
upstream's DEBUG-only `DemoMediaService` does. That removes the HTTP server and
fixture routing while keeping the 127.0.0.1-only, no-external-host guarantee
trivially true. Evaluate this after the safety boundary lands, because the demo
must exercise that same boundary.

### Offline: keep one system

Upstream's offline mode (`Shared/Offline`: GRDB store, `OfflineCoordinator`,
`ProgressSynchronizer`, service decorators) overlaps Plinx's
`PlinxSessionAccessCoordinator`, `OfflineSessionStore` and offline Downloads
root. Keep upstream's store and progress sync. Keep Plinx's ownership scoping
and its launch rule: show loading while connecting, and show offline only on
failure or when the device has no network. That likely retires most of Plinx's
offline plumbing and downstream patch 08.

### Duplication and dead code

- **Duplicated card logic.** Done: `LibraryMediaCards` and `PlinxHomeCards`
  are deleted, and every card is `MediaItemCard` over `PlinxMediaCard`.
- **Two "see all" pages.** Done: `PlinxHubDetailView` has an Apple TV layout
  (the pushed-page band with Back and the row's title, a grid that fills the
  content edges, the first card focused, quick actions on a long press, and
  the loading, error and empty states), and both platforms route to it.
  Apple TV opens related rows' "see all" through
  `MainCoordinator.Route.hubDetail`, and its library Recommended rails now
  end with a See all card (PlinxUI's `PlinxSeeAllCard`) that pushes
  `PlinxHubDetailRoute` on the Library stack, as a row's title does on
  iPhone and iPad. `HubDetailView` is deleted; `HubDetailViewModel` stays.
  An Apple TV related row ends with the same `PlinxSeeAllCard`
  (`MediaCarousel` replaced its absorbed View All tile).
- **Overlapping settings screens.** Done: one Libraries page
  (`LibrariesSettingsView`) replaced `VisibleLibrariesView` and
  `LibraryViewsSettingsView`, one Playback and audio section replaced the
  Playback and Audio pages, and one `AccountsSettingsView` serves both
  platforms ([settings structure](../product/settings-structure.md)).
- **Near-identical upstream settings views.** The iOS and tvOS versions of
  `SettingsInterfaceView`, `SettingsPlaybackView`, `SettingsSubtitlesView` and
  `SettingsView` differ by under 10 lines each. Unify them.
- **Duplicate tests.** The `MathGate` XCTest and Swift Testing files duplicate
  each other; keep one.
- **Dead declarations.** `MockPlexServer` (a mock shipped in the production
  `PlinxCore` target) appears only in its own declaration.
  (`SpringyButtonStyle`, `TvHeroIdentityView`, `PlinxPlaceholderView` and
  `PlinxieLoadingView` are deleted.)
- **Unused package API.** 9 `PlinxCore` and 17 `PlinxUI` public types have no
  app reference. Delete them or make them internal.
- **Leftover directory.** `Packages/PlinxTestSupport` contains only an empty
  `Sources` folder.

### Later: module boundaries

Once the first feature reviews are done, move `Strimr/Shared` into a local
Swift package with targets for models, providers, safety, and features, using
`package` access instead of `public`. The app target then depends only on the
safety target's services, so unfiltered content is unreachable by construction,
not just by convention. Do this after cherry-picking from upstream has stopped
paying off, because it changes every path.

## Phases

The durations are estimates, not commitments.

| Phase | Scope | Exit criteria | Estimate | Status (2026-11-25) |
|---|---|---|---|---|
| P0 | Decisions D1–D10 | Recorded in this document | days | Done; D10 changed (see Status) |
| P1 | Fork day | Builds and tests pass on both platforms; no collection strings in the archive | 2–4 days | Done on the branch; both platforms build, the iOS tests pass and the tvOS tests pass on a simulator; archive checks pending |
| P2 | Safety boundary, rating normalization, Seerr protocol, launcher coverage | Conformance test passes; live parity tests pass on Plex | 1–2 weeks | Done, Seerr protocol included; parity runs pending |
| P3 | Merge shadows into originals: timeline, player chrome, detail actions, tvOS focus | No same-name overrides left; UI and focus tests pass | 1–2 weeks | Done on the branch; iPhone and iPad UI tests pass; tvOS focus tests pass on a simulator |
| P4 | Jellyfin onboarding and accounts | Kid flow works end to end on a Jellyfin server; live parity tests on Jellyfin | ~1 week | Onboarding and accounts in place; Jellyfin verification open |
| P5 | Seerr kid flow | Requests attributed to the kid's Seerr user; uncertified titles never shown | 1–2 weeks | Per-profile session, boundary, navigation split, parent settings, kid Discover, unified search and per-profile gating built; live verification open (`SeerrLiveTests`, owner-run). Seerr is on for kids in every build from 2026-11-29 (`seerrKidRequestsInRelease`), each kid only with a working link of their own |
| P6 | Parent tools: Manage, settings consolidation | No Manage entry in kid mode (UI test); destructive actions need a PIN | ~1 week | Built: settings structure steps 1 to 7 landed (sections, shells, merges, confirmations, fresh-PIN rule, Manage in Settings on every platform); iPhone and iPad UI tests pass; Apple TV Remote tests pass on a tvOS simulator |
| P7 | Shrink pass | Items above closed or ticketed | ~1 week, then ongoing | Partly; see Status |
| P8 | Live TV allowlist, filtered Top Shelf, in-app approvals | Separate privacy and safety review | Later | Later |

## Maintaining The Fork

As built, the remote is named `upstream`, changes are ported by hand, and each
review is recorded in [upstream Strimr provenance](upstream-strimr.md) rather
than `Strimr/UPSTREAM.md`.

- **Monthly feature review.** Run `git fetch strimr-upstream` and triage new
  commits into adopt, port, gate or reject, as in the
  [triage appendix](strimr-contributions/15-upstream-main-migration-plan.md).
  Port with `git cherry-pick -x -X subtree=Strimr` while paths still match;
  otherwise reimplement. Record the review date in `Strimr/UPSTREAM.md`.
- **Contribute back when it's cheap.** Send generic bug fixes upstream when
  that's easy, but nothing depends on upstream accepting them.
- **GPL-3.0.** Strimr is GPL-3.0, so the Plinx repository is now the
  corresponding source for every build. Keep `Strimr/LICENSE` and the
  notices. Update `docs/release/open-source-compliance.md`.
- **Keep the old fork available.** Archive `bballdavis/strimr` read-only and tag
  every Strimr commit that a shipped Plinx build used. Do not delete it: those
  commits are the corresponding source for past releases.
- **Update the rules in the fork-day change.** Replace the Strimr routing and
  upgrade-inventory rules in `AGENTS.md` with fork rules. Rewrite
  `docs/architecture/strimr-integration.md`. Retire
  `docs/development/branch-pairing.md`. Update `setup.md`, `ci.md`,
  `testing.md`, and the dependency loader.

## Acceptance Gates

These carry over from the July audit, extended to the new providers:

1. **Fail-closed filtering.** Applies to every provider (Plex, Jellyfin, Seerr)
   on iOS and tvOS, proven by the conformance test and live parity tests.
2. **No collection code.** The archive contains no Sentry, Trakt or Simkl code
   or strings, and the privacy manifest declares no collection.
3. **No external links or social actions in kid UI.** This covers trailers,
   Seerr links and SharePlay initiation.
4. **Parent-only tools stay gated.** The Manage menu, server writes and settings
   are reachable only through the parental gate.
5. **OS minimums.** iOS, iPadOS and tvOS 18, per D1.
