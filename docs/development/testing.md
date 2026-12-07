# Testing

Use this file as the canonical test index for Plinx.

## Test Layers

Plinx uses four main test layers:

1. Logic tests for pure functions and domain behavior
2. Snapshot tests for reusable UI components
3. App unit tests for app-specific integration behavior
4. UI and live tests for user-path and real-data verification

## Core Commands

### Signed simulator builds

Leave `CODE_SIGNING_ALLOWED=NO` out of every command that tests or launches
the app. Xcode then signs the simulator build to run locally: an ad hoc
signature that needs no certificate or Apple account, and that carries the
app's entitlements. An unsigned build has no entitlements, so the Keychain
refuses it (`errSecMissingEntitlement`, -34018): no sign-in can be kept, and
Explore the Demo Library goes back to the welcome screen with "The sample
library couldn't start". `xcodebuild test` installs the app it built on its
simulator, so an unsigned test run leaves that app on the simulator until a
signed build replaces it. Turn signing off only for a compile check that never
runs ([setup](setup.md)).

Before handing a simulator over for review, `codesign -dv <app>` prints
`flags=0x2(adhoc)` for a signed build and `adhoc,linker-signed` for an
unsigned one.

### PlinxCore package tests

```bash
source scripts/build_environment.sh
swift test \
  --package-path Packages/PlinxCore \
  --scratch-path "$PLINX_SWIFTPM_SCRATCH_ROOT/PlinxCore"
```

### PlinxUI package tests

```bash
source scripts/build_environment.sh
swift test \
  --package-path Packages/PlinxUI \
  --scratch-path "$PLINX_SWIFTPM_SCRATCH_ROOT/PlinxUI"
```

### App unit tests

```bash
source scripts/build_environment.sh
cd PlinxApp
xcodebuild test \
  -project Plinx.xcodeproj \
  -scheme Plinx-iOS \
  -destination "platform=iOS Simulator,name=iPhone 16,OS=26.5" \
  -derivedDataPath "$PLINX_XCODE_DERIVED_DATA_PATH" \
  -only-testing:Plinx-iOS-UnitTests/SeasonDownloadSelectionTests \
  -only-testing:Plinx-iOS-UnitTests
```

The home-screen and content-safety regression gate is deterministic and does
not require live Plex credentials. It covers the safety boundary every provider
goes through and the row projection on top of it, including rated YouTube
content, parental rating ceilings, the global unrated toggle, the Other
Videos landscape row, and the My Favorites row (`HomeFavoritesStoreTests`:
blocked titles, hidden libraries, and favorites loaded under an earlier
policy):

```bash
source scripts/build_environment.sh
cd PlinxApp
xcodebuild test \
  -project Plinx.xcodeproj \
  -scheme Plinx-iOS \
  -destination "platform=iOS Simulator,name=iPhone 17,OS=26.5" \
  -derivedDataPath "$PLINX_XCODE_DERIVED_DATA_PATH" \
  -only-testing:Plinx-iOS-UnitTests/HomeRecentlyAddedProjectionTests \
  -only-testing:Plinx-iOS-UnitTests/HomeFavoritesStoreTests \
  -only-testing:Plinx-iOS-UnitTests/SafeMediaServicesTests
```

### Player timeline regression checks

`PlayerTimelineTests` is shared by the iOS and tvOS app unit targets. It covers
timeline geometry, invalid values, endpoint touch targets, drag offsets, and
editing-session lifecycle, and the hump's rise: raised while playing or
scrubbing, flat while paused (no hump span, the curve a straight line at rise
0, half height at 0.5), with the played span ending at the dot either way.
`PlayerTimelineUITests` runs the production view in
the deterministic `playerTimeline` screen (`--ui-testing` and
`PLINX_UI_TEST_SCREEN=playerTimeline`) on both platforms. Touch tests reject
track/handle taps and drag through both endpoints; TV tests verify directional
steps, commitment, and focus navigation. Both platforms pin the hump's two
shapes by scanning the pixels above the dot: raised while playing, flat while
paused, raised again after Play (`timeline.fixture.playPause`;
`PLINX_TIMELINE_PAUSED=1` starts paused, and the full-overlay fixture starts
paused unless it is `0`), in the isolated timeline and in the full player
controls. Screenshots are attached to results.

After regenerating the project, use an installed simulator destination:

```bash
source scripts/build_environment.sh
xcodebuild test -project PlinxApp/Plinx.xcodeproj -scheme Plinx-iOS \
  -destination 'platform=iOS Simulator,name=Plinx iPhone 17 Pro (26.5)' \
  -derivedDataPath "$PLINX_XCODE_DERIVED_DATA_PATH" \
  -only-testing:Plinx-iOS-UnitTests/PlayerTimelineTests \
  -only-testing:Plinx-iOS-UITests/PlayerTimelineUITests

xcodebuild test -project PlinxApp/Plinx.xcodeproj -scheme Plinx-tvOS \
  -destination 'platform=tvOS Simulator,name=Apple TV 4K (3rd generation)' \
  -derivedDataPath "$PLINX_XCODE_DERIVED_DATA_PATH" \
  -only-testing:Plinx-tvOS-UnitTests/PlayerTimelineTests \
  -only-testing:Plinx-tvOS-UITests/PlayerTimelineUITests
```

Also verify iPhone landscape, iPad, VoiceOver, Reduce Motion, bright/dark
video backgrounds, and real streamed/downloaded playback before release.
Seek to zero and duration while playing and paused and confirm normal
completion/next-item behavior. The fixture validates UI callbacks, not an
engine's asynchronous seek or completion behavior.

### Content-safety boundary

`SafeMediaServicesTests` is the conformance test for the boundary in
`PlinxApp/Core/Safety`. A fake provider returns an allowed title and a blocked
one from every content call and from its offline caches; the test fails if
the blocked title ever leaves `SafeMediaServices`. It also parses the provider
protocols in `PlinxApp/Core/Services/Protocols`, the offline cache protocols
(`OfflineHomeCacheReading`, `OfflineDetailCacheReading`) and
`AccountPreferencesService`, and fails when a requirement is missing from
`SafeMediaServices.reviewedRequirements`. It parses the services
`MediaServices` stores as well, and fails when one is declared as a protocol
that the table does not review. Run it, plus `PlinxCore` tests, whenever you
change a provider protocol, a provider, `MediaServices`, `ContentSafetyGate`,
or rating normalization.

Tightening the policy applies at once. In `SafeMediaServicesTests`,
`test_tighterPolicyAppliesToLaterPagesOfListingsGatheredUnderTheOldOne`
pages every listing past its first page under a permissive policy, lowers it
to G and TV-Y without unrated titles, and checks that a later page holds no
title only the old policy allowed and is indexed and counted in the stricter
listing. `test_tighterPolicyAppliesToTheOfflineCaches` does the same for the
cached home and detail page, and
`test_homeRowsLoadedUnderAPermissivePolicyAreHiddenWhenItTightens` checks,
through the sample library, that `HomeViewModel.rows` drops rows loaded under
the permissive policy without a reload.

