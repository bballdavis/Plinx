# Seerr In Discover

Design for Seerr requests inside Plinx's Discover tab: phase P5 of the
[hard-fork plan](../maintenance/strimr-hard-fork-plan.md) and the Seerr
protocol it still owes under P2. Written 2026-11-25 against
`feat/strimr-hard-fork` at `21904d7`. The owner accepted every recommendation
under [Decisions](#decisions), and the rest of the page assumes them. See
[Implementation status](#implementation-status) for what is built.

## Implementation Status

- **Step 1, split navigation: built.** The tab is `MainCoordinator.Tab.discover`,
  shown as **Discover** (`main.tab.discover`, sparkles), on its own
  `discoverPath`. Its stack pushes typed `DiscoverRoute`s
  (`Core/Features/DiscoverRoute.swift`): `.seerrTitle`, `.seerrRow`,
  `.youtarrChannel` and `.asks`, resolved by `DiscoverTabContent`
  (`Views/Discover/`), plus `MainCoordinator.Route` for a library title.
  `MainCoordinator.showDiscover(_:)` pushes only while Discover is on screen and
  refuses Seerr routes while the kid flow is off (`DiscoverRoute.allowsSeerr`).
  Youtarr's channel and My Requests links push the typed routes. Upstream's
  `showSeerrMediaDetail(_:)`, `showSeerrRequests()`, `SeerrRequestsRoute` and the
  `.discover` startup screen are deleted; a saved `discover` startup value opens
  Home. `resetAllToRoot()` pops Discover.
- **Step 2, per-profile session: built.** `SeerrProfileSession` on its own
  `SeerrConnection` (ephemeral `URLSession`, in-memory cookies, cross-origin
  redirects refused), held by `SessionManager.seerr` (`SeerrSessions`) and
  built by `SessionManager.seerrSession(baseURL:)`.
  `SessionManager.seerrIdentity(for:)` has no owner fallback. Plex Home,
  Jellyfin Quick Connect (`JellyfinAPIContext.authorizeQuickConnect`) and
  local sign-in, the permission review with per-profile overrides
  (`SeerrPermissionReview`, `SeerrPermissionOverrideStore`), and logout on
  profile switch, link change, profile removal and Log Out. The launch-time
  `SeerrStore` hydration, the shared-cookie `SeerrSessionService`, the
  unreachable upstream `SeerrViewModel`, Seerr's Jellyfin password sign-in and
  `SessionManager.activePlexToken` (whose owner fallback this replaces) are
  deleted.
- **Step 3, protocol and boundary: built.** `SeerrCatalogService`
  (`Core/Services/Protocols`), `SeerrCatalogRepository`, the certification
  fields on `SeerrMedia` and `SeerrSettings`, `SeerrCertificationStore`, the
  gate's Seerr judgment (`ContentSafetyGate+Seerr.swift`),
  `SafeSeerrCatalogService`, `SeerrServices`, the reviewed requirements and
  the `SafeMediaServicesTests` additions.
- **Step 4, parent settings: built.** Settings › Requests › Seerr
  (`Views/Settings/Seerr/`, `SeerrSettingsModel`, `SeerrParentChecks.swift`):
  the server address (the first caller of `SeerrStore.setBaseURL`), Seerr's
  version (3.4.0 or later) and media server from its public settings, plain
  notes for image caching off, password sign-in off, new Plex sign-in off and
  an unsupported version or media server (`SeerrServerNotice`), each
  profile's link with the Seerr user it resolves to
  (`SeerrProfileLinkStatus`), the permission review with **Allow anyway** and
  **Stop allowing**, request limits with a suggested limit, a Seerr local user
  per profile, the parent-only **Approve Requests in Seerr** link (Seerr's
  `/requests`; Apple TV shows the address), and Remove with a confirmation.
- **Seerr is on for kids in every build** from 2026-11-29, so parents can
  set it up in TestFlight: `seerrKidRequestsInRelease` is `true`, which turns
  `PlinxFeatureFlags.seerrKidRequests` on in Release and Debug alike (fork
  plan, "Turning Seerr on"). Setting the constant back to `false` turns it
  off in Release, and Debug builds then follow the parent-gated **Seerr
  requests (preview)** switch in Settings › Requests, off by default, or
  `PLINX_SEERR_KID_REQUESTS=1` with `--ui-testing` (the UI-test fixture and
  live test). While the flag is off, Discover and Search start no Seerr
  session and refuse Seerr routes. With it on, a profile sees Seerr only with
  a working link: its own identity or a parent's local user, Seerr 3.4.0 or
  later, and a permission review that passed (`SeerrKidAccess`).
- **Step 5, kid Discover: built.** `DiscoverSeerr` (`Views/Discover/`), owned
  by `RootTabView` for each profile activation, signs the profile in through
  `SessionManager.seerrSession(baseURL:)` only while the flag is on, keeps its
  `SeerrServices` only when `SeerrKidAccess` allows, and reads Seerr only
  through `SeerrServices.catalog` (the safe wrapper). Discover shows when
  Youtarr is set up or Seerr is available. With Seerr it is one page with
  chips (`DiscoverChip`: All, Movies, Shows, and Youtarr with Youtarr), hosted
  by `YoutarrExploreView` with Youtarr or `SeerrDiscoverPage` without it:
  rails of four titles or more under All (`SeerrRowSection`), Trending and
  Coming Soon plus a paged grid under Movies and Shows (`SeerrKindContent`).
  Sections Discover expects hold their places with placeholder rails while
  they load (`DiscoverExpectedSection`, "Rows fill before they show").
  Section titles are in Title Case. A rail's title and its chevron are one
  button (`DiscoverSectionHeader`) that opens the page of everything in it
  (`DiscoverSectionPage`): a Seerr row's paged grid (`SeerrRowPage`), every
  Youtarr video (`YoutarrVideosPage`, from New Videos and All Videos) or every
  Youtarr channel (`YoutarrChannelsPage`, from Browse Channels); Apple TV ends
  each rail with a See all card instead (`DiscoverSeeAllCard`, drawn by
  PlinxUI's `PlinxSeeAllCard`): a tile the size of the rail's card artwork
  (poster, landscape or square) where the next card would stand, a chevron
  over "See all", focusing and pressing like the cards. Seerr titles draw on `PlinxMediaCard` through
  `SeerrTitleCard` with the rating chip and the state line (Watch, Ask, Asked,
  On its way; `SeerrKidTitleState`), posters only through Seerr's image proxy
  (`SeerrArtworkImage`, plain title tiles without image caching). A title
  opens `SeerrTitleView`, or its library page when the profile's filtered
  library has it (`SeerrLibraryMatcher`). The title page has no trailer and
  no link; **Ask a grown-up** confirms once, sends `SeerrKidRequest` through
  the safe catalog as the profile's own Seerr user, then thanks the child and
  shows **Waiting for a grown-up** with **Never mind**. My asks
  (`MyAsksView`, `Views/Requests/`) lists Seerr and Youtarr asks grouped by
  `KidRequestStatus`, and the Youtarr cards moved onto `PlinxMediaCard` with
  the same state line. Apple TV: Down from the shell header lands on the
  selected chip (`DiscoverChipBar`), Up from the chips returns to the header,
  rows and grids are focus sections, My asks is the chips' last stop, and the
  title page focuses its action (Up from it reaches Back, Up again the
  header, and Down from the header returns to the action). Discover's chips,
  fields, section titles and the first card of every rail stand on the Apple
  TV content edge (`LayoutMetrics.tvContentEdgeInset`,
  `discoverContentInsets()`); Youtarr channel cards there show only the video
  count. The upstream Seerr discover, search,
  detail, request-sheet and request-management screens and their view
  models, the repositories' `init(baseURL:session:)`,
  `SeerrNetworkClient.detachedSession` and `TMDBImageService` are deleted;
  the parent probe of Seerr's public settings has its own cookieless
  connection. `FeaturedTrendingLoader` reads the safe catalog. Once per
  install, launch deletes the configured Seerr host's leftover `connect.sid`
  cookie from `HTTPCookieStorage.shared` (`SeerrLegacyCookieCleanup`).
- **Step 6, unified search: built.** The Search tab (`PlinxSearchView`,
  `Views/Search/UnifiedSearch.swift`) searches every source the profile has at
  once and shows each in its own section, in a fixed order: **Watch Now** (the
  libraries, `SearchViewModel` through `MediaServices`), **Ask a Grown-Up**
  (`DiscoverSeerr.search(_:)` through the profile's safe catalog, only while
  the flag is on and the profile has a working Seerr link) and **Youtarr**
  (videos, through `YoutarrExploreViewModel` without its channels, only while
  a parent shows Youtarr videos in Discover). Each section is a rail of
  `PlinxMediaCard`s (`MediaItemCard`, `SeerrTitleCard`, `YoutarrVideoCard`),
  loads on its own and is hidden when empty or failed. A Seerr title the
  library already has (same kind and TMDB ID as a Watch Now result,
  `SeerrLibraryMatcher.isSameTitle`) shows under Watch Now only
  (`UnifiedSearchSections`). A Seerr card opens its title page on the Search
  tab's own stack (`DiscoverRoute.opensFromSearch`); a video opens Video
  Details. With the library alone, Search is the one result list it was.
- **Step 7, per-profile gating: built.** `PlinxSettingsSanitizer` has no
  Seerr switch any more, and the upstream `displaySeerrDiscoverTab` setting
  it pinned off is deleted (an earlier build's value is ignored and dropped on
  the next save). Each profile is judged on its own link when it becomes
  active (`DiscoverSeerr.refresh`, `SeerrKidAccess`), so one kid can have
  Seerr while a sibling without a working link has none. The flag still
  decides first: `seerrKidRequestsInRelease` is `true` from 2026-11-29, so
  Release builds have it on (fork plan, "Turning Seerr on"). The parent guide explains how to set Seerr
  up for kids.
- **Step 8, live verification: harness built, not run.** `SeerrLiveTests`
  (`scripts/tests/live_seerr_tests.sh`) signs a named Plex Home kid in to the
  owner's Seerr exactly as the app does and checks the version, the
  permission review, the boundary on one Trending page under a strict policy,
  the proxy-only posters, the kid's own requests and the logout. It asks for
  a title only with `--request` and `PLINX_SEERR_REQUEST_TMDB_ID`, which
  creates a real pending request. Only the owner runs it; the managed-user,
  Jellyfin and local-user kids of step 8 are checked in the app.

Choices the implementation made where this page left room:

- **A channel route carries the channel.** `.youtarrChannel` holds the
  `YoutarrChannel` and the Youtarr permissions read when Discover loaded, rather
  than the channel's ID, so the page needs no lookup in a catalog that may have
  reloaded. It is what the channel link captured before.
- **Leaving Discover closes its pages.** Discover is mounted only while its tab
  is on screen, so `RootTabView` pops its stack when the child leaves it, as
  the Explore links did. A change of Youtarr server pops it too.
- **Checks are sessions of their own.** Parent settings check each profile by
  signing in as it in a session that is never the active profile's
  (`SeerrSessions.checkSession`), one profile at a time, reading the user, its
  permissions and quota, then logging out. Profiles with no sign-in Seerr
  accepts (no identity, or only a local user while password sign-in is off)
  are not signed in.
- **A server change forgets the old server.** Besides the cached
  certifications, a different server (not the same one written differently)
  logs every profile out and deletes the Seerr local users and allowances, so
  a local password is never sent to another server and an allowance never
  matches another server's user. Removing the server does the same.
- **Release lists Seerr settings now that the kid flow ships.** Following decision 10A of the
  [settings structure](settings-structure.md), Release builds list Seerr in
  Requests only once its kid flow ships there, as it does from 2026-11-29, so
  every build lists it now, with no preview switch. The sample library never
  lists it.
- **Rows fill before they show.** Each Seerr row reads up to three pages to
  reach ten titles; under All a row shows once it has four. Until then a
  placeholder holds the row's place: its title over card placeholders the size
  of its cards (`DiscoverRailSkeleton`); on Apple TV each placeholder card
  (PlinxUI's `PlinxMediaCardPlaceholder`) draws a bar for each label line of
  the loaded card (state, title, metadata), so a rail, or the Seerr grid under
  the Movies and Shows chips, keeps its height when its cards arrive. A row that finishes with fewer than
  four titles, or fails, is dropped. Under All, Youtarr's New Videos, Browse
  Channels and All Videos hold their places the same way while the catalog
  first reads, and are dropped if they come back empty; a refresh keeps what
  is on screen. Every section settles on its own and the page scrolls
  meanwhile; the empty and error states show only once every row has finished
  (`DiscoverSeerr.shortfall`). Movies and Shows show their paged grid whatever
  its size, so a strict policy still shows the titles that pass, with card
  placeholders while its first page reads.
- **An available title waits for the library.** A title Seerr reports as
  available stays hidden until `SeerrLibraryMatcher` finds it in the
  profile's own filtered library (then it shows Watch) and stays hidden when
  it doesn't. The match searches each server by title and compares TMDB IDs;
  Seerr's own link to its media server is not used.
- **Someone else's request reads Asked.** A card says **Asked** whoever asked;
  the title page says **A grown-up is already checking** and never names who.
- **Youtarr cards ask on their page.** A Youtarr card's state line reads Ask,
  Asked, On its way, or Video once downloaded; the request itself is made on
  Video Details or from the long-press quick actions, as the card no longer
  carries its own request button.
- **My asks has no filters.** The status groups replace Youtarr's Recent,
  Outstanding and All filters and its search; a cancelled Youtarr request is
  not listed.
- **One search with Seerr.** With Seerr, the Discover header's search button
  opens the Search tab, which searches Youtarr's videos too, so the Youtarr
  chip has no search of its own. The Youtarr page without Seerr keeps its
  video and channel search.
- **Search sections need a second source.** With the library alone, Search
  stays one list; section titles and rails appear only when Seerr or Youtarr
  adds a section.
- **Available titles stay under Watch Now.** A Seerr title Seerr reports as
  available shows under Watch Now when the library search found it, and not
  at all otherwise: Search does not look it up separately, as Discover does.
  A title the boundary no longer allows (`DiscoverSeerr.passesBoundary`) is
  dropped before it draws.
- **Hidden Youtarr stays hidden.** With **Show Videos in Discover** off,
  neither Discover (with Seerr) nor Search shows Youtarr videos
  (`RootTabView.visibleYoutarrConfiguration`).
- **Editions are the title.** Matching a library item to a Seerr title
  ignores Plex editions, in Discover's Watch and in Search.
- **The copy says Discover.** The tab, the tvOS header and the page title read
  Discover; Youtarr's setting reads **Show Videos in Discover**. The code keeps
  the Youtarr Explore type names.

- **Local user as fallback.** The profile's own identity is tried first; the
  parent's local user is used when the profile has none for the server's kind
  of media server, or when Seerr (or Jellyfin) refuses it with a 4xx answer. A
  network or server failure does not fall back, so requests stay attributed
  to one predictable user. An Admin or not-yet-allowed user never falls back:
  the parent sees why in settings.
- **One Jellyfin link.** A profile with several Jellyfin links gets no Quick
  Connect identity, since which server Seerr uses is not known and a code must
  never be approved on another server; it can use a local user.
- **Owner detection.** Besides the account owner's own Home user, a Plex Home
  admin and any Home token equal to the account token get no Seerr identity,
  and a Jellyfin user whose policy is missing or says administrator is not
  signed in through Quick Connect.
- **Unreadable versions are unsupported.** A Seerr version that doesn't start
  with `major.minor` (a development build) is treated as older than 3.4.0.
- **Ended sessions fail safely.** Requests through a closed connection fail
  with `SeerrSessionError.ended` rather than reaching the invalidated
  `URLSession`, so a screen still holding services can't crash or send.

## Summary

- **One Discover page, one search.** Discover becomes a single page that mixes
  Seerr movies and shows with Youtarr videos, with filter chips (All, Movies,
  Shows, Youtarr) instead of separate sub-tabs. The Search tab becomes one search
  with three sections: **Watch Now** (library), **Ask a Grown-Up** (Seerr) and
  **Youtarr** (Youtarr videos).
- **One Seerr user per profile.** Plinx signs in to Seerr as the active
  profile: the kid's Plex Home token, or the kid's Jellyfin user through Seerr's
  Quick Connect. It never falls back to the owner's token. Each profile
  activation gets its own in-memory cookie storage, which is thrown away on
  profile switch and sign-out.
- **Certification fails closed.** A Seerr title appears only once its US
  certification is known and within the family's ceiling. The certification
  comes from Seerr's movie and TV detail endpoints and is cached by TMDB ID.
  TMDB-adult titles and adult-only certifications never appear. Uncertified
  titles never appear, even when the parent allows unrated library content.
- **Kids only ask.** The only action is **Ask a grown-up**. The request is
  owned by the kid's Seerr user and waits for a parent's approval in Seerr.
  Kid UI has no trailers, no external links, no 4K and no advanced options.
- **One boundary.** A new `SeerrCatalogService` protocol is wrapped by
  `SafeSeerrCatalogService`, which uses the same `ContentSafetyGate` as
  `SafeMediaServices`. Its requirements go into
  `SafeMediaServices.reviewedRequirements`, and `SafeMediaServicesTests` covers
  them.

## What Exists Today

Evidence from the fork working tree when this page was written. Steps 1 to 3
have since replaced the shared navigation path, the shared cookies, the launch-time store, the
owner-token fallback, the Jellyfin password sign-in and the missing
certification and protocol (see [Implementation status](#implementation-status)).

| Area | State | Evidence |
|---|---|---|
| Seerr off for kids | `PlinxSettingsSanitizer` turns the discover tab off at launch | `PlinxApp/App/PlinxSettingsSanitizer.swift:23-29`; `docs/architecture/strimr-integration.md:208`, `:316` |
| Shared navigation path | The Explore tab is `MainCoordinator.Tab.seerrDiscover`, but it hosts Youtarr Explore on `seerrDiscoverPath`. Upstream helpers push `SeerrMedia` and `SeerrRequestsRoute` onto that same path, where no destination handles them | `PlinxApp/Views/KidsMainTabPicker.swift:309-322`; `PlinxApp/Views/Root/RootTabView+Shell.swift:311-331`; `PlinxApp/Core/Features/MainCoordinator.swift:19`, `:72`, `:104-107`, `:428-441` |
| No protocol | Seerr view models build repositories directly with a base URL. Nothing passes through `MediaServices` | `PlinxApp/Core/Features/Seerr/SeerrDiscoverViewModel.swift:105-124`; `SeerrSearchViewModel.swift:38-42`; `PlinxApp/Core/Features/Home/FeaturedTrendingLoader.swift:44-62` |
| Shared cookies | Every client uses `URLSession.shared`, so the Seerr cookie lives in `HTTPCookieStorage.shared` for the whole app. Sign-out deletes cookies there | `PlinxApp/Core/Networking/Seerr/SeerrNetworkClient.swift:7`; `PlinxApp/Core/Features/Integrations/SeerrSessionService.swift:48-51` |
| App-wide store | `SeerrStore` is built once at launch and immediately calls `auth/me` with whatever cookie is stored | `PlinxApp/App/PlinxApp.swift:157`; `PlinxApp/Core/Store/SeerrStore.swift:17-22` |
| Owner-token fallback | `activePlexToken` falls back to the account owner's token when the profile has no Home token | `PlinxApp/Core/Session/SessionManager.swift:128-136` |
| Jellyfin needs a password | Upstream signs in to Seerr's Jellyfin auth with a username and password | `PlinxApp/Core/Features/Integrations/SeerrViewModel.swift:81-104`; `PlinxApp/Core/Repository/Seerr/SeerrAuthRepository.swift:30-36` |
| No certification | `SeerrMedia` decodes no certification, content rating or adult flag | `PlinxApp/Core/Models/Seerr/SeerrMedia.swift:9-41`; `SeerrMediaFacts.swift:25` |
| No attribution field | The request payload has no user field | `PlinxApp/Core/Models/Seerr/SeerrRequestPayloads.swift:3-13` |
| Trailers and links | iOS shows a trailer `Link`; tvOS opens the YouTube app | `PlinxApp/Platform/iOS/Seerr/SeerrMediaDetailHeaderSection.swift:67-69`; `PlinxApp/Platform/tvOS/Seerr/SeerrMediaDetailView.swift:125-129` |
| Third-party images | Posters load from `image.tmdb.org` directly | `PlinxApp/Core/Networking/Seerr/TMDBImageService.swift:19` |
| Youtarr precedent | Two-policy filter, unknown ratings rejected, same-origin images only | `PlinxApp/App/Youtarr/YoutarrCatalogPolicy.swift:97-163`; `docs/security/youtarr-privacy-and-safety.md` |
| Family-wide policy | One stored policy for the family, applied to `ContentSafetyGate.shared` | `PlinxApp/App/PlinxApp.swift:136`, `:236-259` |

## What Seerr Provides

Overseerr and Jellyseerr have merged into **Seerr** (`seerr-team/seerr`), and
the Overseerr repository is archived. Fields below were read from Seerr's
`develop` branch on 2026-11-25. Pin them to the release tag Plinx supports when
the work starts. Overseerr's movie and TV models carry the same certification
fields.

### Verified

| What Plinx relies on | Seerr behavior | Source |
|---|---|---|
| Movie certifications | `GET /api/v1/movie/{id}` returns `releases` (TMDB `release_dates`): `results[]` of `{ iso_3166_1, release_dates[] { certification, iso_639_1?, note?, release_date, type } }`. Seerr asks TMDB for `release_dates` in `append_to_response` | `server/models/Movie.ts`, `server/api/themoviedb/interfaces.ts`, `server/api/themoviedb/index.ts` |
| Movie adult flag | Movie detail `adult: boolean`; movie search and discover results also carry `adult` | `server/models/Movie.ts`, `server/models/Search.ts` |
| TV content ratings | `GET /api/v1/tv/{id}` returns `contentRatings`: `results[]` of `{ iso_3166_1, rating }`. Seasons and episodes carry no rating | `server/models/Tv.ts`, `server/api/themoviedb/interfaces.ts` |
| Release types | TMDB types 1 Premiere, 2 Theatrical (limited), 3 Theatrical, 4 Digital, 5 Physical, 6 TV | TMDB movie release dates reference |
| Adult filtering upstream | Search and movie discover send `include_adult=false` by default. Trending sends no adult filter. Seerr's routes add no adult filter of their own | `server/api/themoviedb/index.ts`, `server/routes/discover.ts` |
| Discover certification filter | `/discover/movies` and `/discover/tv` accept `certification`, `certificationGte`, `certificationLte` and `certificationCountry` and pass them to TMDB. TMDB documents them for movie discover only | `server/routes/discover.ts`; TMDB discover references |
| Plex sign-in | `POST /api/v1/auth/plex` with `{ authToken }`. Seerr reads the plex.tv account for that token, then admits it if it is the owner or has access to the configured server (`plex.tv/api/users`). New users need "new sign-in" enabled and get the default permissions | `server/routes/auth.ts`, `server/api/plextv.ts` |
| Jellyfin sign-in | `POST /api/v1/auth/jellyfin` needs `username` and `password`. When a password is sent, Seerr also stores it as the user's local password | `server/routes/auth.ts` |
| Jellyfin Quick Connect | `POST /auth/jellyfin/quickconnect/initiate` returns `{ code, secret }`; `GET .../check?secret=`; `POST .../authenticate { secret }` sets the session. Jellyfin servers only. Added in Seerr 3.4.0 | `server/routes/auth.ts`; Seerr v3.4.0 release notes |
| Jellyfin authorize | `POST /QuickConnect/Authorize?code=` with the user's own token; `userId` is optional and defaults to the caller | Jellyfin `QuickConnectController.cs` |
| Local sign-in | `POST /api/v1/auth/local { email, password }`, only when local sign-in is enabled. Local users are created by a user with Manage Users | `server/routes/auth.ts`, `server/routes/user/index.ts` |
| Session | `express-session` on `/api`, default cookie name `connect.sid`, `maxAge` and store TTL 30 days. `POST /auth/logout` destroys it (and, for Jellyfin users, deletes Seerr's Jellyfin device) | `server/index.ts`, `server/routes/auth.ts`, express-session README |
| Current user | `GET /auth/me` returns the user with `permissions`, `displayName`, `userType`; it strips email and tokens | `server/routes/auth.ts`, `server/entity/User.ts` |
| Request attribution | `MediaRequest.request` uses the caller as the requester. A `userId` in the body is honored only when the caller has Manage Users and Manage Requests (an AND check unless admin) | `server/entity/MediaRequest.ts`, `server/lib/permissions.ts` |
| Pending vs approved | A request is approved at once when the caller has Auto-Approve (or the movie, TV or 4K variant) or Manage Requests; otherwise it is pending. Approve and decline need Manage Requests | `server/entity/MediaRequest.ts`, `server/routes/request.ts` |
| No server-side rating check | Request creation never reads `adult` or a certification | `server/entity/MediaRequest.ts` |
| Own requests only | `GET /request` limits callers without Manage Requests or Request View to their own requests, and refuses another user's `requestedBy`. A requester may delete their own pending request | `server/routes/request.ts` |
| Permission bits | Values match `SeerrPermission` in Plinx (Admin 2, Manage Users 8, Manage Requests 16, Request 32, Auto-Approve 128 and so on); Admin passes every check | `server/lib/permissions.ts`; `PlinxApp/Core/Features/Integrations/SeerrPermissionService.swift:3-34` |
| Public settings | `GET /settings/public` (no auth) includes `cacheImages`, `mediaServerType` (1 Plex, 2 Jellyfin, 3 Emby, 4 not configured), `localLogin`, `newPlexLogin`, `partialRequestsEnabled`, `youtubeUrl`. `GET /status` (no auth) returns `version` | `server/lib/settings/index.ts`, `server/routes/index.ts`, `server/constants/server.ts` |
| Image proxy | `GET /imageproxy/{tmdb,tvdb}/...` needs no auth and sets no cookies, but returns 404 unless "cache images" is on (off by default) | `server/routes/imageproxy.ts`, `server/index.ts`, `server/lib/settings/index.ts` |
| API key impersonation | `X-API-Key` acts as user 1, or as the user in `X-API-User` | `server/middleware/auth.ts` |
| CSRF option | An optional `csrfProtection` setting (off by default) applies csurf to the whole app | `server/index.ts` |

### Not Verified

- **Plex Home managed users.** Seerr's sign-in looks users up by email, its
  `email` column is unique and not nullable, and its Plex import skips accounts
  without an email. Managed Home users usually have no email of their own. It is
  therefore unknown, and doubtful, that a managed kid's Home token can sign in.
  Test on a live server before relying on it.
- **TV adult flag.** Seerr's TV detail and TV results expose no `adult` field,
  so TV titles are judged on their US content rating alone.
- **TV certification filter.** TMDB's discover-TV reference doesn't list the
  certification parameters, so the TV pre-filter may be ignored.
- **CSRF token handling.** Which header csurf reads was not checked. With CSRF
  protection on, Plinx's POSTs would likely fail.
- **Duplicate requests.** How Seerr answers a second request for a title that
  is already pending wasn't checked. Plinx avoids sending one.
- **Quick Connect default.** Whether Quick Connect is on by default on a
  Jellyfin server wasn't checked. Plinx treats it as possibly off.
- **Live behavior.** Every row above was read from source, not run against a
  live server.

## Layout

### Options

**(a) Separate sub-tabs.** Discover opens on a segmented control: Movies,
Shows, Videos. Each segment is its own page with its own search.

```text
┌──────────────────────────────────┐
│ Discover                         │
│ [ Movies | Shows | Videos ]      │
│ ┌──────────────────────────────┐ │
│ │ ⌕ Search movies              │ │
│ └──────────────────────────────┘ │
│ Popular movies                   │
│ ┌────┐ ┌────┐ ┌────┐ ┌──         │
│ └────┘ └────┘ └────┘ └──         │
└──────────────────────────────────┘
```

**(b) One page, one search.** Discover is one scrolling page of rows from every
source, with filter chips that narrow it. The Search tab searches the library,
Seerr and Youtarr at once and groups the results.

**Recommendation: (b).** Kids look for a show, not a source. One page puts
Seerr and Youtarr next to each other without a second level of navigation,
which matters most with the Siri Remote. The chips keep (a)'s focus when a kid
wants only movies. One search also fixes a real problem: a kid who types a title
should see **Watch Now** first when the library already has it, rather than an
**Ask** card for something they could play.

### Discover On iPhone

Cards carry one state badge: **Watch** (in the library, opens the library
page), **Ask**, **Asked** (waiting for a grown-up), **On its way** (approved,
downloading) or **Video** (Youtarr). The badge sits under the rating chip so the
kid can always see the rating that let the title through.

```text
┌──────────────────────────────────┐
│ Discover                  ⌕   ▤  │  ⌕ opens Search, ▤ My asks
│ (All) (Movies) (Shows) (Videos)  │
│                                  │
│ Popular movies                   │
│ ┌─────┐ ┌─────┐ ┌─────┐ ┌──      │
│ │     │ │     │ │     │ │        │
│ │ PG  │ │  G  │ │ PG  │ │        │
│ └─────┘ └─────┘ └─────┘ └──      │
│  Ask    ▶ Watch  Asked           │
│                                  │
│ New videos                       │
│ ┌──────────┐ ┌──────────┐ ┌──    │
│ │  video   │ │  video   │ │      │
│ └──────────┘ └──────────┘ └──    │
│                                  │
│ Popular shows                    │
│ ┌─────┐ ┌─────┐ ┌─────┐ ┌──      │
│ │TV-Y │ │TV-Y7│ │TV-G │ │        │
│ └─────┘ └─────┘ └─────┘ └──      │
│        ┌─────────────────────┐   │
│        │ ⌂    ▤    ✦    ⌕    │   │  floating tab picker
│        └─────────────────────┘   │
└──────────────────────────────────┘
```

Row order under **All**: New Videos (Youtarr), Popular Movies, Popular Shows,
Browse Channels (Youtarr), Trending, Coming Soon, All Videos (Youtarr). Every
row under All is a rail that scrolls sideways, All Videos included; its title,
with a chevron, opens the page of everything in it. While a row loads, a
placeholder rail under its title holds its place; a row that ends with fewer
than four allowed titles is dropped. **Movies** and **Shows** show Popular, Trending
(filtered to that kind) and Coming Soon, then a paged grid. **Youtarr** (the
chip named for the videos' source) is today's Youtarr Explore content, ending in
the paged grid of every video. Chips for a missing source are
not shown, and Discover itself is hidden when neither Seerr nor Youtarr is set
up for the profile.

### Discover On iPad

```text
┌────────────────────────────────────────────────────────────────────────┐
│ Discover                                               ⌕ Search  ▤ Asks │
│ (All) (Movies) (Shows) (Youtarr)                                       │
│                                                                        │
│ Popular Movies ›                                                       │
│ ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐ ┌───   │
│ │      │ │      │ │      │ │      │ │      │ │      │ │      │ │      │
│ │  PG  │ │  G   │ │  PG  │ │  G   │ │  PG  │ │  G   │ │  PG  │ │      │
│ └──────┘ └──────┘ └──────┘ └──────┘ └──────┘ └──────┘ └──────┘ └───   │
│  Ask      ▶ Watch  Asked    Ask      On its way                        │
│                                                                        │
│ New Videos ›                                                           │
│ ┌────────────┐ ┌────────────┐ ┌────────────┐ ┌────────────┐ ┌─────     │
│ └────────────┘ └────────────┘ └────────────┘ └────────────┘ └─────     │
│                                                                        │
│                  ┌──────────────────────────────────┐                  │
│                  │  ⌂ Home  ▤ Library  ✦ Discover  ⌕ │                  │
│                  └──────────────────────────────────┘                  │
└────────────────────────────────────────────────────────────────────────┘
```

Tapping a row's title (**Popular Movies ›**) pushes the page of everything in
that row: a paged grid of a Seerr row, every Youtarr video, or every channel. A Seerr title opens a full page
(pushed, like library detail), not a sheet.

### Discover On Apple TV

```text
┌──────────────────────────────────────────────────────────────────────────┐
│  plinx        Home   Library  [Discover]  Search   Settings              │
│                                                                          │
│  ( All )  ( Movies )  ( Shows )  ( Youtarr )                [ My asks ]  │
│                                                                          │
│  Popular Movies                                                          │
│  ┏━━━━━━━━┓ ┌────────┐ ┌────────┐ ┌────────┐ ┌────────┐ ┌───            │
│  ┃        ┃ │        │ │        │ │        │ │        │ │               │
│  ┃   PG   ┃ │   G    │ │   PG   │ │   G    │ │   PG   │ │               │
│  ┗━━━━━━━━┛ └────────┘ └────────┘ └────────┘ └────────┘ └───            │
│   Ask        ▶ Watch    Asked      On its way  Ask                       │
│                                                                          │
│  New Videos                                                              │
│  ┌──────────────┐ ┌──────────────┐ ┌──────────────┐ ┌──────              │
│  └──────────────┘ └──────────────┘ └──────────────┘ └──────              │
└──────────────────────────────────────────────────────────────────────────┘
```

Down from the shell header lands on the first chip; Down again lands on the
first card of the first row. A section title takes no focus on Apple TV, so each
rail ends with a **See all** card, a tile the size of the rail's cards standing
where the next card would, that opens the same page. Up from the first row returns to the chips, and Up
from the chips returns to the header, through the existing
`onRequestShellNavigationFocus` path. Search stays the Search tab.

The chips, the section titles and each rail's first card start on the content
edge (`LayoutMetrics.tvContentEdgeInset`); rails run on past the trailing
edge. A See all page has the pushed-page band (Back and the row's title) on
the same edge, and its grid fills both content edges. A Seerr row's page opens
with its first poster focused. Back holds the focus while the first titles
load, and keeps it when they arrive more than a second after the page opened
(see [UI testing](../development/ui-testing.md#tvos-focus-rules)).

### Seerr Title Page

```text
┌──────────────────────────────────────────────────────────────────────────┐
│  ( < Back )                   artwork through the Seerr image proxy,     │
│                               trailing side, faded in from the left      │
│                                                                          │
│  Robot Island                                                            │
│  2024 · 1 h 42 min · Animation · Family  (PG)                            │
│                                                                          │
│  ┏━━━━━━━━━━━━━━━━━━━━━━━┓                                               │
│  ┃  ✋ Ask a grown-up     ┃      focused by default                       │
│  ┗━━━━━━━━━━━━━━━━━━━━━━━┛                                               │
│                                                                          │
│  A robot washes up on a wild island and learns to ... (three lines)     │
│                                                                          │
│  More like this                                                          │
│  ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐                            │
└──────────────────────────────────────────────────────────────────────────┘
```

The page shows title, year, runtime or season count, the US certification that
let it through, genres, overview, cast names (no person pages, as upstream's
cast section already has no destination), and a lazily loaded, filtered
**More like this** row. It has no trailer, no ratings links, no "open in Plex",
no collection request, no 4K, no season picker and no episode list.

On Apple TV the page has the Plinx title page's layout, Back and backdrop
(the Apple TV title-page family in [branding](branding.md#media-detail-actions)):
the labeled Back on the content edge below the header, then the title, a
facts line in the Plinx title page's wording ("2 seasons") with the
certification as an outlined badge (`MediaFactsLine`), and the action, then
More like this under the Plinx title page's section title. The artwork comes
through the Seerr image proxy and shows only once it has loaded, on the
trailing side under the same leading fade and shade as the Plinx title page.
The action is focused when the page opens (Back while it loads, or when there
is nothing to press) and again when focus comes back down from the header. A
title that takes longer than a second to load leaves its Back focused
(`PlinxTVPageFirstFocus.handOffWindow`), so a Select meant for Back never
asks, watches or withdraws an ask.
Up from the action reaches Back, Up again the header (the shell's active
tab), and Menu goes back. iPhone and iPad keep the text facts line
("Seasons: 2").

The button follows the title's state:

| State | Button |
|---|---|
| Requestable | **Ask a grown-up** |
| This kid asked, pending | **Waiting for a grown-up** (disabled) and **Never mind** |
| Someone else asked, pending | **A grown-up is already checking** (disabled). Never shows who asked |
| Approved or processing | **On its way** (disabled) |
| Available and found in this profile's filtered library | **Watch**, which opens the library page |
| Declined | **Ask a grown-up** again |
| Seerr quota used up | **You've asked for a lot. Ask a grown-up later.** (disabled) |

Tapping **Ask a grown-up** shows one confirmation, then a short thank-you:

```text
┌──────────────────────────────────┐
│        Ask a grown-up?           │
│  We'll ask if you can watch      │
│  Robot Island.                   │
│                                  │
│   [ Yes, ask ]    [ Not now ]    │
└──────────────────────────────────┘
          then: "We asked! A grown-up will check."
```

A title Seerr reports as available but that the boundary can't find in this
profile's library (a hidden library, or a stricter library rating) is left out
of Discover entirely. Showing **Ask** for it would be confusing, and showing it
at all would hint at a hidden library.

### Unified Search

```text
┌──────────────────────────────────┐
│ Search                           │
│ ┌──────────────────────────────┐ │
│ │ ⌕ dinosaurs                  │ │
│ └──────────────────────────────┘ │
│ Watch Now                        │
│ ┌────┐ ┌────┐ ┌────┐ ┌──         │
│ └────┘ └────┘ └────┘ └──         │
│ Ask a Grown-Up                   │
│ ┌────┐ ┌────┐ ┌────┐ ┌──         │
│ └────┘ └────┘ └────┘ └──         │
│ Youtarr                          │
│ ┌────────┐ ┌────────┐ ┌──        │
│ └────────┘ └────────┘ └──        │
└──────────────────────────────────┘
```

- **Watch Now** is today's `PlinxSearchView` result, through `MediaServices`.
- **Ask a Grown-Up** is `SeerrCatalogService.search`, minus any title matched
  to a Watch Now result by TMDB ID (`MediaMatching`, as
  `FeaturedTrendingLoader.copies(of:)` does today).
- **Youtarr** is Youtarr search through `YoutarrExploreSafetyPolicy`.
- Each section loads on its own, an empty or failed section is hidden, and the
  order never changes, so library titles always come first.
- The Discover header's search button switches to the Search tab.
- On Apple TV the field spans the content edges, the section titles and each
  rail's first card start on the leading one, and every state shown in place
  of results (the empty-page prompt, loading, no results, an error, the
  typing prompt) stands centred in the space below the field. Before a query
  it is `PlinxStateView(.empty)` titled "What would you like to watch?"
  (string `search.placeholder.prompt`, identifier `search.prompt`).
- On iPhone and iPad every tab stays mounted, so the search field gives up its
  focus whenever Search leaves the screen (another tab, a page opened from the
  results, or the player): the keyboard never stays up over Discover or My
  asks (`PlinxSearchView`'s `isActive`).

### My Asks

One list for Seerr and Youtarr, grouped by the shared status (see
[Shared request status](#shared-request-status)): Ready to watch, On its way,
Waiting for a grown-up, Not this time. A ready Seerr title opens its library
page through the boundary; a ready Youtarr video opens as it does today. The
list refreshes only while visible and only while something is waiting, like
Youtarr's My Requests today.

On Apple TV, My asks has the pushed-page band (Back and "My asks") and its
list on the content edge. It opens with the first ask focused, or the ask
the child left last; Back holds the focus while the asks load and when there
are none, and Menu returns to Discover.

## Navigation

Rename `MainCoordinator.Tab.seerrDiscover` to `.discover`, a Plinx tab that
hosts both sources. Its one `NavigationStack` pushes typed routes:

```swift
enum DiscoverRoute: Hashable {
    case seerrTitle(SeerrTitleRef)
    case seerrRow(SeerrDiscoverRow)   // "See all"
    case youtarrChannel(YoutarrChannel.ID)
    case asks                         // My asks
}
```

Library titles reached through **Watch** push the existing
`MainCoordinator.Route.mediaDetail`. Delete `showSeerrMediaDetail(_:)` and
`showSeerrRequests()`, which push untyped Seerr values, and the upstream
`.discover` startup screen. That gives Seerr and Youtarr separate routes, which
is what the fork plan asks for before Seerr is enabled. The persisted startup
value `discover` falls back to Home, as it does today. Keep the tab mounted only
while active, as `YoutarrExploreTabContent` does, and keep it in
`resetAllToRoot()`, so a policy change pops it.

## Kid-Safety Model

### One Seerr User Per Profile

Plinx signs in to Seerr as the active profile, so every request is owned by
that kid's Seerr user. The identity is chosen from the profile's links, matching
Seerr's `mediaServerType`:

| Seerr's media server | Profile identity | Method |
|---|---|---|
| Plex | Plex Home user (`LinkedUser.plexHome`) other than the account owner | `POST /auth/plex` with that user's Home token from `/home/users/{uuid}/switch` |
| Jellyfin, Seerr 3.4.0 or later | Jellyfin account that is not a Jellyfin administrator | Quick Connect: Seerr `initiate` returns a code; Plinx authorizes the code on the kid's Jellyfin server with the kid's own token (`POST /QuickConnect/Authorize?code=`); Seerr `authenticate` sets the session |
| Either, as fallback | A Seerr local user the parent created for this kid | `POST /auth/local`; the parent enters the email and password once and Plinx keeps them in the Keychain for this profile |

Rules:

- **No owner fallback.** Seerr sign-in uses a new
  `SessionManager.seerrIdentity(for:)` that returns only the profile's own Home
  token or Jellyfin user. It never uses `activePlexToken`'s fallback to the
  account token (`SessionManager.swift:135`). A profile with no own identity
  gets no Seerr until a parent links a local user.
- **Sign in on every activation.** Plinx signs in when a profile becomes active
  and signs out (`POST /auth/logout`) when it stops being active. It is one
  request and needs nothing stored for Plex and Quick Connect.
- **No API key on the device.** Seerr's API key acts as the admin or as any user
  named in `X-API-User`. It is never stored or sent by Plinx.
- **No parent session on a kid's device.** Requesting "on behalf of" a kid with
  `userId` needs Manage Users and Manage Requests, and Seerr then auto-approves
  because the caller can manage requests. Plinx never does this.
- **Jellyfin passwords are not collected.** Before Seerr 3.4.0 the only
  Jellyfin route takes the kid's password, and Seerr then stores it as a local
  password. Plinx uses the local-user fallback instead.

### Sessions And Cookies

- Each profile activation builds its own `URLSession` from
  `URLSessionConfiguration.ephemeral`, which has its own in-memory cookie
  storage. Nothing Seerr-related touches `HTTPCookieStorage.shared`.
- Profile switch and sign-out: `POST /auth/logout` (best effort), then
  `invalidateAndCancel()`. The cookie is gone with the session.
- Removing a profile, its account or the Seerr server deletes the profile's
  Seerr link and any Keychain credential for it.
- `SeerrStore` stops being an app-wide object that hydrates at launch. It
  becomes the per-profile `SeerrProfileSession`, built where the active
  profile's `HomeViewModel` is built and rebuilt with `RootTabView`. The family
  keeps one Seerr base URL (key `strimr.seerr.baseURL`, kept per `AGENTS.md`).
- Only requests to the configured Seerr origin carry the cookie. Redirects to
  another origin are refused, as for Youtarr.

### What Parents See

The Seerr group of the **Requests** section in parent settings, next to Youtarr
(section 7 of the [settings structure](settings-structure.md), which lists Seerr
only once this flow ships):

```text
Settings › Requests › Seerr
  Server    http://seerr.local:5055        Seerr 3.5.0  ✓
  Posters   Image caching is off in Seerr. Turn it on to show posters.
  Profiles
    Mia   Signed in as "Mia" (Plex)          Request only  ✓
    Leo   Signed in as "Leo" (Jellyfin)      ⚠ Auto-approve: requests skip you
          [ Allow anyway ]  [ Sign in again ]  [ Sign out ]
    Sam   Not signed in: Seerr refused this Plex Home user
          [ Use a Seerr local account… ]
  Approve requests in Seerr ›                (opens Seerr; parent only)
```

For each profile: the Seerr display name and user type, the sign-in method, and
the permissions from `auth/me`, re-read at every sign-in. The recommended Seerr
setup is **Request** (or Request Movie and Request TV) only, so every request
waits for a parent.

| Seerr permission on the kid's user | Treatment |
|---|---|
| Admin | Blocked, no override. It means the profile resolved to the owner or an admin |
| Manage Requests, Manage Users, Manage Settings | Blocked until a parent taps **Allow anyway** for this profile and this Seerr user |
| Auto-Approve (any variant, including 4K) | Blocked until **Allow anyway**: requests would skip the parent |
| Auto-Request (any variant) | Blocked until **Allow anyway**: Seerr would request from the kid's Plex watchlist without Plinx |
| Request View | Warning: the user can list other family members' requests. Plinx still lists only the kid's own |
| Advanced Requests, 4K | Warning; Plinx never sends those options |
| No Request permission | Explained; Discover shows Seerr titles without the Ask button |

**Allow anyway** is stored per profile and Seerr user ID, and is cleared when
the user or its permissions change. Other things the section explains in plain
words: Seerr's version (3.4.0 or later is supported), image caching off,
local sign-in or new sign-in disabled when a method needs them, CSRF protection
on (not supported), and a server whose media server type doesn't match any of
the profile's links.

**Approvals in v1** happen in Seerr. The parent-only link opens Seerr in the
browser on iPhone and iPad. Apple TV has no browser, so it shows the address.
In-app approvals with a separate parent session stay in P8; upstream's
`SeerrManageRequestsViewModel` was deleted in step 5 and can be ported by hand
from upstream Strimr then.

### Certification Filtering

Seerr titles are not in the family's library and no parent has curated them, so
the rule is stricter than for library items.

A title is shown only when all of these hold:

1. It is a movie or a show. People and collections are dropped.
2. Its TMDB `adult` flag is not `true`. Movie results are dropped on the
   listing's own flag before any detail request. TV has no flag in Seerr (see
   [Not verified](#not-verified)).
3. Its US certification is known:
   - **Movie:** every non-empty `certification` in the `US` entry of
     `releases.results`, across all release types.
   - **Show:** the `rating` of the `US` entry of `contentRatings.results`.
4. No certification classifies as `.adultOnly` in `ContentRatingNormalizer`
   (NC-17, X, any 18+ age certificate).
5. At least one certification classifies as `.rated`. Values it can't read
   (`NR`, blank, another country's system) don't count. A title with none is
   hidden **even when the parent allows unrated content**: `allowUnrated` does
   not apply to Seerr.
6. Every recognized certification is within the ceiling for its own scale (TV
   ratings against the TV ceiling, movie ratings against the movie ceiling), as
   `ContentSafetyGate` judges library ratings. For a movie this means the
   strictest US certification wins.
7. The policy requires no label. Seerr titles carry none, so a label policy
   hides every Seerr title, which fails closed like library items.

Only US certifications are used, because Plinx's ceilings are US ratings and
`ContentRatingNormalizer` maps no other system. Other countries can come later
with tests and a parent-visible mapping, as the fork plan requires.

When the certification can't be fetched (network error, decoding error, 404),
the title is hidden. The downloaded file is judged again by the library
boundary on its own Plex or Jellyfin rating, so a Seerr decision never lets a
title play.

**Cache.** `SeerrCertificationStore` keeps, per Seerr origin, media type and TMDB
ID: the US certification strings, the adult flag and when they were fetched. It
keeps no titles, in the Caches directory on both platforms, capped at 5,000
entries like `SeriesRatingStore`. A known certification is refetched after
seven days; a title with no US certification yet (common for upcoming titles)
after one day; a failure after 30 seconds. The store keeps raw strings, not
decisions, so a policy change re-judges every cached title at once without a
network request.

**Cost.** Seerr listings carry no certification, so each uncached title needs
one detail request. A first visit to Discover can mean about 100 detail
requests (five rows of 20). To keep that bounded:

- judge cached titles at once, and fetch uncached ones four at a time;
- drop movie results flagged adult before fetching;
- pass `certificationCountry=US` and `certificationLte` (the movie ceiling) to
  `/discover/movies`, as a hint only; every result is still checked;
- show a row once it has four allowed titles, and fetch at most three pages per
  row to fill it to ten;
- load **More like this** only when the title page is opened.

**Policy changes.** A change bumps `ContentSafetyGate.revision`. Discover
re-judges from the cache and `resetAllToRoot()` pops a title page that may no
longer be allowed.

### Requests

The kid's request type can't carry what a kid must not send:

```swift
struct SeerrKidRequest: Equatable {
    let title: SeerrTitleRef
}
```

The raw service encodes it as `{ mediaId, mediaType, is4k: false, seasons }`.
It never sends `userId`, `serverId`, `profileId`, `rootFolder`, `tags`,
`languageProfileId` or `ignoreQuota`. For a show, `seasons` lists every season
that is not yet available or requested (season 0 only when Seerr's special
episodes setting is on), so the kid asks for the whole show and the parent can
trim it in Seerr.

Before sending, the safe wrapper re-judges the title from a certification no
older than a day, fetching it again if needed, and throws
`ContentSafetyError.blocked` without a network request when it fails. Seerr
itself never checks ratings on a request, so this is the only rating check
before a parent sees it.

Seerr's per-user quota is the anti-spam control. Parent settings show it and
suggest one (for example three movies and one show a week). The kid sees only
the friendly "You've asked for a lot" state.

A kid may cancel their own pending request (**Never mind**); Seerr allows a
requester to delete their own pending request and nothing else.

### No Trailers Or Outside Links

The kid title page drops the iOS trailer `Link`, the tvOS YouTube button, the
Rotten Tomatoes and IMDb URLs, `mediaUrl`, collection requests and person pages.
Kid UI never shows another family member's name from `mediaInfo.requests` or
`requestedBy`. The only external link in the feature is the parent-only
**Approve requests in Seerr** row.

### Artwork And Privacy

- Posters, backdrops and TVDB stills load only through Seerr's same-origin
  image proxy (`/imageproxy/tmdb/...`, `/imageproxy/tvdb/...`). The device never
  contacts `image.tmdb.org` or `artworks.thetvdb.com`, matching the Youtarr
  rule. When Seerr's image caching is off, cards draw a plain tile with the
  title, and parent settings explain how to turn it on.
- Artwork paths come only from titles that passed the gate.
- Nothing is collected. Seerr traffic goes only to the family's Seerr server.
  Plinx logs no response bodies or credentials. Seerr stores the kid's Plex
  token or a Jellyfin session on the family's own server, which the privacy
  page must say.
- App Transport Security stays as for Youtarr: local-network HTTP only.

## SeerrCatalogService

### Protocol

`PlinxApp/Core/Services/Protocols/SeerrCatalogService.swift`:

```swift
/// The family's Seerr server, as the active profile's Seerr user sees it.
@MainActor
protocol SeerrCatalogService: AnyObject {
    /// Version, media server type, image caching and request options. No titles.
    func instance() async throws -> SeerrInstance
    /// The signed-in Seerr user and its permissions.
    func currentUser() async throws -> SeerrUser
    func quota() async throws -> SeerrUserQuota
    func discover(_ row: SeerrDiscoverRow, page: Int) async throws -> SeerrTitlePage
    func search(query: String, page: Int) async throws -> SeerrTitlePage
    /// Throws `ContentSafetyError.blocked` through the safe wrapper for a blocked title.
    func title(_ ref: SeerrTitleRef) async throws -> SeerrTitleDetail
    func related(to ref: SeerrTitleRef, kind: SeerrRelatedKind, page: Int) async throws -> SeerrTitlePage
    /// The US certifications and adult flag of a title. Rating text only.
    func certification(of ref: SeerrTitleRef) async throws -> SeerrCertification
    /// Only the signed-in user's own requests (`requestedBy` is always the user's ID).
    func myRequests(page: Int) async throws -> SeerrRequestPage
    func ask(_ request: SeerrKidRequest) async throws -> SeerrRequestReceipt
    /// The user's own pending request.
    func cancel(requestID: Int) async throws
    /// Same-origin image proxy URL; `nil` when Seerr's image caching is off.
    func artworkURL(path: String, width: CGFloat?) -> URL?
}
```

`SeerrTitleRef` is `{ kind: .movie | .tv, tmdbID: Int }`, with no person case.
`SeerrDiscoverRow` is trending, popular movies, popular shows, upcoming movies
and upcoming shows. `SeerrTitlePage` keeps Seerr's page and total so the safe
wrapper can re-index pages after filtering, as the library wrappers do.

The raw implementation (`SeerrCatalogRepository`) wraps the existing
repositories and decodes the new fields: `adult`, `releases` and
`contentRatings` on `SeerrMedia`, and `cacheImages`, `mediaServerType`,
`localLogin` and `newPlexLogin` on `SeerrSettings`.

### Where It Plugs In

`SafeMediaServices` is per media server; Seerr is one server per family with
one user per profile. So Seerr gets a sibling wrapper, not a field on
`MediaServices`:

- `SeerrServices`, built by `SeerrProfileSession`, is the only way to get a
  catalog. Its initializer wraps the raw service in `SafeSeerrCatalogService`,
  the same way `MediaServices.init` applies `SafeMediaServices`, so no
  unfiltered Seerr catalog exists.
- `SafeSeerrCatalogService` (`PlinxApp/Core/Safety/`) uses
  `ContentSafetyGate.shared`, so it follows the same policy, revision and parent
  unlock as every library source.
- The gate gains `isAllowed(_ certification: SeerrCertification) -> Bool` and a
  parent-facing `decision(for:)` overload in `ContentSafetyGate+Seerr.swift`.
  They implement the rules above with a `SafetyInterceptor` built from the
  policy with `allowUnrated` forced off.
- `docs/architecture/strimr-integration.md` moves Seerr from "Outside the
  boundary" and "Dormant on purpose" into the boundary section.

### Reviewed Requirements

Add to `SafeMediaServices.reviewedRequirements`:

| `SeerrCatalogService` requirement | Treatment | How |
|---|---|---|
| `instance()` | passthrough | No titles |
| `currentUser()` | passthrough | No titles |
| `quota()` | passthrough | No titles |
| `discover(_:page:)` | filtered | Each title judged; pages re-indexed |
| `search(query:page:)` | filtered | Same |
| `title(_:)` | filtered | Throws `.blocked`; its seasons and related rows filtered |
| `related(to:kind:page:)` | filtered | Same as discover |
| `certification(of:)` | passthrough | Rating text the wrapper itself uses; no title |
| `myRequests(page:)` | filtered | Own requests only; each request's title judged, so a tighter policy hides old asks |
| `ask(_:)` | filtered | Refused before the network unless the title passes |
| `cancel(requestID:)` | passthrough | Own pending request only |
| `artworkURL(path:width:)` | passthrough | Draws only paths of titles that passed |

### Conformance Test

- Add the protocol file to `ProviderProtocolSources.allProtocolFiles`
  (`PlinxApp/UnitTests/SafeMediaServicesTests.swift:2466-2471`), so a new
  requirement fails `test_reviewedRequirementsMatchTheProviderProtocols` until
  it is classified.
- Add `test_everySeerrServiceIsReviewed`, the `SeerrServices` twin of
  `test_everyServiceMediaServicesStoresIsReviewed`.
- Add a `FakeSeerrCatalog` that returns, from every method, one allowed title
  (US PG movie) next to: R and TV-MA titles over the ceiling, a movie with only
  `NR`, a movie with only a non-US certification, an adult-flagged movie rated
  G, an NC-17 movie, a show with no US rating, and a title whose certification
  lookup fails. Register a content probe for every filtered requirement, so
  `test_blockedTitlesNeverLeaveTheBoundary` covers Seerr. The `ask(_:)` probe
  returns the IDs the fake received.
- New tests:
  - `test_seerrUncertifiedTitlesStayHiddenWhenUnratedIsAllowed`
  - `test_seerrAdultFlagHidesATitleWhateverItsCertification`
  - `test_seerrMovieIsJudgedOnItsStrictestUSCertification`
  - `test_seerrCertificationFailureHidesTheTitle`
  - `test_seerrPolicyChangeRejudgesCachedCertificationsWithoutFetching`
  - `test_seerrKidRequestCarriesNoAttributionOrAdvancedFields` (encodes the
    payload and asserts the keys)
  - `test_seerrRequestForABlockedTitleNeverReachesTheServer`
  - `test_seerrLabelPolicyHidesEverySeerrTitle`
  - `test_seerrRequestsListOnlyTheSignedInUsersOwn`
- `SeerrProfileSessionTests`: cookies don't cross profiles; switch and sign-out
  drop the session and call logout; a profile without its own identity never
  signs in with the owner's token; Admin blocks; Auto-Approve blocks until
  **Allow anyway**; changing the Seerr user clears the override.
- UI tests: kid title page has no trailer or link; Discover has no Seerr rows
  when the profile has no Seerr link; tvOS focus moves header, chips, rows and
  back.

## Shared Request Status

The fork plan asks Seerr and Youtarr to share one status model and UI. Add
`KidRequestStatus` in `PlinxApp/Views/Requests/` with one badge view and one
**My asks** list:

| Kid status | Seerr | Youtarr |
|---|---|---|
| Waiting for a grown-up | request pending | `pending` |
| On its way | request approved, media pending or processing; request completed while the media is still pending or processing | `approved`, `processing` |
| Ready to watch | media available or partially available, found in the filtered library | `completed` |
| Not this time | request declined | `rejected` |
| Something went wrong (a grown-up will check) | request failed | `failed` |
| Hidden | title now blocked by the policy; request completed but the media deleted or unknown (the title page offers Ask again) | `cancelled`, a video now blocked |
| Waiting for a grown-up | unknown status | `unknown(_)` |

## Decisions

1. **Layout.** (a) Movies, Shows and Videos sub-tabs; (b) one Discover page with
   chips and one mixed search. **Recommended: (b).**
2. **Navigation.** One Discover tab with typed routes per source, or two tabs
   (Explore for Youtarr, Discover for Seerr) with separate stacks.
   **Recommended: one tab, named Discover.**
3. **Unrated Seerr titles.** Never shown, or shown when the parent allows
   unrated content. **Recommended: never.** Seerr titles are uncurated, and
   requesting needs no unrated escape hatch.
4. **Movie certification.** Strictest recognized US certification across all
   release types, or theatrical only. **Recommended: strictest.**
5. **Sign-in when the profile's own identity fails** (managed Plex users, old
   Seerr with Jellyfin). A Seerr local user per kid with the credentials in the
   Keychain; or no Seerr for that profile. A parent session with `userId` and the
   API key with `X-API-User` are both ruled out above. **Recommended: local
   user fallback.**
6. **Minimum Seerr version.** Seerr 3.4.0 or later (Quick Connect, recent
   security fixes), or best effort for Overseerr and Jellyseerr.
   **Recommended: 3.4.0 or later**, with older servers shown as unsupported.
7. **Risky Seerr permissions.** Warn only; block with a per-profile override;
   or block outright. **Recommended: Admin blocked outright; Manage, Auto-Approve
   and Auto-Request blocked with an override; the rest warn.**
8. **Artwork.** Seerr's image proxy only (plain tiles when image caching is
   off), or TMDB directly. **Recommended: proxy only.**
9. **What a show request asks for.** The whole show (every missing season), the
   first missing season, or a kid season picker. **Recommended: whole show**;
   parents trim in Seerr.
10. **Certification country.** US only, or Seerr's discover region with a
    mapping. **Recommended: US only in v1.**
11. **Approvals.** A parent-only link to Seerr in v1, or in-app approvals now.
    **Recommended: link in v1, in-app in P8.**

## Implementation Plan

Each step lands with its tests and doc updates.

1. **Split navigation.** Rename the tab, add `DiscoverRoute`, delete the
   upstream Seerr push helpers and startup screen, keep Youtarr Explore working
   under the new tab.
2. **Per-profile Seerr session.** `SeerrProfileSession` with an ephemeral
   session, `seerrIdentity(for:)` without owner fallback, Plex, Quick Connect
   and local sign-in, logout on switch. Retire the launch-time `SeerrStore`
   hydration and shared-cookie sign-out.
3. **Protocol and boundary.** `SeerrCatalogService`, the raw repository and new
   model fields, `SeerrCertificationStore`, the gate's Seerr judgment,
   `SafeSeerrCatalogService`, `SeerrServices`, reviewed requirements and the
   conformance additions.
4. **Parent settings.** The Requests section: server, version and image-caching
   checks, per-profile link, permissions, overrides, quota, the approvals link.
5. **Kid Discover.** The Discover page and chips, the Seerr title page, the
   proxy image loader, the shared status model and My asks, tvOS focus. Delete
   the upstream Seerr discover, search, detail and request-sheet screens they
   replace.
6. **Unified search.** Three sections in the Search tab with TMDB matching.
7. **Turn it on.** Replace the sanitizer's Seerr switch with per-profile link
   gating. Update the integration doc, privacy and safety page, parent and Apple
   TV guides, and the fork plan status.
8. **Live verification** on a Seerr server: a managed Plex kid, a Plex Home
   kid with an email, a Jellyfin kid with Quick Connect, a local-user kid;
   attribution and pending status for each.

## Risks

- **Managed Plex kids may not sign in.** See [Not verified](#not-verified).
  Many families use managed users, so the local-user fallback may be the common
  path on Plex.
- **TV titles have no adult flag.** A show is judged on its US content rating
  alone. A family whose TV ceiling is TV-MA would see any TV-MA show.
- **First-load cost.** Around 100 detail requests on a cold cache, more while
  filling rows. TV can't be pre-filtered.
- **Requests made outside Plinx.** A kid with Seerr's web UI and the same login
  can request anything; Seerr doesn't check ratings. Parent approval is the
  backstop, which is why Auto-Approve is blocked.
- **CSRF protection.** With Seerr's CSRF option on, sign-in and requests likely
  fail. Plinx detects the failure and explains it rather than sending tokens.
- **Sparse rows.** Upcoming titles often have no US certification yet, so
  Coming soon may be thin or hidden.
- **Family-wide ceiling.** Today's policy is family-wide. If per-profile
  ceilings arrive, the Seerr judgment follows the gate's policy and needs no
  change, but the certification cache must stay policy-free, as designed.
- **Home hero trending.** `FeaturedTrendingLoader` reads trending through the
  active profile's `SeerrServices.catalog` (the safe wrapper) and finds library
  copies with `SeerrLibraryMatcher`, through the servers' filtered
  `MediaServices`; it no longer builds its own Seerr repository. The hero stays
  forced off, so nothing builds the loader today.

## Dependencies On The Other Designs

- **Settings.** The [settings structure](settings-structure.md) already
  reserves a Seerr group in its Requests section (section 7) and keeps Seerr
  request management out of Manage; its decision 10 hides Seerr until this flow
  ships. This page specifies that group's content. The settings design lists
  rating ceilings as shared by every profile on the device, which is what the
  certification rule judges against. The profile management sheet should show
  each profile's Seerr link state.
- **Visuals.** The badge states, rating chip and plain no-artwork tile should be
  part of the one shared media card (P7). Chips reuse `FilterChip`. The tab name
  and icon (Discover, sparkles) come from the visual design.
- **Youtarr.** The shared status model and My asks change Youtarr's request
  screens too.

## Sources

Seerr source, `develop` branch, read 2026-11-25:

- https://raw.githubusercontent.com/seerr-team/seerr/develop/server/routes/auth.ts
- https://raw.githubusercontent.com/seerr-team/seerr/develop/server/api/plextv.ts
- https://raw.githubusercontent.com/seerr-team/seerr/develop/server/routes/user/index.ts
- https://raw.githubusercontent.com/seerr-team/seerr/develop/server/entity/User.ts
- https://raw.githubusercontent.com/seerr-team/seerr/develop/server/models/Movie.ts
- https://raw.githubusercontent.com/seerr-team/seerr/develop/server/models/Tv.ts
- https://raw.githubusercontent.com/seerr-team/seerr/develop/server/models/Search.ts
- https://raw.githubusercontent.com/seerr-team/seerr/develop/server/api/themoviedb/interfaces.ts
- https://raw.githubusercontent.com/seerr-team/seerr/develop/server/api/themoviedb/index.ts
- https://raw.githubusercontent.com/seerr-team/seerr/develop/server/routes/discover.ts
- https://raw.githubusercontent.com/seerr-team/seerr/develop/server/routes/request.ts
- https://raw.githubusercontent.com/seerr-team/seerr/develop/server/entity/MediaRequest.ts
- https://raw.githubusercontent.com/seerr-team/seerr/develop/server/lib/permissions.ts
- https://raw.githubusercontent.com/seerr-team/seerr/develop/server/lib/settings/index.ts
- https://raw.githubusercontent.com/seerr-team/seerr/develop/server/index.ts
- https://raw.githubusercontent.com/seerr-team/seerr/develop/server/routes/index.ts
- https://raw.githubusercontent.com/seerr-team/seerr/develop/server/routes/imageproxy.ts
- https://raw.githubusercontent.com/seerr-team/seerr/develop/server/middleware/auth.ts
- https://raw.githubusercontent.com/seerr-team/seerr/develop/server/constants/media.ts
- https://raw.githubusercontent.com/seerr-team/seerr/develop/server/constants/server.ts

Other sources:

- Seerr release announcement: https://docs.seerr.dev/blog/seerr-release/
- Seerr v3.4.0 release notes: https://newreleases.io/project/github/seerr-team/seerr/release/v3.4.0
- Overseerr models: https://raw.githubusercontent.com/sct/overseerr/develop/server/models/Movie.ts,
  https://raw.githubusercontent.com/sct/overseerr/develop/server/models/Tv.ts
- Jellyfin Quick Connect: https://raw.githubusercontent.com/jellyfin/jellyfin/master/Jellyfin.Api/Controllers/QuickConnectController.cs
- TMDB: https://developer.themoviedb.org/reference/movie-release-dates,
  https://developer.themoviedb.org/reference/discover-movie,
  https://developer.themoviedb.org/reference/discover-tv
- express-session: https://github.com/expressjs/session#name
