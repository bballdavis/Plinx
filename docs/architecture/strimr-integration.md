# Absorbed Strimr Codebase

Plinx is one codebase. On 2026-11-23 it absorbed the source of
[Strimr](https://github.com/wunax/strimr), the open-source Plex and Jellyfin
client it used to build against, and that code is now Plinx code. There is no
sibling checkout, pinned engine commit, pairing branch, or seam contract. The
[upstream provenance page](../maintenance/upstream-strimr.md) records where the
code came from and how upstream changes are ported. The
[current dependencies](../maintenance/current-dependencies.mdx) page shows the
absorbed upstream base and the exact package pins.

## Layers

Each app target (`Plinx-iOS`, `Plinx-tvOS`) compiles one module from these
folders in `PlinxApp/`, plus the local packages and Swift packages below.

| Layer | Path | Owns |
|---|---|---|
| App shell | `App/` | Composition root (`PlinxApp.swift`), lifecycle hardening, `ParentalAccessCoordinator`, settings sanitizing, the App Review demo, UI-test bootstraps, Youtarr |
| Plinx presentation | `Views/`, `ViewModels/`, `Adapters/` | Root tabs and onboarding, Home, Library, Search, detail screens, player chrome and timeline, parent settings and their Manage section (`Views/Settings/Manage/`), downloads grid, playback launch, watched state |
| Shared media stack | `Core/` | Sessions and accounts, the provider layer, the safety boundary, feature view models, player controller, models, networking, offline store (iOS), settings store |
| Platform screens | `Platform/iOS/`, `Platform/tvOS/` | Upstream platform screens Plinx kept: player wrappers and views, detail and library pieces, downloads (iOS), and upstream's tvOS settings split (`Platform/tvOS/Settings/`: `SettingsView`, `SettingsNavigation`, `SettingsList`), restored and adapted to the Plinx sections. The section pages themselves are Plinx's, in `Views/Settings/` |
| Domain package | `Packages/PlinxCore` | `SafetyPolicy`, `SafetyInterceptor`, rating normalization, parental gate logic |
| Design package | `Packages/PlinxUI` | Theme, brand components, loading and focus affordances |

Swift packages, pinned exactly in `PlinxApp/project.yml`:

- **AetherEngine:** the playback engine, used only by the app targets.
- **GRDB:** the offline store.
- **SwiftAssRenderer:** ASS and SSA subtitle rendering.

`Core/` and `Platform/` keep upstream's folder shapes so that upstream changes
are easy to find and compare. They are not vendored: edit them in place.

### One implementation per concept

Where Plinx already had its own version of an upstream type, the upstream copy
was deleted and upstream callers now use the Plinx one. This covers:

- the player timeline, iOS player controls and buttons, and the tvOS player
  buttons and track selection
- the playback launcher
- sign-in, server and profile selection
- the root tabs and content view
- the backdrop gradient and rating label
- the downloads settings screen
- the no-op `ErrorReporter`

Do not reintroduce overrides by excluding a file and declaring a same-named
type elsewhere. Change the one implementation instead.

The tvOS target still excludes some `Core/` files in `project.yml`, either
because they are iOS-only (downloads, the offline store) or because Plinx has
its own tvOS screen. Keep exclusions to those two reasons. Delete a file that
neither target reaches.

## Composition And Sessions

`PlinxApp.swift` builds the upstream stack in upstream's order:

- `SettingsManager`
- `SessionManager`, which owns the `ServerRegistry`
- `LibraryStore`
- `SeerrStore`
- `SharePlayCoordinator`
- `MainCoordinator`
- `DownloadManager` and `OfflineCoordinator` (iOS only)

It adds the Plinx objects: `ParentalAccessCoordinator`, the watched-status
store, the playback launch and playback coordinators, the theme, and the
computed `SafetyPolicy`. All of them go into the SwiftUI environment.

`SeerrStore` only keeps the family's Seerr address (`strimr.seerr.baseURL`);
it no longer calls Seerr at launch. Parent settings (Settings › Requests ›
Seerr, `SeerrSettingsModel`) are the only place that sets it; changing or
removing the server logs every profile out and forgets the old server's local
users, allowances and cached certifications. Seerr
sign-in is per profile: `SessionManager.seerr` (`SeerrSessions`) holds the
active profile's `SeerrProfileSession`, which `seerrSession(baseURL:)` builds
on first use and which signs in as the profile's own identity
(`seerrIdentity(for:)`: its Plex Home token or Jellyfin user, never the
owner's token, or a parent-linked Seerr local user). Each session has its own
`SeerrConnection`, an ephemeral `URLSession` with in-memory cookies; it ends,
logging out on Seerr, when the active profile changes, its links change, the
profile is removed, or the family logs out. Once ended, requests through it
fail with `SeerrSessionError.ended` rather than reaching the invalidated
session. Only a signed-in session builds `SeerrServices`.

`PlinxContentView` switches on `SessionManager.status`:

| Status | Shown |
|---|---|
| `hydrating` | Plinx loading screen, never an offline warning |
| `needsAccount` | Welcome, provider choice and sign-in (Plex or Jellyfin) |
| `needsProfileSelection` | Plinx profile picker |
| `migrationFailed` | Plinx connection recovery card; offline on iPhone and iPad, a compact connection banner above the Downloads of the profile pre-fork Plinx last signed in (`PlinxLegacyOfflineSession`) |
| `ready` | Root tabs; on iPhone and iPad with downloads, the offline Downloads root (only Downloads mounted, the connection banner above its title, no Back) when there is no network path or every server is unreachable |

`PlinxContentView` also repeats what a locked or offline launch made fail: when
the window appears, the scene becomes active, the device unlocks, or the
network returns, `ServerRegistry.retryUnavailable` reconnects unreachable
servers and resolves again account links that found no servers (a Plex token
and cached server list the locked Keychain kept closed), and a failed update
is retried with a network path and no player (`PlinxSessionRecovery`). These
triggers often arrive together (unlocking a device brings the scene back
too), so each server has at most one connection attempt in flight and each
link at most one resolve: a repeated trigger joins the attempt already
running, and a server's services are published once. A retry is not counted
as connecting (`ServerRegistry.isConnecting`): the server stays unreachable
and the link stays unavailable until the attempt ends, so Apple TV's recovery
card stays on screen, with focus on Try Again, while it runs.

Activating another profile pops every tab to its root
(`MainCoordinator.resetAllToRoot`), as a new content policy does: the tab
paths live in the app-level coordinator, and a pushed page, such as a "see
all" page holding a row built from one child's watch history, must not
reappear under another profile.

The environment does not hold a Plex request context. Screens get a server's
services from `registry.services(for: ServerIdentity)` or
`registry.connectedServices`, or use upstream view models that take
`sessionManager` and `settingsManager`. Plex and Jellyfin build their services
in `Core/Providers`; the protocols are in `Core/Services/Protocols`.

## Safety Boundary

Every title a family sees passes one boundary in `Core/Safety`.

- **`ContentSafetyGate`** holds the active `SafetyPolicy` and whether the
  parental gate is unlocked. `PlinxApp` keeps both in sync with the parent's
  settings and `ParentalAccessCoordinator` through `ContentSafetyBoundary`.
  The boundary observes the effective coordinator (the family's, or the
  sample library's) directly and clears the unlock flag the moment it starts
  to lock; `ContentSafetyBoundaryTests` covers it. The gate judges a title on
  its own content rating against the ceiling for that rating's scale. A missing or
  unrecognized rating is rejected unless the parent allows unrated content.
  Adult-only ratings are always rejected. Each policy change bumps
  `revision`, which reloads Home and rebuilds the tab shell.
- **`SafeMediaServices`** wraps every service a provider builds. The wrap
  happens inside `MediaServices.init`, so no unwrapped `MediaServices` exists
  for Plex, Jellyfin, or the demo, on iOS or tvOS. It does the following:
  - drops blocked titles from home, library, search, detail, favorites,
    playlists, queues and downloads
  - removes hubs and rows that end up empty, and re-indexes paged listings
  - throws when a blocked title is looked up directly
  - denies server rights, management, playlist edits and subtitle downloads
    unless the parental gate is unlocked
  - replaces Live TV with a service that is never available
  - has no external playback to refuse: no provider protocol builds a URL
    for another app's player
- **`SafeSeerrCatalogService`** wraps the Seerr catalog
  (`SeerrCatalogService`, implemented by `SeerrCatalogRepository`). Seerr is
  one server per family with one Seerr user per profile, so it gets a sibling
  of `MediaServices` rather than a field on it: `SeerrServices.init` applies
  the wrapper, so no unwrapped Seerr catalog exists. It judges titles with the
  same gate (`ContentSafetyGate+Seerr.swift`) under a stricter rule, described
  below. Only a signed-in `SeerrProfileSession` builds `SeerrServices`. The
  kid screens (`Views/Discover/`: the Discover page, the Seerr title page,
  See all and My asks; and the Search tab's **Ask a grown-up** section,
  `Views/Search/UnifiedSearch.swift`) read Seerr only through the active
  profile's `SeerrServices`, held by `DiscoverSeerr`, never through a
  repository. They
  show Seerr only while `PlinxFeatureFlags.seerrKidRequests` is on (in every
  build while `seerrKidRequestsInRelease` is true; with it `false`, off in
  Release and behind the preview switch in Debug) and the profile has a working Seerr
  link (`SeerrKidAccess`); otherwise `DiscoverSeerr` starts no session and
  holds nothing. That is the whole gate: `PlinxSettingsSanitizer` has no Seerr
  switch, and the upstream "Seerr discover tab" setting is gone, so each
  profile is judged on its own link when it becomes active. Upstream's Seerr discover, search, detail, request-sheet and
  request-management screens, their view models, the repositories built on
  a bare `URLSession`, and the direct TMDB image service are deleted; every
  Seerr client is built on a `SeerrConnection`. Parent settings start check sessions
  (`SeerrSessions.checkSession`) to show each profile's link, and end them at
  once.
- **The conformance test, `SafeMediaServicesTests`,** checks that a blocked
  item never leaves the wrapper, including through the offline caches and
  the Seerr catalog, and that every parent-only requirement is refused while
  the gate is locked. It also fails when a provider protocol, an offline
  cache protocol, the Seerr catalog protocol, or a service `MediaServices` or
  `SeerrServices` stores gains a requirement that
  `SafeMediaServices.reviewedRequirements` does not classify.

A few details of the rules matter when you work near them. Seasons and
episodes are judged against their series as well: both their own rating and
the series' rating must pass, and one without a rating of its own takes the
series' rating instead of counting as unrated. Servers rarely rate seasons
and episodes (Jellyfin almost never), so judging them alone would let every
unrated episode of an R or TV-MA series through once a parent allows unrated
content. Each wrapper calls `ContentSafetyGate.learnSeries` with what the
provider returned before filtering it; the gate keeps the rating of every
series it sees and looks up, through the provider's own unfiltered
`mediaItem(id:)`, each series it has not confirmed since launch. An unrated
season or episode whose series cannot be looked up is rejected under every
policy; a rated one is then judged on its own rating. On iOS the gate keeps
the learned ratings in the app's caches (`SeriesRatingStore`: series IDs and
rating text, no titles), so downloaded episodes are judged against their
series offline too. Adult-only means
NC-17, X, XXX and any age certificate of 18 or older (18, KR-19, R21, 21+,
18A), and those are rejected even when unrated content is allowed.
Collections, playlists and folders are containers: they are listed, and their
entries are filtered when opened. Collections and playlists are listed
without the artwork and counts their server builds from every entry
(`ContentSafetyGate.shown(_:)`): a Plex composite or Jellyfin collage draws
the posters of blocked entries too, so their tiles are plain. A container
whose entries are all blocked is still listed by name and opens empty. A
Jellyfin item's rating is the stricter of
its `OfficialRating` and the admin's `CustomRating`, resolved by
`JellyfinContentRating` in the Jellyfin mapping. Jellyfin returns
`CustomRating` only when `Fields` asks for it, so every item request in
`JellyfinCatalogService` carries it through `cardFields` or `queueFields`; a
new item request must too.

### Seerr titles

Seerr titles are not in the family's library and no parent curated them, so
the gate judges them more strictly (`ContentSafetyGate+Seerr.swift`). A title
is shown only when its TMDB adult flag is not set, it has a US certification,
none of its US certifications is adult-only, at least one is a rating
`ContentRatingNormalizer` recognizes, and every recognized one is within the
ceiling of its own scale. For a movie that means every US certification
across all release types, so the strictest wins; for a show, its US content
rating. `allowUnrated` does not apply: an uncertified Seerr title is never
shown. A label policy hides every Seerr title, as Seerr titles carry no
labels. Only US systems are read.

Seerr listings carry no certification, so `SafeSeerrCatalogService` looks
each title up on Seerr's detail endpoint, four at a time, and keeps the
answer in `SeerrCertificationStore`: by Seerr server, media type and TMDB ID,
the US certification text and the adult flag, never a title or a decision.
A known certification is fetched again after seven days, a title with no US
certification yet after a day, and a failed lookup after 30 seconds; a
title whose lookup failed is hidden. Because the store keeps raw text, a
policy change re-judges every cached title at once without a request. Movies
a listing flags adult are dropped before any lookup. A request is judged
again on a certification no older than a day and refused with
`ContentSafetyError.blocked` before it reaches Seerr, since Seerr itself
checks no rating on a request. A title page is judged on the certification
its own detail carries. The kid request type, `SeerrKidRequest`, holds only
a title; the repository sends `{ mediaId, mediaType, is4k: false, seasons }`
and asks for a show whole. Requests list only the signed-in user's own.
Artwork URLs point only at Seerr's same-origin image proxy, and are `nil`
while Seerr's image caching is off.

### Reviewed requirements

`SafeMediaServices.reviewedRequirements` lists every requirement of every
protocol `MediaServices` is built from or stores (`accountPreferences`), of
the iOS offline caches the home and detail wrappers expose
(`OfflineHomeCacheReading`, `OfflineDetailCacheReading`), and of the Seerr
catalog `SeerrServices` stores (`SeerrCatalogService`), by protocol and
selector, with one of these treatments:

| Treatment | Meaning | Examples |
|---|---|---|
| `filtered` | Returns titles. Every one passes the gate, and a blocked subject throws `ContentSafetyError.blocked` | Home rows, library items and previews, search, detail and seasons, favorites, playlist entries, queues, `prepare`, `prepareDownload` |
| `container` | Returns collections or playlists without their server artwork and counts; their entries are filtered when opened | `collections(in:)`, `playlists(in:)` |
| `gated` | Parent-only: refused, empty or false unless the parental gate is unlocked | Server rights (`authorization`), every management action, playlist edits, subtitle search and install, watchlist writes |
| `passthrough` | Returns no titles: writes, reports, settings, or artwork of paths the caller already has | Played state, favorites writes, progress reports, artwork |
| `disabled` | Never reaches the provider | Live TV and DVR, Plex letter indexes |

When you add a protocol requirement, classify it here. A `filtered`
requirement also needs a probe in `SafeMediaServicesTests` that returns an
allowed and a blocked title, and a `gated` one a probe that the locked gate
must refuse. A service stored on `MediaServices` or `SeerrServices` must be
declared as a reviewed protocol. The Seerr probes run against
`FakeSeerrCatalog`, which returns an allowed PG movie and TV-Y show next to
titles over the ceiling, uncertified, certified only abroad, adult-flagged,
adult-only, and one whose lookup fails.

Plex and Jellyfin titles are judged only by `ContentSafetyGate`. Code that
must judge them against a policy other than the parent's current one builds a
`ContentSafetyGate(policy:)` rather than applying PlinxCore's rating rules
itself. Such a gate knows no series ratings until it learns them, so it
rejects every unrated season or episode.

Server management has a second rule below the views. Delete from Server,
Unmatch and Empty Trash need a fresh parent PIN on top of the unlocked gate:
`MediaQuickActions.delete(_:approval:)`, `unmatch(_:approval:)` and
`LibraryManageActions.perform(_:on:approval:)` consume a `ParentPINApproval`
before any server call. Only `ParentPINApprover`
(`Core/Safety/ParentPINApproval.swift`) mints one, from
`ParentalAccessCoordinator.unlock(withPIN:)`; it is single-use, bound to the
action and target, and lasts 60 seconds. Quick actions built without an
approver, which is every kid screen, refuse these actions. The only parent
entry to management is Settings > Manage (`Views/Settings/Manage/`), which
reads rights from `services.authorization`, searches through
`MediaServices`, and runs `MediaQuickActions.manageActions(for:)` with
`MediaManageController`, `mediaManagePresentation` and the library actions'
`LibraryManageController`. Upstream's `LibraryManageController` and action
rows were restored from `32d0881` into
`Core/Features/Library/LibraryManageMenu.swift`, with Empty Trash asking for
the PIN after its confirmation; upstream's library Manage menu entry and its
tvOS dialog were not restored, because no Plinx library screen offers them.
See the [privacy and safety guide](../security/privacy-and-safety.md#manage-and-the-fresh-pin-rule).

Later checks catch anything that reaches playback or storage some other way:

- `PlinxPlaybackLauncher` fetches the title again through the boundary and
  requires every queue member to be allowed by its gate (the shared gate)
  before it presents anything.
- The player presentation checks the queue and any local file again, and
  closes a Live TV presentation.
- The iOS and tvOS player wrappers check every item at the single load site,
  including autoplay, queue advance and SharePlay. Their
  `isPlaybackAuthorized` defaults to the gate.
- `DownloadManager` checks every item before it enqueues a download, including
  each episode of a season or show.
- Screens that hold titles loaded earlier or read from the device check them
  with the gate again: Home rows and the hero (including the saved same-day
  featured selection), search results (after dropping hidden libraries), the
  "downloaded only" library listing, and offline next-episode chaining. The
  [privacy and safety guide](../security/privacy-and-safety.md#later-checks)
  lists them.

### Outside the boundary

These paths don't go through `MediaServices`, so each has its own fail-closed
control:

| Path | Control |
|---|---|
| Youtarr videos in Discover | `YoutarrExploreSafetyPolicy`: a video must pass both the Youtarr key's server policy and the local policy. Unknown and adult-only labels are rejected, unrated videos need both policies to allow them, and the kid UI has no external links |
| Downloaded files and the offline store | `DownloadAccessPolicy` checks stored and pinned metadata with the gate. The downloads screens list only the active profile's allowed downloads; other downloads appear only while the parental gate is unlocked and never play from that list. The "downloaded only" library listing checks every item it reads |
| Home trending | Off for kids: `PlinxSettingsSanitizer` disables the Home hero. `FeaturedTrendingLoader` reads trending through the profile's `SeerrServices.catalog`, and the hero's candidates are only library titles found through the boundary (`SeerrLibraryMatcher`) and checked again |
| Artwork | Passed through: it only draws paths the caller already has, and the boundary hands out no path that draws a blocked title. Collections and playlists lose their server composite, which shows every entry (blocked ones too), and draw a plain tile |
| Plex account, Home user and server lists | Carry no titles |

A new content source must either go through `MediaServices` or appear in this
table with its own fail-closed control. The
[privacy and safety guide](../security/privacy-and-safety.md) describes the
player, download, profile and sign-out controls in full.

## Home Catalog Loading

Plinx Home draws three sources:

- **Continue Watching** comes from the absorbed `HomeViewModel`, merged across
  every connected server. Next Up items join the end of the same row without
  duplicates. Plinx adopts upstream's load, periodic refresh and
  refresh-after-content-change lifecycle.
- **My Favorites** comes from `HomeFavoritesStore`
  (`Core/Features/Favorites`). It asks every ready server that supports
  favorites through its `MediaServices`, so `SafeFavoritesService` filters the
  list first. Plex favorites are kept on the device for each profile
  (`FavoritesStore`, with the rating the title had when it was added); Jellyfin
  favorites belong to the Jellyfin user. The row reloads when a server becomes
  ready, when a server's watch state changes (adding or removing a favorite
  bumps it), and on pull to refresh, never during playback. A policy change
  discards everything loaded under the old policy, even when the reload fails.
  When drawn, the row keeps only movies, shows, seasons and episodes from the
  profile's enabled servers that the gate allows and that come from a library
  the profile shows. A favorite that names no library (Jellyfin) is left out
  while the profile hides any library of its server, as in search. Titles are
  listed by title, with a show's seasons and episodes after it; the row is
  hidden when empty. Upstream's Favorites tab screen was not kept.
- **Recently added** rows come from `HomeRecentlyAddedStore`. It loads each
  visible movie, series and clip library with
  `LibraryCatalogLoader(services:).recentItems(for:limit:)` over that
  server's `MediaServices`, a few libraries at a time; a library that fails is
  left out. When a server becomes ready only its libraries reload, and a
  server's libraries reload after its watch state or media changes. A policy
  change (`ContentSafetyGate.revision`) discards every row and reloads, and
  results that arrive under an old policy are dropped.
  `HomeRecentlyAddedProjection` then applies the movie and TV grouping and
  the parent's Home order and hiding. A library's Recommended tab draws its
  Plinx rows from the same loader (see [Library
  Recommendations](#library-recommendations)).

Every row is checked with the gate again when it is drawn, so a stricter
policy hides titles at once. Items, the hero selection and tvOS focus memory
are keyed by server plus item ID, because two servers can use the same ID.
Upstream's Home hero carousel is not drawn, and the sanitizer turns it off.

### Home library settings

The parent's Home choices are stored in `UserDefaults` under
`plinx.homeHiddenLibraryIds` (libraries hidden from Home) and
`plinx.homeLibraryOrder` (their order). Each value is a
`LibraryIdentity.stableKey` (`<provider>:<serverID>:<libraryID>`), so two
servers that use the same library ID never share a setting.

Builds before multi-server stored the plain library ID. `HomeLibrarySettingKeys`
migrates those values when libraries load:

- The migration waits until every enabled server's libraries have loaded, so
  an ID is never matched while another server is still missing.
- A plain ID that exactly one library has gains that library's stable key,
  placed just before it. The plain ID stays: the settings are shared by every
  profile on the device, but only the active profile's servers are loaded, so
  a library with the same ID on another profile's server still reads it.
  Duplicates are dropped and the order is kept.
- A plain ID that several libraries share, or none, gets no stable key rather
  than a guess.

`HomeRecentlyAddedProjection` reads both forms, so nothing a family set is
lost either way. Turning a library back on removes its stable key and its
plain ID; the other loaded libraries that share that ID get their own stable
keys, so they stay hidden. A library with that ID on another profile's server
is not loaded, so it is shown again too.

The kept plain ID has a known trade-off: it is not tied to the servers it was
set for. A server added after the migration (a second Plex server, or one
shared later) whose library has the same ID is hidden from Home's Recently
Added rows, and listed as hidden in Home settings, though no parent hid it.
Plex numbers sections from 1 on every server, so this is likely for a family
that hid library 1 before multi-server. It affects only Home's rows, never
what a child may watch, and a parent fixes it by turning that library back on
in Home settings. Scoping the plain ID to the servers known at migration
would need every profile's servers, which are not loaded together; it is left
for a later settings migration. Library visibility
(Show in Plinx on Settings > Kids and content > Libraries) is a separate,
per-profile setting and always wins: a
hidden library is left out of Home whatever these keys say.

## Library Recommendations

A library's Recommended tab, on iPhone, iPad and Apple TV, is driven by
`PlinxLibraryRecommendedModel` (`ViewModels/`). It reads the server's own
rows through the absorbed `LibraryRecommendedViewModel` over the library's
`MediaServices`, adds the rows Plinx builds itself
(`LibraryDiscoveryProjection`), and applies the parent's per-library row
visibility and order. Every load runs through one generation-checked
pipeline: overlapping load and refresh triggers share one load
(`AutomaticRefreshGate`), a pass that a newer one superseded is dropped when
it answers, so a slow request never overwrites a newer result, and only the
combined result is published, so the tab never shows the server's rows alone
or a row the parent hid between two steps. A failed background refresh keeps the rows on screen,
and a refresh in which every Plinx list fails keeps the last good Plinx rows.
A failure of the server's own rows is reported on its own
(`serverErrorMessage`) even when Plinx rows loaded.

`LibraryDiscoveryProjection` adds a **Recently Added** row to any library
whose server returns no browsable row. Plex Other Videos libraries (an agent
of "none", or a type other than movie or TV, with a section) also get rows
built from what the videos carry: Newest Videos (release date), Not Watched
Yet, up to four "More from" channel rows (Plex studio), Watch Again (most
recently played first) and up to three category rows (Plex genre). The
channel, Watch Again and category rows are built from the 200 most recently
added videos (`LibraryCatalogLoader.discoveryPoolSize`) and keep up to 60
items each (`LibraryDiscoveryProjection.localRowLimit`). A row is left out
when it is empty or opens with the same eight items as an earlier row. Row
IDs start with `plinx.discovery.` and percent-encode the channel or category
name, because the parent's hide and order settings are stored against them. Jellyfin libraries keep only the Recently Added fallback.

The lists come from `LibraryCatalogLoader.discoverySnapshot(for:scope:)`,
which reads through the library's `MediaServices` (so `SafeMediaServices`
filters every page) and asks the gate again for each title. The model passes
the server's rows through the gate before the projection and every row again
before publishing, so nothing it assigns bypasses the parent's policy.
Settings > Kids and content > Libraries > Recommended Rows lists a library's
rows through the same model (`LibraryRecommendSectionsLoader`), so
parents can hide and reorder Plinx's rows too; when the server's rows fail,
it shows the error rather than a list of Plinx rows alone, which would drop
the saved order of the server's rows. The row choices are
stored in `plinx.libraryViewSettings.v1` under `LibraryIdentity.stableKey`;
entries written under the plain library id before the settings restructure
are still read, and `LibraryViewSettingKeys.migrateStoredKeys` copies each one
to the stable key of the one library that has that id once every enabled
server's libraries are loaded (Home runs it next to the Home keys). The
plain-id entry is kept: the setting is shared by every profile on the device,
but only the active profile's servers are loaded, so a library with the same
id on another profile's server still reads it. An id that several loaded
libraries share gets no copy.

**See all.** `PlinxHubDetailView` is the one "see all" page, on every
platform, for library rows and for related rows on a title's details. On
iPhone and iPad a row's title opens it; on Apple TV a library's Recommended
rail ends with a See all card (PlinxUI's `PlinxSeeAllCard`) that pushes it on
the Library stack (`PlinxHubDetailRoute`), and a related row opens it through
`MainCoordinator.Route.hubDetail` from the See all card that ends the row
(`MediaCarousel` draws the same `PlinxSeeAllCard`). It keeps the
library's card shape and artwork, has a Plinx header with Back (on Apple TV
the pushed-page band), and offers quick actions on a long press. A tap does
what it does in the row it came from: a library row's page uses the
library's primary action (`handlePrimarySelection`, so a video plays), and a
related row's page opens the title's details. Rows backed by a server query (Plex Recently
Added, Newest Videos and Not Watched Yet) page the same
`/library/sections/<id>/all` query the row was loaded from, so a row with
items never opens an empty page. Rows Plinx assembled itself have no key
(`Hub.canOpenDetail` requires items for them, up to 60), and the providers
page the items such a row holds (`PlexMediaServiceAdapter.items(in:)`, as
Jellyfin does). Every page goes through `SafeHomeService`, which judges each page
under the current policy. The absorbed `HubDetailView` is deleted;
`HubDetailViewModel` stays as the page's model.

## Features Not Shipped

- **Removed:** Trakt and Simkl sync (no viewing history leaves the device),
  Sentry, the macOS app, and the Top Shelf extension.
- **Removed:** external players. Playback never leaves the Plinx player:
  `PlaybackLauncher` has no external-player option, no provider protocol
  builds a direct, token-carrying URL for another app, and an external player
  saved by an earlier build is not read. `SafeMediaServicesTests` fails if a
  provider requirement for external playback comes back.
- **Off in the kid app:** Live TV.
- **Hidden by default:** SharePlay; `\.sharePlayPresentationPolicy` defaults
  to `.hidden`.
- **Not carried over:** the tvOS system player style and playback-speed
  control. The system style's controls, menus and timeline, and the
  `playerControlsStyle` setting, are deleted: the tvOS player has one chrome
  (`PlayerControlsView`) and one timeline (`PlinxPlayerTimelineView`). A
  style saved by an earlier build is ignored when settings load and dropped
  on the next save. Speed control is deleted the same way: there is no speed
  picker, speed settings sheet, rate state in the player views, or
  `defaultPlaybackRate` setting. `PlayerController` plays at a fixed normal
  rate, including when it continues locally after a SharePlay session ends,
  and the "ends at" time assumes normal speed. A default speed saved by an
  earlier build is ignored when settings load and dropped on the next save.

The [hard-fork plan](../maintenance/strimr-hard-fork-plan.md) records the
reasoning and the later phases for Seerr, Live TV and Top Shelf.

### Dormant on purpose

Some upstream code compiles but is never reachable by a child. It is kept on
purpose for planned work, so don't delete it as dead code, and don't wire it
into a screen without that work and a privacy and safety review.

| Area | Where | Why it is inert | Kept for |
|---|---|---|---|
| Seerr kid flow | `SeerrProfileSession`, `SeerrSessions`, `SeerrConnection`, `SeerrCatalogService`, `SeerrCatalogRepository`, `SafeSeerrCatalogService`, `SeerrServices`, `SeerrCertificationStore`, `DiscoverSeerr` and the kid screens in `Views/Discover/` and `Views/Requests/` | Built and covered by `SafeMediaServicesTests`, `SeerrProfileSessionTests`, `KidDiscoverTests`, `UnifiedSearchTests`, `SeerrDiscoverUITests` and `UnifiedSearchUITests`; on the owner's live server by `SeerrLiveTests`. `DiscoverSeerr` calls `SessionManager.seerrSession(baseURL:)` only while `PlinxFeatureFlags.seerrKidRequests` is on (every build since 2026-11-29, `seerrKidRequestsInRelease`), and keeps the profile's services only with a working link of its own (`SeerrKidAccess`) | The owner's live test in internal TestFlight; set `seerrKidRequestsInRelease` back to `false` if it fails ([fork plan](../maintenance/strimr-hard-fork-plan.md), "Turning Seerr on") |
| Live TV and DVR | `Core/Features/LiveTV` and each provider's Live TV service | `SafeMediaServices` replaces every provider's `liveTV` with `DisabledLiveTVService`, which is never available, so these screens can't load a channel. The player presentation also closes a Live TV presentation | A parent-approved channel allowlist. Program and channel models carry no rating, so per-item filtering can't fail closed |

### Sample library and screenshots

There is one sample-library mechanism: the App Review sample library in
`App/` (`DemoFixtureBootstrap` with the loopback `DemoMediaServer`). It runs
as a temporary account through the real session stores, server registry and
safety boundary. UI tests and screenshot capture enter that same sample
library; upstream's separate demo and screenshot mode was not kept. The
[privacy and safety guide](../security/privacy-and-safety.md#local-sample-library)
describes its guarantees, and
[testing](../development/testing.md#app-review-demo-fixtures) how tests use it.

## Persisted Identifiers

Keys that came from Strimr keep their names, such as the Keychain item
`strimr.plex.authToken`. Renaming one would sign families out or reset what
they saved. Add a migration if a rename is ever unavoidable. Plinx's own keys
follow the same rule; for example the Home library settings keep their names
and gained a value migration instead (see
[Home library settings](#home-library-settings)).

The same goes for the other identifiers stored on the device: the Keychain
service fallback, the Top Shelf App Group and Keychain service, the background
download session identifier, the `strimr-download://` artwork prefix in saved
download metadata, and the trickplay cache folder. Everything else says Plinx:
type names (for example `PlinxProfile` and `PlinxWatchActivity`), user-visible
text, error domains, and log subsystems. Users see Strimr's name only where
the about and licenses screens credit it.

The Plex product identity reads the app's display name, so requests and the
sign-in page say Plinx.

## Working In The Codebase

1. Put a change where its concept lives. Use `Core/` for shared session,
   provider, model and player behavior, `Platform/` for a platform screen, and
   `Views/` for Plinx presentation. There is no "upstream-owned" layer to
   route around.
2. Enforce content safety at the boundary, not in a screen. If a screen needs
   a filter that `SafeMediaServices` doesn't apply, add it to the boundary and
   its test.
3. New provider protocol requirements need an entry in
   `reviewedRequirements` and, for content, a probe in
   `SafeMediaServicesTests`.
4. Keep kid-facing UI free of external links, social actions and app
   hand-offs. Parent-only tools render only while the parental gate is
   unlocked, and destructive server actions also need a `ParentPINApproval`.
5. Port upstream changes by hand, following the
   [upstream provenance page](../maintenance/upstream-strimr.md). Judge each
   change against kid safety, zero collection and the no-external-links rule
   before you adopt it.