The server Manage menu is parent-only. In `SafeMediaServicesTests`,
`test_everyParentOnlyRequirementIsRefusedWhileLockedAndAnsweredOnceUnlocked`
calls every `gated` requirement through `MediaServices`, against a provider
and a management service that answer as an administrator's server would. With
the gate locked, each request is refused or answers empty or false, and none
reaches the provider. Once a parent unlocks the gate, each one reaches it.
`test_everyGatedRequirementHasAParentOnlyProbe` fails when a `gated`
requirement has no probe. `test_manageMenuIsEmptyAndRefusedWhileLocked`
checks that, with the gate locked, the card and detail menus get no Manage
entry on a server the account administers, and that delete, unmatch and
refresh do nothing. The UI test
`LaunchSmokeUITests/test_kidModeOffersNoManageMenu` opens the sample library
(`PLINX_UI_TEST_MODE=demo`) and checks that neither a card's quick actions nor
the detail page's More menu offers Manage, any of its actions, or the library
actions (Scan, Refresh All Metadata, Analyze Library, Empty Trash). Run both
when you change the Manage menu, `MediaQuickActions`, or the parental gate.

Delete, Unmatch and Empty Trash also need a fresh parent PIN, checked below
the views. `ParentPINApprovalTests` covers `ParentPINApprover`: only the right
PIN, typed while the gate is unlocked, mints an approval; an approval is
single-use, bound to its action and target, honored only by the approver that
minted it, and expires after 60 seconds; a wrong PIN counts toward the gate's
shared lockout; no PIN, an unreadable Keychain, a lockout or a locked gate
refuse; the math challenge never approves. `MediaQuickActionsTests` checks
that Delete and Unmatch without a valid approval (none, another action,
another title, a spent one, or quick actions with no approver) return
`.cancelled` and never reach the server, and run once with one.
`LibraryManageActionsTests` checks that Empty Trash needs an approval and
Scan, Refresh and Analyze do not, and `MediaDeletionViewModelTests` that a
deletion without one keeps the confirmation. `test_manageMenuIsEmptyAndRefusedWhileLocked`
also hands the locked quick actions a valid approval, which still runs
nothing.

Settings > Manage reads server rights through the same boundary.
`test_manageListsNoServerWhileLocked` checks that it lists no server, even one
the account administers, while the gate is locked, and lists it once a parent
unlocks. `test_manageTitleSearchStaysBehindThePolicyAndHiddenLibraries` checks
that Find a Title returns only titles the policy allows and drops results from
libraries the profile hides. `ParentManageViewModelTests` covers the list
itself: only servers whose account may manage libraries or delete media, an
unreachable server listed but disabled, the Switch profile hint only when the
account owns a connected server the active profile cannot manage, and the PIN
banner when no PIN is set. `ManageUITests` (iPhone and iPad) and
`ManageTVUITests` (Apple TV) drive the pages on the sample library; see
[UI testing](ui-testing.md).

Both locks read `ContentSafetyGate.isParentUnlocked`, which
`ContentSafetyBoundary` keeps equal to the parental gate.
`ContentSafetyBoundaryTests` (in `ParentalAccessCoordinatorTests.swift`)
drives the coordinator with no view in between. It checks that an unlock
reaches the gate, that a lock clears it at once and denies server rights,
that swapping to the sample library's locked coordinator relocks it, and
that leaving the foreground relocks it. `ParentalSceneLockTests` in the same
file covers the relock on leaving the foreground and its bounded wait while
a Plex sign-in is in progress. Run them when you change the parental gate,
what relocks it, or `ContentSafetyBoundary`.

`ContentRatingNormalizerTests` (in `PlinxCore`) covers how ratings are parsed:
US movie and TV ratings in any case, prefixes such as `US-` and `Rated `, TV
content descriptors, trailing notes (including ratings written with spaces,
such as `PG 13 (US)`), adult-only ratings including age certificates above 18
(`KR-19`, `R21`, `21+`, `18A`) and their rejection when unrated content is
allowed, and the fallback to unrated for anything else.
`ContentSafetyGatePolicyTests` checks the same rules through
`ContentSafetyGate(policy:)`, the one way to judge titles against an explicit
policy: unrated, adult-only and over-the-ceiling titles, unrated episodes
judged against their series (and blocked when the series is unknown), hub
filtering, and the playlist Play and Shuffle selection.

Seerr titles go through the same table. `SafeMediaServicesTests` parses
`SeerrCatalogService` with the provider protocols and the services
`SeerrServices` stores (`test_everySeerrServiceIsReviewed`), and runs a probe
for every filtered Seerr requirement against `FakeSeerrCatalog`, whose titles
are named after what the boundary must do with them: an allowed PG movie and
TV-Y show next to titles over the ceiling, with only `NR`, certified only
abroad, adult-flagged, NC-17, a show with no US rating, a movie whose US
certifications are PG and R, and one whose lookup fails. The `ask(_:)` probe
returns what reached the fake server. The `test_seerr…` tests cover the rule
itself: uncertified titles stay hidden when unrated content is allowed, the
adult flag hides a title whatever its rating, a movie is judged on its
strictest US certification, a failed lookup hides the title and is retried
after 30 seconds, a policy change re-judges cached certifications without a
lookup, stale certifications are looked up again, a request is judged on a
certification no older than a day and a blocked one never reaches the server,
a label policy hides every Seerr title, only the signed-in user's own
requests are listed, and the kid request encodes only
`mediaId`, `mediaType`, `is4k` (false) and `seasons`.
`SeerrCatalogRepositoryTests` decodes Seerr's movie `release_dates` and show
`content_ratings` (US only, every release type), the request bodies and the
own-requests query through `HTTPStub`, and `SeerrCertificationStoreTests`
covers the cache. Run them when you change anything under Seerr's models,
repositories or `Core/Safety`.

Seerr sign-in is per profile. `SeerrProfileSessionTests` serves a Seerr
server through `HTTPStub.install(in:)` and checks that each session keeps its
cookies to itself (never `HTTPCookieStorage.shared`), that a kid signs in with
their own Plex Home token or through Quick Connect approved by their own
Jellyfin account, that a refused identity falls back to the parent's local
user and a network failure doesn't, that old Seerr and profiles without an
identity never sign in, that Admin blocks outright and auto-approve blocks
until a parent allows it for that user, that requests carry no `userId` and
the request list asks for the signed-in user's own, and that ending or
switching a session logs it out and leaves held services sending nothing.
`SeerrIdentityTests` covers `SeerrIdentityResolver`: the account owner, a
Home admin, and a kid with no Home token of their own (or one equal to the
account token) get no Seerr identity.

Seerr's parent settings and feature flag are covered by
`SeerrParentSettingsTests`: `PlinxFeatureFlags.seerrKidRequests` is on in
Release and Debug now that `seerrKidRequestsInRelease` is `true`, Release
lists the Seerr settings, and no build shows the preview switch; Seerr routes and `SeerrKidAccess` follow it; a parent's
address is normalized and a public `http` address refused; changing or
removing the Seerr server logs the active session out and forgets the local
users, allowances and the old server's certifications, while the same server
written differently keeps them; public settings map to the right notices
(the owner's setup, Seerr 3.5.2 on Plex with image caching and password
sign-in off, gives exactly those two) and every notice has parent copy; and
`SeerrSettingsModel` against an `HTTPStub` Seerr shows each profile's Seerr
user (linked, blocked by auto-approve, the owner blocked outright, no
identity, a local user while password sign-in is off), signs in only
profiles with a usable sign-in, logs every check out, never touches the
active session, and applies and withdraws Allow anyway (never for an
administrator). `SeerrParentSettingsTests` also checks that kid access is
decided per profile, on that profile's own link; `SettingsManagerPlaybackTests`
that an earlier build's Seerr tab setting is ignored and dropped on the next
save (the sanitizer has no Seerr switch); and `SettingsSectionTests` that
every build lists Seerr in Requests.

The Discover tab pushes typed routes. `MainCoordinatorTests` checks that
Youtarr pages (`DiscoverRoute.youtarrChannel`, `.asks`) go on Discover's own
stack and only while Discover is on screen, that a library title opened from
Discover stays on that stack, that Seerr routes are refused while Seerr's kid
flow is off, and that `resetAllToRoot()` pops Discover. `AppSettingsTests`
checks that a saved upstream `discover` startup screen opens Home.

The kid side of Seerr in Discover is covered by `KidDiscoverTests`
(`PlinxApp/UnitTests/`): the shared `KidRequestStatus` mapping for Seerr
(available titles are Ready only when the profile's own filtered library has
them, otherwise hidden) and Youtarr (cancelled is hidden), the Youtarr card
states, `SeerrKidTitleState` (Watch, Ask, Asked by the child or by someone
else, On its way, the request limit, no request permission), the Seerr card
model (title, year, rating chip, state, a title tile without image caching)
and the proxy-only artwork loader; and `DiscoverSeerr` over the real
`SafeSeerrCatalogService`: only allowed titles reach Discover (R, NR-only and
adult-flagged titles never do), a row shows under All only with four titles,
an available title shows Watch only once the library lookup finds it, asking
records the child's own request and Never mind cancels it, a blocked title is
never asked for, and a user without request permission sees titles without
Ask. `SeerrLegacyCookieCleanupTests` (same file) checks that the configured
host's leftover `connect.sid` is deleted from the cookie jar once per install
and nothing else is.

Unified search is covered by `UnifiedSearchTests` (`PlinxApp/UnitTests/`):
`UnifiedSearchSections` keeps a Seerr title out of Ask a grown-up when a
Watch now result has its kind and TMDB ID (a Plex edition still counts, a show
and a movie sharing an ID don't) and shows only titles a child may ask about;
`DiscoverSeerr.search(_:)` hands out only titles that pass the real
`SafeSeerrCatalogService` and sends nothing without a session; `SearchSources`
searches Seerr only while the kid flow is on; and `YoutarrVideoSearch` reads
videos (never channels) with the query and drops videos above the family's
ratings. `MainCoordinatorTests` checks that a Seerr title opened from Search
goes on Search's own stack, that no other Discover page does, and that it is
refused while the kid flow is off.

Jellyfin titles carry two ratings. `JellyfinMappingTests` covers how
`JellyfinContentRating` picks the stricter of `OfficialRating` and
`CustomRating`, and that every Jellyfin `Fields` list asks for `CustomRating`.
`SafeMediaServicesTests.test_jellyfinCustomRatingAboveTheCeilingIsBlocked`
checks at the gate that a custom rating above the ceiling blocks a title whose
official rating is under it, and that a custom rating never loosens one.

Seasons and episodes are judged against their series. In
`SafeMediaServicesTests`,
`test_unratedEpisodesOfABlockedSeriesStayBlockedWhenUnratedContentIsAllowed`
gives the fake provider unrated and rated episodes and seasons (Plex and
Jellyfin shapes) of a TV-MA series, a TV-Y series, a series the provider
cannot find, and a lookup that answers with a movie. With unrated content
allowed, it checks every path that returns them (watching rows, search, hub
pages, season pages, favorites, playlist entries, season downloads, queues,
direct lookups) and that each series is looked up once.
`test_anUnratedEpisodeTakesItsSeriesRating`,
`test_aSeriesListedWithItsEpisodesIsNotLookedUp`, and
`test_learnedSeriesRatingsAreKeptForOfflineChecks` cover the inherited
rating, the lookups a listing makes unnecessary, and the on-device
`SeriesRatingStore` that judges downloads offline.
`test_containersAreListedWithoutTheServerArtworkOfTheirEntries` checks that
collections and playlists leave the boundary without the server composite
and counts. Run them when you change `ContentSafetyGate`, a wrapper in
`SafeContentServices`, or how a provider maps series, seasons, episodes or
containers.

`PlaybackLauncherTests` covers `PlaybackLauncher`, the final check before the
player opens. Its fake services let every title through the boundary, so each
refusal comes from the launcher: a title the fresh lookup finds over the
ceiling, a queue whose next episode is over the launcher's gate (the kid
ceiling, or a stricter `ContentSafetyGate(policy:)` a caller passes), unrated
episodes of a blocked or unknown series (an unrated episode of an allowed
series plays), a playlist with a blocked entry (the starting entry,
one re-rated since the list loaded, or a later one), and a cancelled launch
(by the caller or by its task), none of which presents the player. Offline, a
stub `OfflinePlaybackSource` hands the launcher downloads it must refuse: one
of another profile or with no owner, one whose pinned server metadata or a
stricter launcher gate blocks it, and one that is unfinished or from another
server.
Allowed controls on the same fixtures fail if the launcher refuses everything,
so no refusal passes for that reason alone. Run it when you change
the launcher, `PlaybackQueue`, `DownloadAccessPolicy`, or a playback entry
point.

`DownloadOwnershipMigrationTests` covers the one-time move of the per-profile
records that earlier versions kept in `plinx.downloadOwnership.v1` onto each
download's owner, and checks that a download with no record stays unowned.
It also drives `LegacyDownloadIndex.migrate` with a temporary `index.json` and
a test offline database: an entry's `accessScope` becomes its owner, an empty
server or profile, another server, or a stray `ownerID` never does, and a
damaged entry is dropped on its own and defers the ownership import. The
offline resume points that index kept move into the owner's offline progress
once, never over more recent progress.

`MultiServerMigrationTests` checks that the libraries hidden before the update
stay hidden for every profile: a second Plex Home user that appears after the
update, an account whose token was revoked, a Jellyfin server without a token,
and a list whose server is only known from the first Plex server list.
`ProfileSettingsTests` covers the family's library settings themselves, and
`SettingsManagerPlaybackTests` checks them through `PlinxLibraryVisibility`.
It also checks that a library load for one profile, which lists only the
libraries that profile can see, never removes a library another profile or
the family hid.

Changes to `PlinxApp/Core` or `PlinxApp/Platform` are ordinary Plinx changes:
build both app targets and run the unit tests for the touched area. There is
no separate integration contract. The live parity tests below cover real
server content.

`PlinxApp/CoreTests` holds upstream's tests for the absorbed code. They are
compiled into the `Plinx-iOS-UnitTests` target, so they run with the app unit
tests above and in CI. Keep them passing when you change `PlinxApp/Core` or
`PlinxApp/Platform`. When a Plinx change alters upstream behavior on purpose,
update the upstream test in place rather than skipping it.

### Compiling and running

Compiling needs no simulator runtime. Build the app targets and their test
bundles for a generic destination (`generic/platform=iOS Simulator` or
`generic/platform=tvOS Simulator`, with `ARCHS=arm64`); see
[setup](setup.md#compile-without-a-simulator-runtime). Running unit tests, UI
tests, or the app needs an installed simulator runtime and a concrete device
destination, as in the commands above.

On Apple TV, run the whole scheme, unit and UI tests, on one tvOS simulator
(an Apple TV 4K with tvOS 27.2 runs it here; the live parity tests and
`AppleTVRemoteWalkUITests` skip without credentials or a script):

```bash
xcodebuild test -project PlinxApp/Plinx.xcodeproj -scheme Plinx-tvOS \
  -destination 'platform=tvOS Simulator,name=Apple TV 4K (3rd generation)'
```

Add `-only-testing:Plinx-tvOS-UITests/<Class>` for one class, and run one
`xcodebuild` at a time.

Besides the shell's routes, the Apple TV UI tests pin what the Remote review
pass found: the focused profile card and PIN key draw larger than their
unfocused twins (the focus surface shows), an empty My asks focuses its Back
button and Menu returns to Discover
(`test_seerrMyAsks_emptyFocusesBack_andMenuReturnsToDiscover`), Menu in the
Settings sidebar leaves the focus on the shell's tab, and Menu on Empty
Trash's PIN pad returns the focus to the Empty Trash row, whose pad has a
single Confirm (`ManageTVUITests`).

UI-test and screenshot launch hooks work only in Debug builds; see
[UI testing](ui-testing.md#debug-builds-only).

### Tooling contracts

```bash
bash scripts/tests/test_tooling_contracts.sh
```

It checks the test runners, credential loading, simulator runner preflight,
and the corresponding-source bundle (`scripts/build_compliance_bundle.sh`) in
throwaway fixtures. Run it after changing any of those scripts.

### Snapshot tests

```bash
./scripts/ui_tests.sh --snapshots
```

The PlinxUI snapshot suites compare only on a 3x iPhone simulator and skip on
a 2x one; `swift test` on macOS compiles them out. See
[UI testing](ui-testing.md#device-coverage).

### Live UI smoke

```bash
./scripts/ui_tests.sh --live
```

The Discover tab's Youtarr videos have a required synthetic HTTP integration
gate:

```bash
./scripts/tests/youtarr_synthetic_ui_tests.sh
```

The runner mounts Youtarr's real external API router over the canonical
sanitized dataset; it does not start the full Youtarr app or a database. Plinx
uses its production HTTP client and UI to verify authentication, query and
response compatibility, safety filtering, artwork, details, request writes
(after which the open Video Details reads Waiting for a grown-up, not Ask),
request lifecycles, cancellation, and explicit empty/error states. The script
refuses to run unless `../Youtarr` is at its pinned commit; to run
`YoutarrExploreOfflineUITests` against another checkout, start the contract
server by hand (`YOUTARR_CONTRACT_PORT=39087 node
../Youtarr/scripts/external-api-contract-server.js`) and run the class with
`-only-testing`.

`YoutarrRequestTests` covers how Youtarr's answer to a request moves a video:
on a channel's page and in Discover (`YoutarrExploreViewModel`), a new request
reads requested (pending unless the answer says more), a duplicate reads the
status its answer carries, or Asked when it carries none (Youtarr's own sample
sends `"request": null`), an already downloaded video reads downloaded, and an
unknown answer or a request Youtarr marks failed can be retried.
`YoutarrContractFixtureTests` maps each of the contract's request answers to
its video state. In Discover the requested video leaves the
catalog but keeps its state, so Video Details' own copy of the video never
offers Ask again and a second tap sends nothing; a refresh keeps that state only
for a video the catalog no longer lists.

The unit-test bundle also contains Youtarr's canonical sanitized external API
fixture. Before changing the client contract, verify that the vendored fixture
matches the pinned producer revision:

```bash
./scripts/verify_youtarr_contract_fixture.sh --check
```

The focused tests also cover the 40-video initial catalog request, independent
catalog/channel failures, tail-triggered pagination, and long-press actions.
`OfflinePlaybackTests` covers download access: only the active profile's
owned downloads that the content policy allows are playable, and downloads
with no owner are refused. `OfflineEpisodeChainingTests` covers offline
next-episode chaining, which uses the same `DownloadAccessPolicy` decision: an
episode of another profile, without an owner, or whose stored or pinned
metadata fails the gate never plays next. `DownloadIntegrityTests` covers
`DownloadIntegrityValidator` and the reason a failed download row shows, the
20 percent space-savings rule
(`DownloadSpaceSavingsPolicy`), and the mapping of the old Plinx
download-quality setting to a quality preset.

Download-queue changes require a live Plex pass before release because CI does
not provision Plex Media Server. Run one direct-play-compatible title and one
forced-transcode title at a reduced preset. For each, verify the
preparing/downloading transitions, final offline playback, relaunch
recovery during preparation, profile-switch isolation, explicit deletion, and
server queue cleanup. Repeat the original preset to confirm no bitrate or
resolution cap is sent.

```bash
source scripts/build_environment.sh
cd PlinxApp
xcodebuild test \
  -project Plinx.xcodeproj \
  -scheme Plinx-iOS \
  -destination "platform=iOS Simulator,name=iPhone 17,OS=26.5" \
  -derivedDataPath "$PLINX_XCODE_DERIVED_DATA_PATH" \
  -only-testing:Plinx-iOS-UnitTests/YoutarrContractFixtureTests \
  -only-testing:Plinx-iOS-UnitTests/YoutarrFoundationTests \
  -only-testing:Plinx-iOS-UnitTests/YoutarrExploreTests \
  -only-testing:Plinx-iOS-UnitTests/YoutarrRequestTests \
  -only-testing:Plinx-iOS-UITests/SeasonDownloadOfflineUITests
```

### Live parity checks

```bash
./scripts/live_library_parity_tests.sh
```

### Release archive validation

```bash
./scripts/tests/validate_testflight_archive.sh ./build/Plinx.xcarchive
```

## What Lives Where

### `Packages/PlinxCore/Tests/`

Pure logic tests for safety-critical and domain behavior:

- `SafetyInterceptor`
- `SafetyPolicy`
- `MathGate`
- `PlinxRating`
- `ContentRatingNormalizer`

### `Packages/PlinxUI/Tests/`

Component and layout verification:

- logic and layout tests: token values (`Tokens/TokenTests`), glass fallbacks,
  card focus geometry, the focus styles, the Apple TV row surface and the video
  scrims (`Surfaces/SurfaceTests`), button behavior, including the card press
  that only dims under Reduce Motion (`Surfaces/ButtonStyleTests`), and card
  and state rules, including what a card's progress capsule says it measures,
  and the page header's insets, spacing and row height
  (`Logic/PageHeader_LogicTests`), the See all card's artwork size for
  each card shape and its face drawn at exactly that size
  (`Logic/SeeAllCard_LogicTests`), and the card placeholder's bar for each
  label line the loaded card draws (`Logic/CardPlaceholder_LogicTests`)
- snapshot tests, one suite per shared piece: the media card as the app draws
  it (`MovieCard_`, `TVCard_`, `ClipCard_`, `ContinueWatching_`,
  `SectionRow_`, `CardFocus_`, `CardPlaceholder_`), `PlinxStateView`
  (`StateView_`), each glass role (`GlassRole_`), each button role resting,
  pressed and disabled (`ButtonRole_`), and the loading indicator, the touch
  lock and determinate progress across three device sizes
  (`SnapshotHarnessTests`)

Every snapshot reference is 3x: run the suites on a 3x iPhone simulator. They
skip on a 2x simulator such as an iPad. See `docs/development/ui-testing.md`
for structure and device coverage.

The snapshot suites use Point-Free's swift-snapshot-testing, the one remote
package of `Packages/PlinxUI/Package.swift`. It is pinned to exactly 1.19.7
(`exact:`), like every remote Swift package (`AGENTS.md`). It builds only into
the `PlinxUITests` test target, never into the app, so it has no entry in the
in-app license list (`OpenSourceLicense`); its own dependencies
(swift-custom-dump, swift-syntax) resolve from its manifest, and the app's
`Package.resolved` records them. `OpenSourceLicenseTests` checks that the
local package manifests pin every remote package with `exact:` or
`revision:`, reading each `.package(url: ...)` declaration whole, however it is
wrapped; `scripts/build_compliance_bundle.sh` checks `project.yml`.

### `PlinxApp/UnitTests/`

App integration logic such as:

- settings behavior, including the Settings section order, identifiers and
  per-platform visibility, and which devices get the iPad sidebar
  (`SettingsSectionTests`, which also checks that every build lists Seerr in
  Requests), and that theme music never plays louder
  than the volume cap (`PlaybackVolumePolicyTests`)
- home/library grouping
- canonical library-catalog loading and complete movie/TV/Other Videos row projection
- Other Videos recommendation rows and which rows offer "see all"
  (`LibraryDiscoveryProjectionTests`), and the Recommended tab's single load
  pipeline (trigger gating, and a superseded pass that answers last being
  dropped) and the Recommended Rows list in Settings
  (`PlinxLibraryRecommendedModelTests`), and the move of those row settings
  from plain library ids to stable keys (`LibrariesSettingsMigrationTests`)
- the Home library settings' plain library ids gaining stable keys while the
  plain id stays for another profile's same-id library
  (`HomeLibrarySettingKeysTests`)
- layout policies, including the one-row library header and its tab buttons
  stepping down to show the whole title (`LibraryHeaderLayoutPolicyTests`)
- the sample library's YouTube-shaped Learning Videos, its Plinx rows through
  the production loader, and "see all" pages of rows Plinx assembled, under
  the current policy (`DemoFixtureTests`)
- the content-safety boundary (`SafeMediaServicesTests`) and content rules
- the final playback check (`PlaybackLauncherTests`)
- navigation coordination
- offline playback decisions
- parental authorization, download ownership and its migration, safe
  playlists, and playback-volume application
- Jellyfin server search availability on iPhone and iPad
  (`JellyfinServerDiscoveryAvailabilityTests`; see "Entitlements" in
  `docs/development/setup.md`)
- the tab the shell shows, including Downloads whatever tab is stored while
  the offline Downloads root shows (`HeaderFocusOrderTests`), and the tab the
  child was on before the connection dropped coming back when a server is
  reachable again (`KidsMainTabPickerTests`, `OfflineRootTabMemory`)
- when the session root repeats work after a locked or offline launch, and
  when Apple TV shows the connection recovery card
  (`PlinxSessionRecoveryTests`)
- the launch loading screen (`PlinxLaunchHoldTests`, with a clock the test
  advances): a server answering in time goes to Home with no offline screen
  in between; a server that never answers keeps the loading screen until the
  five-second grace period; no network at all, a failed update or no server
  left to try ends it at once; a server that failed while the device has a
  network waits for the grace period; account setup and the profile picker
  show at once; a connection lost after launch never brings it back
- the Downloads poster on the shared card: the downloaded badge on kept
  downloads, and a capsule for every transfer the server prepares or
  downloads (an empty track before a fraction is known), spoken as
  "Downloading", never as watch progress (`DownloadPosterCardModelTests`)
- one design system (`BrandingAssetsTests`): token values and contrast, the
  app-wide source scan, and `test_playerOverlaysDrawWithPlinxUI`, which keeps
  the player overlays and panels (everything in the player folders but the
  frozen chrome, Live TV and the Debug harnesses) free of system button
  styles, white and primary opacities, materials, font sizes, literal corner
  radii and spinners, and `test_screensKeepNoStep8Literals`, which fails any
  app source that brings back a system bordered button, a point-size font, a
  white opacity, a literal corner radius or a system material outside the
  allowlist in [branding](../product/branding.md#where-literals-may-stay);
  also the review's guards: settings and onboarding keep their Apple TV text
  sizes, the queue's Now Playing label reads over bright artwork, a held
  offset step button stands out with every accent, and the tabletop Unlock
  glyph and the profile badges keep fixed sizes; and
  `test_screensDrawNoSourcelessScore`, which fails any app source (under
  `Views`, `ViewModels`, `Adapters`, `Core`, `App` and `Platform`) that turns
  a title's sourceless score (`MediaItem.rating`) into text instead of drawing
  its ratings with their sources' marks (`MediaRatingsLine`, or the playlist
  row's `MediaDisplayItem.listLeadRating`)

#### Manual check: launch on a locked device

The simulator never locks its Keychain, so this check needs a
passcode-protected iPhone or iPad. Start a download long enough to outlast the
screen lock, lock the device, and let the download finish. Then unlock it and
open Plinx without force-quitting it first. Repeat with and without a network.
Plinx must open to the active profile with its servers, or, with no network
and with downloads, to that profile's offline Downloads below the connection
banner. It must never show account setup, or an empty Home without Downloads.
The "couldn't finish updating your sign-in" card may appear only on the first
launch after the update; it must clear on Try Again or when the network
returns, and offline the downloads of the profile last signed in before the
update must appear below the banner once the device is unlocked. A failure
here is a code issue in session recovery (`PlinxSessionRecovery`,
`ServerRegistry.retryUnavailable`), not a documentation one.

### `PlinxApp/CoreTests/`

Upstream's tests for the absorbed code, compiled into the
`Plinx-iOS-UnitTests` target and run with the app unit tests.
`ServerRegistryRetryTests` covers resolving again a Plex account link that a
locked launch left without servers, from the cached server list alone and
once however many triggers arrive; that the Apple TV recovery card stays on
screen while such a link is resolved again; and that repeated triggers start
one connection to an unreachable server.

`MediaItemMappingTests` covers the app's one rating format and Plex's rating
sources: IMDb and TMDB out of ten, Rotten Tomatoes as percentages (from Plex,
Seerr and Jellyfin alike), rotten and spilled images kept as Rotten Tomatoes
scores whose mark turns at 60% with the same rounding as the score, the
scores a Plex title's `ratingImage` and `audienceRatingImage` name added when
its `Rating` list lacks them (one per source, the list's first), a score whose
image names no known source left out, and the order every surface shows them
in, and that a score that isn't a finite number is dropped or held to 0–100%
so drawing it never traps. `MediaDisplayItemListMetadataTests` checks that a
playlist row's metadata line never carries a sourceless score and that its
lead rating is the first of its item's ratings in the title pages' order.

Timer-driven player code (`DoubleTapSeekTests`, `PauseScreenPresentationTests`)
runs on `CoreTests/Support/TestClock.swift`, a clock that moves only when the
test advances it. It counts no yields: `advance(by:expectingSleepers:)` first
waits until exactly the tasks the test started are asleep on the clock (a
cancelled task never counts, and a leaked one fails the wait), then returns
once each task it woke has left its sleep. The test checks a woken task's
effect with `waitUntil(_:)`, because that task finishes on its own executor.
A test that expects nothing to happen proves it first: it waits for the
countdown to be asleep, cancels, and waits for the clock to have no sleeper
(or for `sleeperDeadlines` to hold only the restarted countdown), then calls
`settle()` before its check. Every wait fails the test after 10 seconds
instead of hanging.

### `PlinxApp/UITests/`

Critical user path and rendering checks such as:

- launch smoke
- branding surfaces
- library browsing
- Home's rows in the sample library (`HomeScreenSectionUITests`): Movies and
  TV share one row, the Other Videos library (Learning Videos) has a row of
  its own below it with its videos in it, and Movies and TV cards are portrait
  while Other Videos cards are landscape
- the one-row library header, the Other Videos recommendation rows, and their
  "see all" page, through the sample library (`LibraryDetailHeaderUITests`)
- one page header everywhere (`PageHeaderUITests`, iPhone and iPad): it walks
  the sample library (with the Seerr fixture) through Home, Library, a
  library's three tabs, a collection, a "see all" page, Search, a title page,
  Discover, My asks, a Seerr row and title, Settings and the seeded Downloads
  grid, and checks that each header row sits where Home's does and that every
  Back button has the same place and size (Settings' only on iPad, where it is
  a full-screen cover rather than a sheet); each page is attached as
  `header-<page>`, with the measurements as `header-measurements`
- before-and-after captures for step 8 of the design-system consolidation
  (`DesignAreaCaptureUITests`, one test per area, attachments named
  `<area>-<screen>`): it only checks that each screen opened, and records a
  note instead of failing when the sample library cannot reach a screen
- quick actions
- live rendering
- the offline Downloads root: the connection banner above the Downloads
  title, no Back button, and a failed retry settling to a usable screen
  (`OfflineDownloadsRootUITests`, through the Debug `offlineDownloads` route)
- the Settings shells (`SettingsNavigationUITests`): the iPhone section menu
  lists every section and switches the page, a drill-down hides the menu and
  returns to the same section, the iPad sidebar selects sections (skipped on
  iPhone, as the menu tests are on iPad in regular width), and the header's
  Back button (`settings.close`, labeled Back, left of the title, at least
  44 points) closes Settings and relocks the gate (demo mode, unlocked with the sample PIN); the
  Libraries page lists each demo library with its Show toggle and Recommended
  Rows; every section renders (captured for review, through the section menu
  on iPhone and the sidebar on iPad); and Youtarr's Remove
  and the per-download delete in Manage Downloads ask first, with Cancel
  keeping the connection or the download
- Settings › Requests lists Seerr with no preview switch, and
  the Seerr page refuses a public `http` address without contacting any
  server; the sample library lists no Seerr (`SettingsNavigationUITests`)
- the Discover tab in the sample library (`DiscoverTabUITests`): the tab is
  named Discover, a Youtarr channel opens as a page on Discover's own stack,
  and leaving the tab closes it; the synthetic Youtarr gate
  (`YoutarrExploreOfflineUITests`) opens My asks through the same typed
  route
- Seerr in Discover against the Debug Seerr fixture (`SeerrDiscoverUITests`,
  iPhone and iPad): when the profile's Seerr user is one the permission review
  refuses (`PLINX_UI_TEST_SEERR=fixture-admin`), Discover shows no chips and
  nothing from Seerr, though the fixture would answer that user; with the
  kid flow off it shows nothing from Seerr either (skipped while
  `seerrKidRequestsInRelease` is true, since no build can turn the flow off);
  with a Seerr user a child may have, only titles that pass the sample library's PG and
  TV-PG ceilings show (the R, NR-only, adult-flagged and TV-MA titles never
  do), another member's request reads Asked without naming who, the title
  page has no link or trailer, **Ask a grown-up** sends one request as the
  profile's fixture user, the card then reads Asked, and My asks lists it and
  not the other member's
- unified search against the same fixture (`UnifiedSearchUITests`, iPhone):
  "garden" shows Watch now, Ask a grown-up and Videos in that order; the
  fixture's Hidden Gardens, which the sample library has under the same TMDB
  ID, shows under Watch now only; the R title never shows; a Seerr card opens
  its title page on the Search tab; when the profile's Seerr user is refused,
  nothing from Seerr shows, though the fixture would answer the search (and
  the same with the kid flow off, skipped while `seerrKidRequestsInRelease` is
  true); and leaving Search for Discover (the page with Seerr), its My asks or
  a page opened from the results puts the software keyboard away (skipped
  when the simulator has a hardware keyboard connected and shows none)

### `PlinxApp/UnitTestsTV/`

Apple TV-specific policy and live parity coverage.
`AppleTVBrowseFocusRoutingTests` also measures the Apple TV layout rules a
unit test can reach:

- the shell's title and Plinx mark on the content edge;
- the hero column's fixed slots and its identity box on the dark side of the
  backdrop;
- the one artwork frame of the hero and both title pages
  (`PlinxTVTitleArtworkFrame`), and the Seerr title page's backdrop, which
  stays empty until its image loads;
- the library grid filling the width between the content edges;
- the See all card that ends a library's Recommended rail exactly when its hub
  can open its page, at the rail's card artwork size;
- the hero band, which only a library's Collections gives up;
- the hero's ratings, drawn on its facts line with the title pages' ratings
  row (`MediaRatingsLine`): each source's mark fits the line's slot, and the
  ratings space like the facts before them;
- Discover's placeholder cards drawing the loaded card's label lines;
- the one-second window in which a pushed page's first content may take the
  focus from Back (`PlinxTVPageFirstFocus`).

## Change Type To Test Guidance

| Change type | Minimum test expectation |
|---|---|
| Safety, ratings, parental gate, privacy-sensitive behavior | `PlinxCore` tests plus relevant app unit tests |
| Shared UI components, theme, asset-driven layout | `PlinxUI` tests plus snapshot tests |
| App navigation, adapters, view models, library/download logic | App unit tests plus any impacted package tests |
| Kid-facing flows, major UI behavior, or visible layout changes | Targeted UI tests and snapshot tests |
| Real-data browse/render behavior, providers, or session code in `PlinxApp/Core` | Live UI smoke and/or live parity checks where applicable |
| Provider protocols, providers, or the content-safety boundary | `SafeMediaServicesTests` plus `PlinxCore` tests |
| Seerr models, repositories, sign-in or catalog boundary | `SafeMediaServicesTests`, `SeerrCatalogRepositoryTests`, `SeerrCertificationStoreTests`, `SeerrProfileSessionTests` and `SeerrIdentityTests` |
| Seerr kid screens (Discover, title page, My asks) | `KidDiscoverTests`, and `SeerrDiscoverUITests` on iPhone and iPad against the Debug Seerr fixture |
| Seerr sign-in, boundary or request path before Seerr ships | The above, plus `scripts/tests/live_seerr_tests.sh` (`SeerrLiveTests`) on the owner's live Seerr server, run by the owner |
| Search tab (unified search) | `UnifiedSearchTests`, `MainCoordinatorTests`, and `UnifiedSearchUITests` against the Debug Seerr fixture |
| `PlinxPlaybackLauncher`, playback queues, or a playback entry point | `PlaybackLauncherTests` plus `SafeMediaServicesTests` |
| Manage, server management actions, or the fresh-PIN rule | `ParentPINApprovalTests`, `MediaQuickActionsTests`, `LibraryManageActionsTests`, `ParentManageViewModelTests`, `SafeMediaServicesTests`, `LaunchSmokeUITests/test_kidModeOffersNoManageMenu`, `ManageUITests`, and `ManageTVUITests` on an Apple TV runtime |
| Release/archive/build pipeline changes | Archive validation and any touched script/workflow validation |

## Live Credentials

Live tests load credentials from repository-root `test_creds.yaml`, copied from `test_creds.yaml.example`.

Required keys for the main live path:

```yaml
PLINX_PLEX_SERVER_URL: "http://your-plex-server:32400"
PLINX_PLEX_TOKEN: "your-plex-auth-token"
```

Keep the real `test_creds.yaml` local only.

`scripts/support/test_credentials.sh` exports only the keys named here; the
`Plinx-iOS` and `Plinx-tvOS` schemes pass them to the test process, where
`LiveTestCredentials` reads them. The schemes always define the keys, so an
unset key still arrives, as an empty string (or as `$(KEY)`), and
`LiveTestCredentials` counts it as missing: gate a live test on
`LiveTestCredentials`, never on a key being present.

### Live Seerr test

`SeerrLiveTests` (`PlinxApp/UnitTests/`) checks the Seerr kid flow against
the family's own Seerr server (3.4.0 or later, on Plex), for the owner's
verification before Seerr ships to kids (step 8 of
[Seerr in Discover](../product/seerr-discover.md)). Only the owner runs it,
with `scripts/tests/live_seerr_tests.sh`; it skips unless these keys are set:

```yaml
PLINX_SEERR_URL: "https://your-seerr"        # https, or http on the home network
PLINX_PLEX_TOKEN: "your-plex-auth-token"     # only to switch to the kid on plex.tv
PLINX_SEERR_KID_PROFILE: "Kid"               # the kid's Plex Home user, by name
# PLINX_SEERR_KID_PIN: ""                     # optional: the Home user's PIN
```

It checks Seerr's public settings and version (3.4.0 or later), switches to
the named Plex Home user through plex.tv (never a Home admin) to get that
kid's own token, signs in to Seerr with it through `SeerrProfileSession`
(`/auth/plex`), runs the permission review (no Admin, nothing that lets
requests skip a parent), reads one Trending page through
`SafeSeerrCatalogService` under a strict kid policy (G movies, TV-Y7 shows,
unrated library content allowed) and checks every title it shows on its own:
not adult, a recognized US certification, none adult-only, every one within
the ceiling. It checks that posters come only through Seerr's image proxy (or
not at all with image caching off), lists the kid's own requests and logs
out, checking that the session's services stop and its cookies are gone. The
log shows a short summary tagged `[seerr-live]`: Seerr's version, image
caching, local and new Plex sign-in, the parent notices, the kid's Seerr user
ID and request permissions, and counts.

It never asks for a title unless the owner sets
`PLINX_SEERR_REQUEST_TMDB_ID` (a TMDB ID, `movie:<id>` or `tv:<id>`) and runs
the script with `--request`. That **creates a real pending request** on the
server, owned by the kid's Seerr user, and checks that it is listed as the
kid's own and waits for a parent; approve or decline it in Seerr. The title
must pass the strict policy, or nothing is sent. The shared credential loader
never exports the request title, so another script that runs the unit bundle
(for example `live_library_parity_tests.sh`) sends no request: only
`--request` exports it, together with `PLINX_SEERR_SEND_REQUEST=1`, and the
test needs both.

It never prints or attaches a token, a cookie or the server's address:
failures name an HTTP status or an error's kind. The script prints only the
tagged summary and XCTest's results, deletes the result bundle (which
records the run's environment) and its derived data when it ends, and keeps
the full log in `$TMPDIR/plinx_live_seerr.log`; that log can hold the
system's own networking messages, which may name the server, so it stays on
the Mac. `scripts/tests/test_tooling_contracts.sh` checks the credential
loading and that the script sends no request without `--request`.

## Parental PIN Keyboard

`BrandingUITests/test_parentalPIN_numericKeyboardAndDoneStayVisible` uses an
isolated PIN fixture to check that tapping the field exposes tappable numeric
keys, Done stays inside the screen, an incorrect PIN keeps the gate locked,
and the correct PIN unlocks it. Enable Simulator's software keyboard before
running this interaction check; hardware-keyboard mode can keep the requested
number pad offscreen. The fixture never reads or changes the family's PIN.

## App Review Demo Fixtures

On iPhone and iPad, the **Sign-in information** button on the first
connection screen (the welcome screen) opens login guidance and **Explore the
Demo Library**. On Apple TV the welcome portal and the Plex sign-in screen
offer the same action. They appear only while no account exists. The sample library is a temporary Plex account added
to the real `SessionManager`, so it runs the production server registry,
content-safety boundary, LibraryStore, browse/detail/search views, playback
authorization, player, and download flows against fictional
`DemoFixtureCatalog` responses. `DemoMediaServer`, a Plinx-owned service bound
only to `127.0.0.1`, serves the original bundled MP4s in
`PlinxApp/Resources/DemoMedia` with byte-range support. `PlexCloudStandIn`
answers plex.tv requests that carry the sample token on the device. There is
no Plex account or external media dependency. Leaving the sample library
removes the account; an account left behind by a killed app is removed at the
next launch.

Every sample movie, episode and video plays one bundled film, "Moonbound"
(`movie.mp4`): a thirty-second original animation looped to 90 seconds at
1280x720, with two audio tracks (its sound effects, and the same quieter)
and captions. It has no music. `scripts/demo-art/film.mjs` draws its frames
with the kit the sample posters use and `scripts/demo-art/sound.mjs`
synthesizes the rocket's rumble and the landing chime, so it contains nothing
sampled or downloaded. Rebuild it on macOS with
`python3 scripts/release/generate_demo_media.py /path/to/ffmpeg`; look at
`node scripts/demo-art/film.mjs --sheet <out.jpg>` first when changing the
drawing. FFmpeg is a development tool only; the app bundles the generated
media.
The sample JSON Youtarr catalog is in the same resource directory, with
in-memory request mutations and no external download scheduling.

The sample library's posters, backdrops, video thumbnails and channel avatars
are JPEGs in `PlinxApp/Resources/DemoMedia/Artwork`, served by `DemoArtwork`.
`scripts/demo-art/generate.mjs` makes them (`npm run demo-art:generate --prefix
website`; add `-- --sheet <folder>` for review sheets). Most are original
drawings written as SVG in `scripts/demo-art/`. Seven titles in Family Movies
are open movies by the Blender Foundation, shown with their own key art under
Creative Commons Attribution: the sources and their licenses are in
`scripts/demo-art/sources/blender/`, and the notice the licenses require is
**Sample Library Credits** in Settings > About (also the **Blender open
movies** entry of the in-app licenses list). Their content
ratings are sample labels, and they play the same bundled sample video as
every other title. The generator sets text in a system font, so its output is
not byte-stable across Macs; the committed images are the source of truth. A
title without a drawing gets the plain `sample` card. A video has a clean
backdrop and a `thumb` with its title drawn on it.

The XcodeGen resource patcher must include the `DemoMedia` folder in the iOS
and tvOS resource phases. Regenerate the project after resource/source changes.
Fixture ratings deliberately span the parental controls (see the reviewer
table in `docs/release/app-store.md`); keep that table and these tests in sync.
`DemoFixtureTests` checks real media tracks, HTTP byte ranges, episode queue
identity, mixed-rating filtering, every movie/TV ceiling pair and both unrated modes
through the production catalog loader, TV season/episode ratings,
the on-device plex.tv stand-in, sample request lifecycle over HTTP, preference
isolation, and a production download owned by the sample profile followed by
file playback after stopping the sample server. The production download test
uses the host app's manager and deletes its sample file afterward. The movie
and TV sample libraries answer with Plex-shaped section hubs:
`movie.recentlyadded.<id>` titled "Recently Added Movies" and
`tv.recentlyadded.<id>` titled "Recently Added TV". Each library's See all page
lists its row, and no row a server sends repeats the Recommended tab's name.
The sample titles' ratings, read as the app reads a Plex server's, show every
mark: fresh and rotten critics, upright and spilled audiences, IMDb and TMDB,
and titles an older agent matched, whose listings' rating images name their
scores; only a title's own metadata carries the `Rating` list, and the open
movies, safety examples and videos carry no scores at all.
It also checks that Learning Videos is shaped like a YouTube library (no
section hubs, a channel, category and release date per video, three watched,
and section listings that honor `unwatched=1` and `sort=originallyAvailableAt:desc`), that
its Plinx rows load through the production loader, that no discovery list
returns a title the policy blocks, and that a row Plinx assembled pages its own
items under the current policy. It also closes the sample server's listener the
way iOS does during suspension and checks that `resume()` reopens it at the
same address, and it covers the first-launch account setup: a Plex account
with no server can be replaced by the sample library, going back from its
server step signs it out (so the sample library can still start), a protected
Home user's switch that answers after the user went back neither restores the
account nor leaves its token, and an account whose servers were chosen stays. Simulators keep a suspended app's
listening socket, so the reclaim itself shows only on a device: on a fresh
install of the release build, enter the demo, lock the device or switch apps
for a minute, return, and confirm Home and playback still load.
`ServerSelectionViewModelTests` checks that the server step tells an account
without servers apart from a failed request and offers the sample library only
when it can start.

Run `LaunchSmokeUITests/test_demoModeRendersProductionHomeAndRealPlayback` on
both iPhone and iPad. It verifies help can be dismissed without starting a session, enters via
information → Explore the Demo Library on the welcome screen, captures both
welcome/help, and checks
the production player controls: it taps play/pause at its center (on iPad
XCUITest's own hit point for the button falls outside its rounded shape),
waits for the button to show the other state, lets the controls auto-hide,
reveals them with one tap on the video and checks the timeline and play/pause
at once, so the three-second auto-hide can't race the check. The engine integration test separately checks
real progression, seeking, pause, and the volume limit. It saves a player screenshot.
Also perform the fresh-install release checklist in the
[review runbook](../release/app-store.md#reviewer-access). The demo PIN is 2468;
demo preferences/PIN reset on entry, while sample downloads persist until
removed.

`--ui-testing` with `PLINX_UI_TEST_MODE=demo` enters the demo at launch. On
tvOS, `AppleTVRemoteWalkUITests` replays a scripted Siri Remote walk against
the demo and saves a screenshot and the focused element after each press:

```bash
TEST_RUNNER_PLINX_REMOTE_WALK="down,right,select,wait,menu" \
TEST_RUNNER_PLINX_REMOTE_WALK_DIR="$PWD/build/remote-walk" \
xcodebuild -project PlinxApp/Plinx.xcodeproj -scheme Plinx-tvOS \
  -destination 'platform=tvOS Simulator,name=Apple TV 4K (3rd generation)' \
  test -only-testing:Plinx-tvOS-UITests/AppleTVRemoteWalkUITests
```

The walk is skipped when no script is supplied, so normal test runs are
unaffected. To steer a walk by what each screen shows, run the same class's
`test_remoteDriver`, which takes Remote presses and screenshot requests from
the host while it runs; see
[Apple TV Remote driver](ui-testing.md#apple-tv-remote-driver). It is skipped
the same way.

## Expanding iPhone display checks

For iPhone Duo layout changes, check both Closed and Open in Device Hub, then
open and close the device during playback. Confirm the video resizes without
restarting, the timeline and Back/Settings controls remain visible, and exiting
playback restores the browse navigation. Check Home, Library, and Discover for
continuous ambient backgrounds underneath the side status area. Repeat the
player check on a conventional iPhone in portrait and landscape and on iPad.
On the closed Duo, scroll a sheet with Cancel and Done and check its bar
stays: the closed Duo is short enough for iOS 27 to minimize a bar that does
not opt out. `SeasonDownloadOfflineUITests` scrolls the season download picker
and `LaunchSmokeUITests/test_playerFitFillSurvivesHiddenControls` the player's
Settings panel, and both check that the bar's buttons stay hittable; on the
closed Duo both fail without the opt-out. Before iOS 27 the system never
minimizes a navigation bar, so the iOS 26.5 destinations in CI and in the
commands above pass these checks either way. After adding a sheet or page with
a system bar, scroll it on the closed Duo with iOS 27 and check its bar stays.
To rerun the two tests there, put the Duo in Closed in Device Hub first, then:

```bash
source scripts/build_environment.sh
cd PlinxApp
xcodebuild test \
  -project Plinx.xcodeproj \
  -scheme Plinx-iOS \
  -destination "platform=iOS Simulator,name=iPhone Duo" \
  -derivedDataPath "$PLINX_XCODE_DERIVED_DATA_PATH" \
  -only-testing:Plinx-iOS-UITests/SeasonDownloadOfflineUITests \
  -only-testing:Plinx-iOS-UITests/LaunchSmokeUITests/test_playerFitFillSurvivesHiddenControls
```

A pushed page there, full screen or in a sheet, shows its Back button in the
side status area, outside the navigation bar, so `SettingsNavigationUITests`
and the player Settings check in `BrandingUITests` find it by its `BackButton`
identifier.

The Duo simulator has multiple displays. If the screenshot tool cannot select
one, use `xcrun simctl io <UDID> screenshot --display=<display-id> <output.png>`;
the error from an unqualified capture lists the available display IDs. Capture
the active display rather than interpreting an inactive black display as a
rendering failure. `PlinxPlayerControlLayoutTests` covers the geometry-driven
chrome spacing independently of a model identifier.

`LaunchSmokeUITests/test_playerFitFillSurvivesHiddenControls` launches the
production demo player directly through the `demoPlayer` UI-test screen. It
switches Fit to Fill and back, checks that Fill survives hidden controls,
captures both modes for visual inspection, and opens Settings
(`player.settings`). `BrandingUITests/test_playerChrome_headerOrderAndSizeUnchanged`
guards the frozen header on the same route in landscape: Back, Fit/Fill and
Settings in that order, each at least 63 points, no Tracks or More Actions
button, and the lock above the timeline. The Fit/Fill test also opens
Settings and checks that the panel starts with Audio and Subtitles.
`MediaDetailActionRowUITests` checks the title page's action row on the sample
library: Restart first only with progress, File Info as its own button, no
More menu for kids, state labels inside the buttons ("Mark Watched",
"Watched", "Downloaded" after a real sample download), equal widths spanning
Play, and tidy wrapping at an accessibility text size, with screenshots. `PlayerOverlayCaptureUITests` captures every
player overlay and panel on the `playerOverlays` route, in portrait and
landscape (`player-overlay-<name>-<orientation>`), so a restyle of the
overlays can be compared screen by screen while the chrome tests above guard
the header. `PlayerTimelineUITests/test_fullPlayerOverlayLandscape` rotates the
simulator as well as passing `--app-store-landscape`, because only an iPhone
locks to landscape from the launch argument. Player layout unit tests
exercise native and sample-buffer video layers, late layer attachment, a
renderer replacement, source gravity resets, and observer teardown. The Plinx
adapter identifies Aether's public render view and updates AVFoundation video
gravity; it does not resize the player hierarchy or change the AetherEngine pin.
The focused player UI check also verifies that the landscape timeline centers
on the display and that Settings remains tappable in the reclaimed status area.
Inset policy tests cover both sidebar sides, portrait, and ordinary phone notches.

## CI Notes

- CI runs package tests, unit tests, and documentation guardrails.
- Live Plex-dependent tests are not part of normal CI and should be run locally when a change affects runtime rendering, playback, library behavior, or safety filtering against real data.

See `docs/development/ci.md` for workflow details.
