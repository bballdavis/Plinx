# Settings Structure

Design date: 2026-11-25, on `feat/strimr-hard-fork` at `21904d7`. The owner
accepted every recommendation below as written. Build status is under
[Implementation order](#implementation-order). It designs one settings
structure for iPhone, iPad and
Apple TV, and the parent **Manage** area that the
[hard-fork plan](../maintenance/strimr-hard-fork-plan.md) lists as P6, "next
up". Where the design needs an owner decision, it lists the options with a
recommendation under [Owner decisions](#owner-decisions).

Paths are relative to the repository root. `path:line` points at the branch
working tree; `ref:path` points at another commit.

## Rules this design keeps

- **Every setting stays behind the parental gate.** Opening Settings locks the
  gate first (`PlinxApp/Views/Root/RootTabView+Shell.swift:371-379`), the
  Settings container shows `ParentalGateView` until
  `ParentalAccessCoordinator` is unlocked (`RootTabView+Shell.swift:68-87` on
  iPhone and iPad, `:119-153` on Apple TV,
  `PlinxApp/Views/Settings/PlinxSettingsView.swift:28-34`), closing Settings
  locks it again (`PlinxApp/Views/RootTabView.swift:262-266`), and
  `PlinxSettingsAccessLease` relocks when Settings is torn down without
  closing (`PlinxApp/Views/Settings/PlinxSignOut.swift:66-86`). The new
  layouts keep one gated container and one lease for the whole tree, so
  switching sections never drops or re-asks the gate.
- **Destructive actions ask for confirmation.** Log Out, removing an account,
  deleting media or downloads, clearing storage and removing a service
  configuration each confirm first.
- **Manage's delete, unmatch and empty trash ask for a fresh PIN every time**,
  enforced below the views, and fail closed when no PIN is set. See
  [The fresh-PIN rule](#the-fresh-pin-rule).
- **No external links in kid-facing UI.** Source, privacy and support links
  appear only in About and legal, inside Settings.
- **Zero collection.** Settings adds no analytics or remote calls. Anything the
  layouts remember (the last section, for example) stays in local preferences.
- **Fail closed.** Missing rights, an unreachable server, a missing PIN or an
  unreadable Keychain hide or refuse an action; they never widen access.

## What is there today

The fork plan says settings already use one Plinx tree. That is true at the
root: `PlinxSettingsView` is the only Settings root on both platforms, and
upstream's `SettingsView`, `SettingsCategory` and tvOS settings columns are
deleted. The tree has these gaps:

1. **The two platforms list sections in different orders.** iPhone and iPad:
   content, appearance, downloads, ratings, audio safety, player, touch
   protection, accounts, legal, Log Out (`PlinxSettingsView.swift:152-171`).
   Apple TV: content, appearance, ratings, audio safety, player, PIN,
   accounts, about, Log Out (`:507-748`).
2. **Apple TV lost upstream's split layout.** It is one long vertical list
   built from private row types (`PlinxSettingsView.swift:840-1076`). The
   upstream sidebar and detail column were deleted after the absorb and can be
   recovered from
   `32d0881:PlinxApp/Platform/tvOS/Settings/SettingsView.swift`,
   `SettingsNavigation.swift` and `SettingsList.swift`.
   `docs/architecture/strimr-integration.md` still says `Platform/` holds
   "settings sections".
3. **Two account screens.** iPhone and iPad use the absorbed
   `AccountsSettingsView`; Apple TV uses a Plinx copy because it had no
   settings focus system (`PlinxApp/Views/Settings/PlinxAccountsSettingsView.swift:14-17`, `:30-147`).
4. **Three library lists.** Visible libraries (`VisibleLibrariesView`), the
   Recommended rows of each library (`LibraryViewsSettingsView`) and the
   Recently Added libraries on Home (`HomeScreenSettingsView`) each list the
   libraries again.
5. **Profiles are not reachable from Settings directly.** `ProfilesSettingsView`
   opens only from the profile picker's management sheet
   (`PlinxApp/Views/Auth/ProfileSwitcherView.swift:150-167`,
   `ProfileSwitcherView+tvOS.swift:128-141`). Settings offers only "Switch
   profile", which opens the picker.
6. **No Manage entry.** No parent path reaches the Manage menu or the library
   Manage actions on either platform (fork plan, What remains, P6).
7. **Two destructive actions skip confirmation.** Youtarr's Remove
   (`PlinxApp/Views/Settings/Youtarr/YoutarrSettingsView.swift:221`, `:316`)
   and the per-download delete in Manage Downloads
   (`PlinxApp/Views/Downloads/PlinxDownloadsGridView.swift:783-790`).
8. **Dead or stale pieces.** `AccountPreferencesViewModel` has no view (its
   upstream view was deleted). Most upstream `InterfaceSettings` fields have no
   UI (`PlinxApp/Core/Models/AppSettings.swift:616-655`). The
   `SettingsDownloadsView` header still mentions "the absorbed
   `SettingsView`".
9. **Recommended-row settings are keyed by the plain library id**
   (`PlinxApp/Views/Settings/LibraryViewsSettingsView.swift:94`, `:126`, `:163`,
   `:195`; `PlinxApp/Adapters/SettingsManager+LibraryViews.swift:10-40`), so
   two servers with a library id `1` share one setting. Home settings already
   moved to `LibraryIdentity.stableKey` (`HomeScreenSettingsView.swift:5-22`).
10. **About links do nothing on Apple TV.** `tvExternalLink` wraps `Link`
    (`PlinxSettingsView.swift:762-772`), and Apple TV has no browser.

### Screens

| Screen | File | Reached from | Platforms |
|---|---|---|---|
| Settings root | `PlinxApp/Views/Settings/PlinxSettingsView.swift` | Settings action in the tab bar or shell header | All |
| Visible libraries | `PlinxApp/Views/Settings/VisibleLibrariesView.swift` | Root | All |
| Home screen | `PlinxApp/Views/Settings/HomeScreenSettingsView.swift` | Root | All |
| Library views, per-library Recommended rows | `PlinxApp/Views/Settings/LibraryViewsSettingsView.swift` | Root | All |
| Youtarr | `PlinxApp/Views/Settings/Youtarr/YoutarrSettingsView.swift` | Root | All |
| Appearance, accent color | `PlinxApp/Views/Settings/AccentColorSettingsView.swift` | Root | All |
| Downloads | `PlinxApp/Views/Settings/SettingsDownloadsView.swift` | Root | iPhone, iPad |
| Storage | `PlinxApp/Core/Offline/Views/SettingsStorageView.swift` | Root | iPhone, iPad |
| Playback, Audio, Subtitles | `PlinxApp/Views/Settings/PlinxPlaybackSettingsView.swift` | Root | All |
| Parental PIN | `PlinxApp/Views/Settings/SetPinView.swift` | Root | All |
| Accounts and servers | `PlinxApp/Core/Features/Settings/AccountsSettingsView.swift` (iPhone, iPad), `PlinxApp/Views/Settings/PlinxAccountsSettingsView.swift` (Apple TV) | Root | All |
| Server detail | `PlinxApp/Core/Features/Settings/ServerDetailView.swift` | Accounts and servers | All |
| Profile picker (Switch profile) | `PlinxApp/Views/Auth/ProfileSwitcherView.swift`, `ProfileSwitcherView+tvOS.swift` | Root (sheet) | All |
| Manage profiles, profile detail | `PlinxApp/Core/Features/Profiles/ProfilesSettingsView.swift`, `ProfileDetailView.swift`, `BorrowConnectionView.swift` | Profile picker only | All |
| Open-source licenses | `PlinxApp/Views/Settings/PlinxLicensesSettingsView.swift` | Root | All |
| Manage Downloads | `PlinxDownloadsManageView` in `PlinxApp/Views/Downloads/PlinxDownloadsGridView.swift:674` | Downloads tab, own gate (`:166-177`) | iPhone, iPad |

Shared pieces: `PlinxSettingsChrome.swift` (surface, tvOS row and toggle
styles, Menu-press coordinator), `PlinxSettingsControls.swift`
(`PlinxSettingsChoice`, `PlinxSettingsToggle`), `PlinxSignOut.swift`,
`SettingsViewModel` (playback and subtitle bindings),
`SubtitleAppearancePreview`, `AudioDelaySettingsRow`.

Player menus (`PlinxApp/Platform/iOS/Player/Controls/PlaybackSettingsView.swift`,
`PlinxApp/Platform/tvOS/Player/Controls/PlayerSettingsMenuView.swift`, the
subtitle appearance panel) are session controls a child can reach during
playback. They are not part of the Settings tree, and this design does not
move them. The in-player subtitle panel writes the same values as the
Subtitles section.

### How a setting applies

Settings apply at different scopes today, and no screen says which. Each
section footer in the new structure names the scope.

| Scope | Settings | Storage |
|---|---|---|
| Every profile on this device | Rating ceilings, unrated content, maximum volume, player, subtitles, downloads, appearance, Home rows, Recommended rows, touch lock | `@AppStorage` (`PlinxApp/App/PlinxApp.swift:68-89`), `SettingsManager` (`strimr.settings`), Home keys (`HomeScreenSettingsView.swift:24-41`) |
| The active profile | Visible libraries, which servers the profile uses | `LibraryPreferences` per profile (`VisibleLibrariesView.swift:5-9`), profile links |
| The device | Parent PIN | Keychain (`PlinxApp/App/ParentalAccessCoordinator.swift:10-29`) |
| The account on the server | Server rights, server custom address | Provider (`ServerDetailView.swift`) |

## Information architecture

Ten sections, in this order. The starting outline had nine; Appearance is
added as its own section (see [decision 1](#1-where-appearance-goes)).

| # | Section | Identifier | iPhone and iPad | Apple TV | What it holds |
|---|---|---|---|---|---|
| 1 | Kids and content | `settings.section.kids` | Yes | Yes | Rating ceilings, unrated content, libraries and visibility, Home rows, navigation |
| 2 | Playback and audio | `settings.section.playback` | Yes | Yes | Volume cap, bedtime timer, autoplay, watching outside Plinx, skipping, controls, timeline, audio, theme music, advanced playback |
| 3 | Subtitles | `settings.section.subtitles` | Yes | Yes | Subtitle appearance and behavior |
| 4 | Appearance | `settings.section.appearance` | Yes | Yes | Accent color, button size, artwork, animations |
| 5 | Downloads and storage | `settings.section.downloads` | Yes | No | Download rules, quality, storage, Manage Downloads |
| 6 | Accounts and servers | `settings.section.accounts` | Yes | Yes | Plex accounts, Jellyfin servers, servers per profile, profiles, Log Out |
| 7 | Requests | `settings.section.requests` | Yes | Yes | Youtarr; Seerr in Debug builds until the Seerr kid flow (P5) ships |
| 8 | Manage | `settings.section.manage` | Yes | Yes | Server and library actions and title Manage actions for servers this account manages |
| 9 | Parental controls | `settings.section.parental` | Yes | Yes | Parent PIN, touch lock |
| 10 | About and legal | `settings.section.about` | Yes | Yes | Version, licenses and Strimr attribution, source, privacy, support |

One `SettingsSection` enum owns the order, titles, symbols, identifiers and
visibility rules for every platform. A section is listed only when it has
content on the platform: Downloads and storage never appears on Apple TV.
Manage follows [decision 4](#4-manage-with-no-manageable-server).

### 1. Kids and content

- **Ratings** (every profile)
  - Movies up to (picker)
  - TV up to (picker)
  - Hide unrated content (toggle, default on)
  - Footer: adult-only ratings are never shown; episodes follow their show.
- **Libraries** (one row opening the merged Libraries page)
  - Show Collections (toggle, every profile)
  - One row per library of the active profile, with a Show toggle (this
    profile) and a drill-down to that library's **Recommended rows** (show
    and order, every profile). Libraries without a Recommended tab show only
    the toggle.
- **Home** (one row opening the Home page; every profile)
  - Combine movies and TV
  - Row order (Continue Watching, My Favorites, Recently Added rows, Other
    Videos)
  - Recently Added libraries (only libraries visible to this profile)
- **Navigation** (iPhone and iPad only: the Apple TV shell always shows
  Search, so the section is not on Apple TV)
  - Show Search in the main navigation

### 2. Playback and audio

- **Limits**
  - Maximum volume (slider on iPhone and iPad; minus and plus on Apple TV)
  - Bedtime timer (default sleep timer)
  - Play next episode (autoplay)
  - Footer: the cap affects only the Plinx player and is not hearing
    protection.
- **Watching outside Plinx** (iPhone and iPad)
  - Picture in Picture, Background audio (both off by default), with the
    existing footer.
- **Skipping**: Skip intros, Skip credits
- **Controls**: Rewind, Fast-forward, Double-tap to seek (iPhone and iPad),
  Auto-rotate video (iPhone)
- **Timeline**: Chapters, Skip segments, End time, Scrub thumbnails
- **Audio**: Night mode, Dialogue boost, Remember track selections, Theme
  music on detail pages (new: Off, Low, Medium, High; default Off, per the
  fork plan's "Theme music: parent toggle")
- **Advanced playback** (one row opening a subpage)
  - Streaming quality, Read-ahead, Lossless audio, Spatial audio (when
    available), Audio delay (iPhone and iPad today; revisit on Apple TV once
    the split layout hosts its stepper)

The kid-relevant limits come first; the technical options move one level
down so the first screen stays short on iPhone and in the Apple TV detail
column.

### 3. Subtitles

- Preview
- Size, Color, Weight, Background, Edge, Position, Bottom margin (when shown),
  Brightness
- Styled subtitles (ASS), Show subtitles after skipping back
- Reset subtitle appearance

### 4. Appearance

- Accent color (opens the color picker)
- Button size
- Library artwork: Refresh artwork, Banner artwork count
- Playful animations

### 5. Downloads and storage (iPhone and iPad)

- **Downloads**: Download over Wi-Fi only, Download quality
- **Storage**: downloads, pinned and cache sizes; Offline cache limit; Clear
  offline cache (confirm); Delete other profiles' downloads (confirm)
- **Manage Downloads** (opens `PlinxDownloadsManageView` inside the
  Settings stack, so it shares the Settings gate instead of its own)

### 6. Accounts and servers

- **Accounts**: one group per Plex account or Jellyfin server
  - Each server: Use for this profile (toggle), status, and a detail page
    (status, connection, custom address for Plex)
  - Reconnect (when the token was revoked)
  - Remove account (confirm; on iPhone and iPad, also asks whether to keep the
    account's downloads)
- **Add a Plex account or Jellyfin server**
- **Profiles**
  - Switch profile (opens the profile picker)
  - Manage profiles (opens `ProfilesSettingsView` directly: profiles, add a
    profile, Ask on launch; profile detail: name, profile PIN, connections,
    watchlist account, Delete profile with confirmation)
- **Log Out** (confirm), last in the section

### 7. Requests

- **Youtarr**: connection, additional header, Save, Test, Show Videos in
  Discover toggle,
  Remove (adds a confirmation)
- **Seerr**: listed in every build now that the Seerr kid flow ships (see
  [decision 10](#10-seerr-before-the-kid-flow)), never in the sample library (`RequestsSettingsGroup.isSeerrListed`). The group is
  built ([Seerr in Discover](seerr-discover.md), step 4): a **Seerr** link
  (`SeerrSettingsView`) to the server address, its version and media server,
  plain notes on Seerr settings that matter for kids (image caching off,
  password sign-in off, new Plex sign-in off, an unsupported version or media
  server), each profile's link with the Seerr user it resolves to, its
  permissions with Allow anyway and Stop allowing, its request limits and a
  Seerr local user, the parent-only **Approve Requests in Seerr** link, and
  Remove (with a confirmation). While `seerrKidRequestsInRelease` is `false`,
  Debug builds add the **Seerr requests (preview)** switch, off by default;
  no build shows it while the constant is `true`. Seerr request management
  stays out of Manage.

### 8. Manage

Specified under [Manage](#manage).

### 9. Parental controls

- **Parent PIN**: set, change, remove (changing and removing need the current
  PIN). Changing checks the current PIN at its first step, against the gate's
  shared lockout, without unlocking anything; a failed save says the PIN was
  not changed and keeps the old one (`SetPinFlow`, `SetPinFlowTests`). The
  footer says that without a PIN the gate uses the math challenge, and that
  Manage's delete, unmatch and empty trash need a PIN.
- **Touch lock** (iPhone and iPad)

### 10. About and legal

- Version and build (new; upstream's `AppInfo` was deleted)
- Open-source licenses (Plinx GPL-3.0, Strimr GPL-3.0, dependencies)
- Plinx source, Strimr source
- Privacy policy, Support
- On Apple TV, the four links become information rows that show the address
  as text, because tvOS cannot open them.

## Layouts

All three layouts render the same section content views. Only the shell
differs.

```text
SettingsSection (order, title, symbol, identifier, visibility)
        |
PlinxSettingsView (gate, access lease, demo rules)
        |
   +----------------+-------------------+--------------------+
   | iPhone         | iPad              | Apple TV           |
   | compact width  | regular width     |                    |
   | section menu   | NavigationSplit-  | upstream split     |
   | + List         | View sidebar      | (sidebar, detail   |
   |                | + detail List     | column, pages)     |
   +----------------+-------------------+--------------------+
        |
Section content views (one per section, shared rows)
```

iPad in compact width (Split View or Slide Over) uses the iPhone layout.

### iPad: sidebar of sections

```text
+--------------------------+---------------------------------------------+
| (<) Settings             | Kids and content                            |
|                          |                                             |
|  [*] Kids and content    |  RATINGS                                    |
|  [ ] Playback and audio  |  Movies up to                         PG  > |
|  [ ] Subtitles           |  TV up to                          TV-Y7  > |
|  [ ] Appearance          |  Hide unrated content                 [on]  |
|  [ ] Downloads & storage |  Applies to every profile on this iPad.     |
|  [ ] Accounts & servers  |                                             |
|  [ ] Requests            |  LIBRARIES                                  |
|  [ ] Manage              |  Libraries                     4 of 5 on  > |
|  [ ] Parental controls   |                                             |
|  [ ] About and legal     |  HOME                                       |
|                          |  Home rows                                > |
|                          |                                             |
|                          |  NAVIGATION                                 |
|                          |  Show Search in main navigation      [off]  |
+--------------------------+---------------------------------------------+
```

- `NavigationSplitView` with the section list as the sidebar and a
  `NavigationStack` per section in the detail column. Drill-downs (Libraries,
  Home rows, a server, Manage pages) push inside the detail column; choosing
  another section resets that column.
- The way out is the Back button `(<)` before the title in the header
  (`settings.close`, labeled Back); it closes Settings and relocks the gate.
  There is no second close control. The gate in the iPad cover shows the same
  Back button in the same top-leading place. Apple TV has no button: Menu
  leaves.
- Presentation follows [decision 2](#2-ipad-presentation).

### iPhone: section menu at the top

```text
+------------------------------------+
| (<) Settings                       |
| +--------------------------------+ |
| | Kids and content             v | |   <- settings.sectionMenu
| +--------------------------------+ |
|                                    |
| RATINGS                            |
| Movies up to                  PG > |
| TV up to                   TV-Y7 > |
| Hide unrated content         [on]  |
| Applies to every profile.          |
|                                    |
| LIBRARIES                          |
| Libraries             4 of 5 on >  |
| ...                                |
+------------------------------------+

Menu open:
+------------------------------------+
| +--------------------------------+ |
| | v  Kids and content            | |
| |    Playback and audio          | |
| |    Subtitles                   | |
| |    Appearance                  | |
| |    Downloads and storage       | |
| |    Accounts and servers        | |
| |    Requests                    | |
| |    Manage                      | |
| |    Parental controls           | |
| |    About and legal             | |
| +--------------------------------+ |
+------------------------------------+
```

- A full-width `Menu` button under the header shows the current section's
  symbol and title and lists every section with its symbol. Choosing one
  replaces the content and pops any drill-down.
- Drill-downs push inside the same `NavigationStack`. While a drill-down is
  open, the menu button is replaced by the system Back button and the page
  title, so the menu never jumps sections from a subpage.
- The menu is a regular `Menu`, so VoiceOver reads it as a pop-up button with
  the selected section as its value.
- The first section shown follows [decision 3](#3-first-section-shown).

### Apple TV: upstream's split layout

```text
+------------------------------------------------------------------------+
|  Plinx    Home   Library   Search   Discover                 [Settings]|
+------------------------------------------------------------------------+
| Settings                     |  Kids and content                       |
|                              |                                         |
| |Kids and content            |  Ratings                                |
|  Playback and audio          |  [ Movies up to                  PG  > ] |
|  Subtitles                   |  [ TV up to                   TV-Y7  > ] |
|  Appearance                  |  [ Hide unrated content         On    ] |
|  Accounts and servers        |  Applies to every profile.               |
|  Requests                    |                                         |
|  Manage                      |  Libraries                              |
|  Parental controls           |  [ Libraries               4 of 5 on > ] |
|  About and legal             |  ...                                    |
+------------------------------------------------------------------------+

Subpage, with breadcrumb:
| Settings                     |  (<)  Kids and content > Libraries      |
|  ...                         |       Libraries                          |
|                              |  [ Show Collections             Off   ] |
|                              |  [ Movies          On                > ] |
```

Restore upstream's split from `32d0881`
(`PlinxApp/Platform/tvOS/Settings/SettingsView.swift`,
`SettingsNavigation.swift`, `SettingsList.swift`) and adapt it:

- **Sidebar of `SettingsSection`**, not upstream's `SettingsCategory`, with
  the debounced preview (150 ms) and the focus gates on the divider that keep
  focus from landing on the geometrically nearest row.
- **Pages push inside the detail column** with upstream's
  `SettingsNavigation` (per-section page stacks, remembered control focus and
  scroll offsets, breadcrumb). This replaces `NavigationLink` destinations and
  `PlinxSettingsNavigationCoordinator`.
- **Choices use upstream's `SettingsPicker`** pushing an options page; this
  replaces `TvRatingChooser` and the tvOS branch of `PlinxSettingsChoice`.
- **Plinx look**: the sidebar and rows take the Plinx focus surface
  (`PlinxFocusSurfaceStyle.tvSettings`) and ambient background instead of
  upstream's white focus fill, and the layout sits below the persistent shell
  header (`PlinxTVShellMetrics.contentClearance`). Every row stands on one
  plate (`PlinxSettingsRowPlate`: `surfaceSubtle`, `Radius.row`, at least 76
  points tall, content 22 points in). A button row draws it through its
  button style; a row whose own controls take focus draws it with
  `plinxSettingsControlRow()`, so Maximum Playback Level's minus and plus,
  Appearance's Button size and Banner artwork count steppers and Home
  screen's section-order rows (Move Up and Move Down) match the rows around
  them, and the plate never takes focus. The split ignores the horizontal
  safe area and pads by `LayoutMetrics.tvContentEdgeInset` (80) itself:
  sidebar plates start at 80 points under the shell's Settings title, detail
  rows end 80 points from the trailing edge, and the detail title,
  breadcrumb, Back and section headers start on the detail column's leading
  edge, in line with its rows. Each column's scroll view reaches past its
  column for the focus glow, so no row is clipped or inset.
- **Remote rules** (from `docs/development/ui-testing.md`): Up from the first
  sidebar row reaches the selected Settings header action; Down from the
  header returns to the selected sidebar row. Menu on a subpage pops one page;
  Menu at a section's first page moves focus to the sidebar; Menu in the
  sidebar closes Settings and relocks the gate. Closing goes through the
  shell's `closeSettings()`, not upstream's `dismiss()`. There is still no X
  control on Apple TV.
- **Accounts and profiles** use upstream's focus modifiers
  (`settingsFocus`), which removes the reason for the separate tvOS
  `PlinxAccountsSettingsView`.

## Settings map

Actions: **Keep** (same screen, new place), **Merge** (folded into another
screen), **Move** (new entry point), **Add**, **Hide** (stored but never
shown).

| Setting | Today (screen, file) | New section and group | Action |
|---|---|---|---|
| Movies up to | Root, `PlinxSettingsView.swift:261-269`, tvOS `:558-574` | Kids and content, Ratings | Keep |
| TV up to | Root, `PlinxSettingsView.swift:271-279`, tvOS `:576-592` | Kids and content, Ratings | Keep |
| Exclude unrated | Root, `PlinxSettingsView.swift:281-287` | Kids and content, Ratings (labeled "Hide unrated content") | Keep |
| Visible libraries | `VisibleLibrariesView.swift` | Kids and content, Libraries | Merge with Library views |
| Show Collections | `LibraryViewsSettingsView.swift:11-26` | Kids and content, Libraries | Merge |
| Recommended rows per library | `LibraryViewsSettingsView.swift:78-250` | Kids and content, Libraries, each library | Merge; key by `LibraryIdentity.stableKey` |
| Combine movies and TV | `HomeScreenSettingsView.swift:96-107` | Kids and content, Home | Keep |
| Home row order | `HomeScreenSettingsView.swift:110-164` | Kids and content, Home | Keep |
| Recently Added libraries | `HomeScreenSettingsView.swift:167-187` | Kids and content, Home | Keep |
| Show Search in main navigation | Root, `PlinxSettingsView.swift:205-211` | Kids and content, Navigation (iPhone and iPad; Apple TV always shows Search) | Keep |
| Maximum volume | Root, `PlinxSettingsView.swift:297-327`, tvOS `:601-618` | Playback and audio, Limits | Move |
| Play next episode | `PlinxPlaybackSettingsView.swift:33-40` | Playback and audio, Limits | Keep |
| Default sleep timer | `PlinxPlaybackSettingsView.swift:42-49` | Playback and audio, Limits ("Bedtime timer") | Keep |
| Picture in Picture | `PlinxPlaybackSettingsView.swift:110-115` | Playback and audio, Watching outside Plinx | Keep |
| Background audio | `PlinxPlaybackSettingsView.swift:116-121` | Playback and audio, Watching outside Plinx | Keep |
| Skip intros, Skip credits | `PlinxPlaybackSettingsView.swift:56-69` | Playback and audio, Skipping | Keep |
| Rewind, Fast-forward | `PlinxPlaybackSettingsView.swift:71-88` | Playback and audio, Controls | Keep |
| Double-tap to seek | `PlinxPlaybackSettingsView.swift:90-97` | Playback and audio, Controls | Keep |
| Auto-rotate video | `PlinxPlaybackSettingsView.swift:102-109` | Playback and audio, Controls | Keep |
| Chapters, skip segments, end time, scrub thumbnails | `PlinxPlaybackSettingsView.swift:127-147` | Playback and audio, Timeline | Keep |
| Streaming quality | `PlinxPlaybackSettingsView.swift:149-160` | Playback and audio, Advanced playback | Move down a level |
| Read-ahead | `PlinxPlaybackSettingsView.swift:162-173` | Playback and audio, Advanced playback | Move down a level |
| Night mode, Dialogue boost | `PlinxAudioSettingsView`, `PlinxPlaybackSettingsView.swift:199-222` | Playback and audio, Audio | Merge Audio page into section |
| Remember track selections | `PlinxPlaybackSettingsView.swift:225-229` | Playback and audio, Audio | Merge |
| Lossless audio, Spatial audio | `PlinxPlaybackSettingsView.swift:230-241` | Playback and audio, Advanced playback | Merge |
| Audio delay | `PlinxPlaybackSettingsView.swift:246-254` (iPhone, iPad) | Playback and audio, Advanced playback | Merge |
| Theme music volume | No UI; `InterfaceSettings.themeMusicVolume`, default Off | Playback and audio, Audio | Add |
| Subtitle appearance (8 choices), preview | `PlinxSubtitleSettingsView`, `PlinxPlaybackSettingsView.swift:262-336` | Subtitles | Keep |
| Subtitle brightness | `PlinxPlaybackSettingsView.swift:338-348` | Subtitles | Keep |
| Styled ASS, Show after skip back | `PlinxPlaybackSettingsView.swift:350-361` | Subtitles | Keep |
| Reset subtitle appearance | `PlinxPlaybackSettingsView.swift:363-370` | Subtitles | Keep (see [destructive actions](#destructive-actions)) |
| Accent color | `AccentColorSettingsView.swift:220-260` | Appearance | Keep |
| Button size | `AccentColorSettingsView.swift:75-127` | Appearance | Keep |
| Refresh library artwork, banner artwork count | `AccentColorSettingsView.swift:130-189` | Appearance, Library artwork | Keep |
| Playful animations | `AccentColorSettingsView.swift:192-204` | Appearance | Keep |
| Download over Wi-Fi only | `SettingsDownloadsView.swift:13-24` | Downloads and storage, Downloads | Keep |
| Download quality | `SettingsDownloadsView.swift:26-46` | Downloads and storage, Downloads | Keep |
| Storage sizes, cache limit, clear cache, delete other downloads | `SettingsStorageView.swift` | Downloads and storage, Storage | Keep |
| Manage Downloads | `PlinxDownloadsGridView.swift:674` (Downloads tab) | Downloads and storage | Move (add entry; keep the tab entry) |
| Accounts: servers per profile, server detail, custom address, reconnect, remove, add | `AccountsSettingsView.swift`, `PlinxAccountsSettingsView.swift`, `ServerDetailView.swift` | Accounts and servers, Accounts | Merge the two account screens |
| Switch profile | Root, `PlinxSettingsView.swift:401-410` | Accounts and servers, Profiles | Keep |
| Manage profiles, Ask on launch, profile detail | `ProfilesSettingsView.swift`, `ProfileDetailView.swift` (profile picker only) | Accounts and servers, Profiles | Move (add a direct entry) |
| Log Out | Root, `PlinxSettingsView.swift:482-501`, tvOS `:713-727` | Accounts and servers, last row | Move |
| Youtarr | Root, `PlinxSettingsView.swift:197-204` | Requests | Move |
| Parental PIN | Root, `SetPinView.swift` | Parental controls | Keep |
| Touch lock | Root, `PlinxSettingsView.swift:364-388` (iPhone, iPad) | Parental controls | Keep |
| Strimr and Plinx source, licenses, privacy, support | Root, `PlinxSettingsView.swift:427-480`, tvOS `:681-711` | About and legal | Keep; text rows on Apple TV |
| Version and build | None | About and legal | Add |
| Manage (servers, libraries, titles) | None | Manage | Add |

## Duplicates to merge

| Duplicate | Files | Merge into |
|---|---|---|
| Library lists | `VisibleLibrariesView.swift`, `LibraryViewsSettingsView.swift` | One `LibrariesSettingsView`: Show Collections, then each library with its Show toggle and a Recommended rows drill-down. Keep `DisplayedLibrariesViewModel` for visibility. Migrate `plinx.libraryViewSettings.v1` from plain ids to stable keys the way `HomeLibrarySettingKeys.migrateStoredKeys` does |
| Account screens | `AccountsSettingsView.swift`, `PlinxAccountsSettingsView.swift` (tvOS) | `AccountsSettingsView` on both platforms, with `settingsFocus` on Apple TV as upstream's `TVAccountsSettingsView` did (`32d0881:PlinxApp/Platform/tvOS/Settings/AccountsProfilesSettingsView.swift`). Delete `PlinxAccountsSettingsView` |
| Settings root bodies | `iOSSettingsContent` and `tvSettingsContent` in `PlinxSettingsView.swift` | One `SettingsSection` list and shared section views; delete the private tvOS row types (`TvSettingsSection`, `TvSettingsRow`, `TvSettingsToggleRow`, `TvRatingChooser`) |
| tvOS choice controls | `TvRatingChooser`, `PlinxSettingsChoiceList`, upstream `SettingsPicker` | Upstream `SettingsPicker` inside the split layout |
| tvOS Menu handling | `PlinxSettingsNavigationCoordinator` (`PlinxSettingsChrome.swift:4-45`), upstream `SettingsNavigation` | Upstream `SettingsNavigation` |
| Playback, Audio pages | `PlinxPlaybackSettingsView`, `PlinxAudioSettingsView` | One Playback and audio section with an Advanced playback subpage |
| Manage Downloads gate | Own gate in `PlinxDownloadsGridView.swift:166-177` | Keep the tab's gate for the Downloads tab entry; the Settings entry pushes the same view under the Settings gate |

Log Out appears in Settings and on the profile picker. Both call
`PlinxSignOut`, so that is two entry points to one implementation, not a
duplicate.

## Settings to hide

These are already gone or never shown. The design keeps it that way and
lists them so nobody restores them by accident.

| Setting | State on the branch | Why |
|---|---|---|
| Default playback speed | Deleted; `PlayerController` plays at a fixed rate (`PlinxApp/Core/Library/Player/PlayerController.swift:119`) | Plinx removed speed control (fork plan feature table) |
| External and custom external players | Deleted; stored values ignored (`AppSettings.swift:551`) | Handing playback to another app bypasses content checks and the volume cap (D4) |
| Trakt and Simkl trackers | Deleted | Sends children's viewing history to third parties (D3) |
| tvOS system player style | Deleted | Bypasses Plinx chrome and the timeline |
| Live TV options (transcode Live TV, guide tints, sections, channel sort, Live TV tab) | Hidden; tab forced off (`PlinxApp/App/PlinxSettingsSanitizer.swift:34-37`) | No ratings on channels or programs (D5) |
| Skip commercials | Hidden | Only applies to DVR and Live TV |
| Automatic subtitle search | Hidden, pinned off (`PlinxSettingsSanitizer.swift:46-49`) | Server write; parent-only |
| Home hero, trending in hero | Hidden, pinned off (`PlinxSettingsSanitizer.swift:43-45`) | Not a Plinx Home element |
| Seerr Discover tab | Removed: no setting. Seerr shows per profile, only while `PlinxFeatureFlags.seerrKidRequests` is on and the profile has a working Seerr link (`SeerrKidAccess`) | Until the Seerr kid flow ships |
| Upstream interface settings (poster size, tab bar placement, startup screen, title logo, card labels, watch badges, continue watching action, merge Next Up, spoiler protection, episode artwork, default library layout, Playlists, Favorites and Downloads tabs, multi-server search, grouped results, upstream Home rows and navigation libraries) | Stored, no UI (`AppSettings.swift:616-655`) | Plinx owns Home, Library and navigation; these do not drive Plinx screens |
| Center click action, clock, info when paused, generate missing scrub thumbnails | Stored, no UI (`AppSettings.swift:410-447`) | Plinx player chrome decides these |
| Account language preferences (audio language, subtitle language and mode) | `AccountPreferencesViewModel` with no view | Per-account server write; see [decision 9](#9-account-language-preferences) |

## Destructive actions

| Action | Where | Confirmation today | Design |
|---|---|---|---|
| Log Out | Accounts and servers; profile picker | Alert (`PlinxSettingsView.swift:102-114`) | Keep |
| Remove account | Accounts and servers | Alert, plus keep-or-delete downloads on iPhone and iPad (`AccountsSettingsView.swift:55-74`) | Keep, same on Apple TV without the downloads question |
| Delete profile | Profile detail | Alert (`ProfileDetailView.swift:72-80`) | Keep |
| Remove a profile's connection | Profile detail | Dialog (`ProfileDetailView.swift:57-71`) | Keep |
| Remove parent PIN | Parental controls | Needs the current PIN (`SetPinFlow.removePIN(using:)` in `SetPinView.swift`) | Keep; the PIN entry is the confirmation |
| Clear offline cache | Downloads and storage | Dialog (`SettingsStorageView.swift:63-75`) | Keep |
| Delete other profiles' downloads | Downloads and storage | Dialog (`SettingsStorageView.swift:76-88`) | Keep |
| Delete one download | Manage Downloads | None (`PlinxDownloadsGridView.swift:783-790`) | Add a confirmation (done, step 4) |
| Remove Youtarr configuration | Requests | None (`YoutarrSettingsView.swift:221`, `:316`) | Add a confirmation (done, step 4) |
| Reset subtitle appearance | Subtitles | None | Keep without one: it resets display choices only, and every value can be set again |
| Delete from server | Manage; card and detail Manage menus | Impact dialog (`MediaDeletionView`) | Keep, add fresh PIN |
| Unmatch | Manage; card and detail Manage menus | Alert (`PlinxApp/Core/Features/MediaDetail/MediaManageMenu.swift:245-262`) | Keep, add fresh PIN |
| Empty trash | Manage, library actions | Confirmation in the deleted `LibraryManageController` | Restore it, add fresh PIN |
| Scan, refresh metadata, analyze (library) | Manage, library actions | Confirmation in the deleted `LibraryManageController` | Restore the confirmation; no PIN |

## Manage

### Entry and visibility

- One entry view, `ParentManageView`, so the section can move without
  touching its pages. It lives in `PlinxApp/Views/Settings/Manage/`, is listed
  as the Manage section on every platform, and is reachable with the Siri
  Remote.
- It exists only inside unlocked Settings. Nothing in it navigates to a kid
  screen: leaving Settings relocks the gate, so every Manage page and result
  stays inside the Settings container.
- The section reads server rights from `services.authorization`, which the
  boundary answers only while the gate is unlocked
  (`PlinxApp/Core/Safety/SafeParentServices.swift:22-24`).
- Rights depend on the **active profile**. A Plex server counts as managed
  only when it is owned by the account and the active profile is the Plex
  Home admin, or there is no Plex Home
  (`PlinxApp/Core/Models/Plex/PlexServerModels.swift:16-30`, used at
  `PlinxApp/Core/Session/ServerRegistry.swift:590-599`). A family that hands
  over a kid's Plex Home profile has no managed servers until a parent
  switches back. See [decision 5](#5-active-profile-without-rights).
- In the App Review demo, Manage shows its explanation and no actions, like
  the disabled accounts rows today (`PlinxSettingsView.swift:415-424`).

### Server list

```text
+---------------------------------------------+
| Manage                                      |
|                                             |
| SERVERS YOU MANAGE                          |
| Living Room Plex          Plex      Ready > |
| Jellyfin Basement     Jellyfin    Offline   |  <- disabled, status shown
|                                             |
| Server actions change the server for every  |
| profile. Delete, Unmatch and Empty Trash    |
| ask for your parent PIN each time.          |
+---------------------------------------------+
```

- Lists the active profile's servers whose authorization has
  `canManageLibrary` or `canDeleteMedia`. An unreachable server is listed but
  disabled, with its status, because `LibraryManageActions` offers nothing
  while unreachable (`PlinxApp/Core/Features/Library/LibraryManageActions.swift:77-95`).
- Empty state, when no server qualifies: "None of this profile's servers can
  be managed from this account. Server owners and Plex Home admins can scan
  libraries and edit or delete titles." When the account owns a server but the
  active profile is not the admin, add a **Switch profile** button.
- When no parent PIN is set, a banner says that Delete, Unmatch and Empty
  Trash need one, with a button to Parental controls, Parent PIN.

### Server page

```text
+---------------------------------------------+
| < Manage        Living Room Plex            |
|                                             |
| [ Find a title on this server...          ] |
|                                             |
| LIBRARIES                                   |
| Movies                                    > |
| TV Shows                                  > |
| Kids Movies (hidden for Mia)              > |
+---------------------------------------------+

Library page:
| < Living Room Plex      Movies              |
|  Scan Library Files                         |
|  Refresh All Metadata                       |
|  Analyze Library                            |
|  Empty Trash                       (PIN)    |
```

- Libraries are the server's movie and TV sections, from
  `LibraryManageActions.actions(for:)` (`LibraryManageActions.swift:102-112`).
  Library actions show no titles, so the list includes libraries hidden for
  the active profile (see [decision 8](#8-manage-library-list)).
- Each action asks for confirmation with the existing strings
  (`library.manage.*.confirmation`). Empty Trash also asks for a fresh PIN.
  Results show as toasts.
- Recover `LibraryManageController` and its menu from
  `32d0881:PlinxApp/Core/Features/Library/LibraryManageMenu.swift`.

### Find a title

- A search field on the server page runs `MediaServices` search for that
  server. Search stays behind the safety boundary, so it only returns titles
  the family's policy allows, from libraries the active profile shows.
- Results are rows (poster, title, year, type), not playable cards. Selecting
  one opens the title's Manage page.

### Title Manage page

```text
+---------------------------------------------+
| < Results        Moonbound (2024)           |
|  [poster]  Movie - PG - Living Room Plex    |
|                                             |
|  Refresh Metadata                           |
|  Analyze                                    |
|  Edit Artwork                               |
|  Edit Metadata          (iPhone, iPad only) |
|  Fix Match                                  |
|  Advanced Settings                          |
|  Unmatch                           (PIN)    |
|  Delete from Server                (PIN)    |
+---------------------------------------------+
```

- A dedicated page inside Settings, not the regular detail page (see
  [decision 7](#7-title-manage-page)). It has no play buttons.
- Its actions are `MediaQuickActions.manageActions(for:)`
  (`PlinxApp/Core/Features/MediaDetail/MediaQuickActions.swift:271-303`), run
  by `MediaManageController` and presented by `mediaManagePresentation`, with
  toasts for results. Seasons and episodes are reached from a series' page.
- On Apple TV, rows are focusable buttons and sheets present with
  `taskPresentation`, so every action is reachable with the Siri Remote. Edit
  Metadata stays off on Apple TV, as `manageActions(for:)` already does.

### The fresh-PIN rule

Delete, Unmatch and Empty Trash need a confirmation **and** the parent PIN,
every time, from every entry point (Manage, and the card and detail Manage
menus if a parent path ever shows them). Today Delete and Unmatch rely on the
standing unlock (`PlinxApp/Core/Features/MediaDetail/MediaDeletionViewModel.swift:47-49`,
`MediaManageMenu.swift:120-125`).

Enforcement sits below the views, in a new
`PlinxApp/Core/Safety/ParentPINApproval.swift`:

```swift
enum DestructiveManageAction: Hashable { case deleteMedia, unmatch, emptyTrash }

/// Proof that a parent typed the PIN for one destructive action just now.
/// Only `ParentPINApprover` can create one (fileprivate init).
struct ParentPINApproval { let action: DestructiveManageAction; let targetID: String }

enum ParentPINApprovalResult {
    case approved(ParentPINApproval)
    case noPIN, denied(remainingAttempts: Int), lockedOut(until: Date), unavailable
}

@MainActor final class ParentPINApprover {
    /// Wraps `ParentalAccessCoordinator.unlock(withPIN:)`.
    func approve(_ action: DestructiveManageAction, targetID: String, pin: String) -> ParentPINApprovalResult
    /// True once per approval, within 60 seconds, for the same action and target.
    func consume(_ approval: ParentPINApproval, for action: DestructiveManageAction, targetID: String) -> Bool
}
```

- `MediaQuickActions.delete(_:approval:)`, `unmatch(_:approval:)` and
  `LibraryManageActions.perform(_:on:approval:)` (approval required for
  `.emptyTrash`) take the approval and call `consume` before touching the
  server. Without a valid approval they return `.cancelled` and never call the
  management service. Changing the signatures makes every caller, including
  `MediaManageController` and `MediaDeletionViewModel`, go through the rule.
- `approve` calls `ParentalAccessCoordinator.unlock(withPIN:)`, which already
  refuses when no PIN is stored or the Keychain cannot be read
  (`PlinxApp/App/ParentalAccessCoordinator.swift:86-99`, `:209-219`) and
  counts wrong PINs toward the shared lockout (5 attempts, 60 seconds). The
  math challenge never approves a destructive action.
- If no approver is injected, destructive actions are refused.
- Flow: choose the action, confirm (Delete shows its impact, such as "24
  episodes"), then enter the PIN, then the action runs (see
  [decision 6](#6-confirmation-and-pin-order)). The PIN prompt is a
  `ParentPINConfirmationView` built from the parental gate's PIN entry, so it
  works with the iPhone number pad and the Siri Remote digit pad, shows
  remaining attempts and lockout, and never offers the math challenge.
- With no PIN set, the three actions stay listed but disabled with "Set a
  parent PIN to use this" (see [decision 7](#7-title-manage-page) and the
  banner above). This is the fail-closed state the fork plan requires.

The boundary's second lock stays as it is: `SafeManagementService` refuses
every management call while the gate is locked
(`SafeParentServices.swift:27-45`).

## Owner decisions

### 1. Where Appearance goes

- **A. Its own section after Subtitles.** Ten sections. Appearance is a
  distinct, frequently changed group and does not crowd the safety section.
- **B. A "Look and feel" page inside Kids and content.** Keeps nine sections,
  but makes the first section longer and mixes style with safety.

Recommendation: **A**.

### 2. iPad presentation

Settings opens in a sheet with a large detent today
(`RootTabView+Shell.swift:68-87`), which leaves little room for a sidebar.

- **A. Full-screen cover in regular width**, sheet in compact width. Room for
  the sidebar and a readable detail column; the close button already exists.
- **B. Page-sized sheet** (`presentationSizing(.page)`, iPadOS 18). Keeps the
  card look; the split view is tight in portrait.
- **C. Keep the current sheet.** Least change; the sidebar is cramped.

Recommendation: **A**.

### 3. First section shown

- **A. Kids and content every time Settings opens.** Predictable for parents
  and tests, and the safety controls are always first.
- **B. The last section, for the current app session only.**
- **C. The last section, remembered across launches** (local preference).

Recommendation: **A**.

### 4. Manage with no manageable server

- **A. Always list Manage and explain when it is empty.** Parents learn the
  feature exists and why it is empty; the docs can describe one stable
  structure.
- **B. Hide Manage when no server qualifies.**

Recommendation: **A**.

### 5. Active profile without rights

Rights follow the active profile. In a Plex Home where each child has a
managed user, Manage is empty while a child's profile is active.

- **A. Explain and offer Switch profile.** No new authorization path.
- **B. Build a separate parent management session from the account owner's
  token**, so Manage works whatever profile is active. More capable, but adds
  a second session per server, new token handling and new boundary tests.

Recommendation: **A** for P6; revisit B if families report it.

### 6. Confirmation and PIN order

- **A. Confirm, then PIN.** The parent sees the impact before committing; the
  PIN is the final step.
- **B. PIN, then confirm.**

Recommendation: **A**.

### 7. Title Manage page

- **A. A dedicated Manage page inside Settings**, with the actions and no
  playback.
- **B. Open the regular detail page while the gate is unlocked.** Reuses the
  page, but shows play buttons and kid browsing while unlocked, and leaving
  Settings to reach it relocks the gate.

Recommendation: **A**.

### 8. Manage library list

- **A. List every manageable library on the server**, including ones hidden
  for the active profile. Library actions show no titles.
- **B. Only libraries the active profile shows.**

Recommendation: **A**.

### 9. Account language preferences

Upstream let parents set the Plex account's preferred audio and subtitle
languages. The view model survived; the view did not.

- **A. Restore it as a Languages group in Subtitles**, per account, with a
  footer saying it changes the account for every app.
- **B. Leave it hidden in P6**, and delete `AccountPreferencesViewModel` in the
  shrink pass (P7) if nobody restores it.

Recommendation: **B**, to keep P6 to the structure and Manage.

### 10. Seerr before the kid flow

- **A. Do not list Seerr** in Requests until `SeerrCatalogService` and the
  Seerr kid flow (P5) ship.
- **B. List a disabled "Seerr: not available yet" row.**

Recommendation: **A**. The kid flow shipped to internal TestFlight on
2026-11-29 (`seerrKidRequestsInRelease`), so Seerr is now listed.

### 11. Where the kid limits live

- **A. By topic**: ratings in Kids and content; volume cap, bedtime timer and
  autoplay first in Playback and audio. This follows the starting outline.
- **B. One Limits group in Kids and content** with ratings, volume, bedtime
  and autoplay together.

Recommendation: **A**.

## Tests

### Existing tests that must keep passing

- `LaunchSmokeUITests/test_kidModeOffersNoManageMenu`
  (`PlinxApp/UITests/LaunchSmokeUITests.swift:136-184`)
- `SafeMediaServicesTests/test_manageMenuIsEmptyAndRefusedWhileLocked`
  (`PlinxApp/UnitTests/SafeMediaServicesTests.swift:646`)
- `SafeMediaServicesTests/test_everyParentOnlyRequirementIsRefusedWhileLockedAndAnsweredOnceUnlocked`
  (`SafeMediaServicesTests.swift:554`)
- `ParentalAccessCoordinatorTests`, `MediaQuickActionsTests`,
  `LibraryManageActionsTests`, `HomeLibrarySettingKeysTests`,
  `ProfileSettingsTests`, `SettingsManagerPlaybackTests`

### UI tests to update

| Test | File | Change |
|---|---|---|
| `test_settings_hasDeterministicFirstFocus` | `PlinxApp/UITestsTV/AppleTVInteractionUITests.swift:218-223` | First focus is the sidebar's `settings.section.kids`, not `settings.libraries` |
| `test_youtarrSettings_usesDarkSingleSurfaceEntryRows` | `AppleTVInteractionUITests.swift:225-242` | Reach Youtarr through the Requests section |
| `test_settings_upAndDownMovesBetweenContentAndPersistentHeader` | `AppleTVInteractionUITests.swift:244-255` | Up from the sidebar reaches the header; Down returns to the selected sidebar row |
| `test_settings_headerTabClosesAndRestoresDestinationFocus` | `AppleTVInteractionUITests.swift:257-277` | Start focus on the sidebar |
| `test_settings_menuPopsSubpageBeforeClosingRoot` | `AppleTVInteractionUITests.swift:279-316` | Menu: subpage, then section's first page to sidebar, then close |
| `test_parentalGate_validMathAnswer_opensSettingsOnlyAfterUnlock` | `AppleTVInteractionUITests.swift:374-405` | Still finds `settings.rating.movie` in the Kids and content detail column |
| `test_settings_usesLargeGroupedRows_andReadableRatingChooser` | `AppleTVInteractionUITests.swift:407-430` | Rating chooser is an upstream `SettingsPicker` page |
| `AppleTVSettingsNavigationUITestHarness` | `PlinxApp/Views/AppleTVBrowseFocusUITestHarness.swift:320` | Host the split layout |
| `test_captureSettings` | `PlinxApp/UITests/VisualAuditUITests.swift:42-46` | Capture iPhone with the section menu, and add an iPad capture with the sidebar |

### Tests to add

- `ParentPINApprovalTests` (unit): no PIN refuses; Keychain failure refuses;
  wrong PIN refuses and counts toward lockout; lockout refuses; the right PIN
  approves once; an approval is single-use, bound to its action and target,
  and expires after 60 seconds; the math challenge never approves.
- `MediaQuickActionsTests` additions: delete and unmatch without an approval
  return `.cancelled` and never call the management service; with one, they
  call it once.
- `LibraryManageActionsTests` additions: Empty Trash needs an approval; scan,
  refresh and analyze do not.
- `ParentManageViewModelTests` (unit): lists only servers whose authorization
  allows management; lists nothing while the gate is locked; an unreachable
  server is disabled; the switch-profile hint appears only when the account
  owns a server but the profile is not the admin.
- `SettingsSectionTests` (unit): order, identifiers, Downloads absent on
  tvOS, Seerr absent until enabled.
- `LibrariesSettingsMigrationTests` (unit): Recommended-row settings are
  copied from plain ids to stable keys without losing a family's choices;
  ambiguous ids get no copy, and the plain id stays for libraries of other
  profiles' servers.
- `SettingsNavigationUITests` (iPhone and iPad): the section menu lists all
  sections and switches content; the iPad sidebar selects sections; drill-downs
  stay inside a section; closing relocks the gate.
- `ManageUITests` (iPhone, iPad and Apple TV, on a Debug-only fixture server
  with admin rights): Manage lists the server; Delete and Unmatch ask for
  confirmation and then the PIN; a wrong PIN refuses; no PIN shows the
  disabled state; every Manage page is reachable with the Siri Remote.
- Confirmation tests for Youtarr Remove and the per-download delete.

## Docs to update

| Doc | Change |
|---|---|
| `docs/user/parent-guide.md` | Replace the Family settings list with the ten sections; add a Manage section and the fresh-PIN rule; say where each setting applies |
| `docs/user/using-plinx.md` | Point Collections and visible libraries at Kids and content, Libraries; Accounts and servers wording |
| `docs/user/apple-tv.md` | Sidebar and detail layout, Menu behavior, Manage on Apple TV, no Downloads section |
| `docs/user/downloads-and-offline.md` | Point at Downloads and storage |
| `docs/security/privacy-and-safety.md` | Settings, profiles and sign-out section; Manage and the fresh-PIN rule; About links on Apple TV |
| `docs/architecture/strimr-integration.md` | Remove "settings sections" from `Platform/`; describe the restored tvOS split and Manage |
| `docs/development/ui-testing.md` | tvOS Settings focus rules for the sidebar; new UI tests |
| `docs/development/testing.md` | New unit tests |
| `docs/product/branding.md` | Settings files in the canonical list, if they move |
| `docs/maintenance/strimr-hard-fork-plan.md` | P6 status |
| `website/sidebars.ts` | Add `product/settings-structure` under Product & Safety |

## Implementation order

Each step builds and keeps the gate tests green before the next starts.

Status:

- **Step 1 landed.** `SettingsSection` (`PlinxApp/Views/Settings/SettingsSection.swift`)
  lists the sections; Manage stays unlisted until step 6
  (`SettingsSection.isManageAvailable`). `PlinxSettingsView` is the gated
  shell: the iPhone section menu and the iPad sidebar
  (`PlinxSettingsShells.swift`) show the section pages in
  `Views/Settings/Sections/`. Settings opens as a full-screen cover on iPad in
  regular width; the style is fixed when Settings opens, and the gate in the
  cover has a Back button because a cover cannot be swiped away. Settings
  draws its own header with a Back button before the title.
- **Step 2 landed.** Each section is one page built from `Section`s inside
  `PlinxSettingsPage`, so all layouts render the same content. One
  `LibrariesSettingsView` (Show Collections; each library's Show toggle and
  Recommended Rows) replaced Visible Libraries and Library Views, and
  Recommended-row settings are keyed by `LibraryIdentity.stableKey` with
  `LibraryViewSettingKeys` reading and migrating plain ids. Playback and Audio
  are one section with an Advanced Playback subpage; theme music is added and
  capped at the volume limit (`ThemeMusicVolume.level(cappedAt:)`). Downloads
  and storage holds the storage page's content and pushes Manage Downloads
  under the Settings gate. `AccountsSettingsView` holds the accounts, Add,
  Switch profile, a direct Manage profiles entry and Log Out (last), and the
  `PlinxAccountsSettingsView` wrapper is deleted. About shows the version and
  build. Section footers name where a setting applies. Seerr stays out of
  Requests in Release (`RequestsSettingsGroup.isSeerrListed`).
- **Step 3 landed.** Apple TV shows upstream's split, restored from
  `32d0881` into `PlinxApp/Platform/tvOS/Settings/` (`PlinxTVSettingsSplitView`,
  `SettingsNavigation`, `SettingsList`) with the sidebar of `SettingsSection`,
  the 150 ms preview, the divider focus gates, per-section page stacks with
  remembered focus and scroll, and the breadcrumb. It draws the Plinx focus
  surface and row styles on the ambient background below the shell header.
  `PlinxSettingsPage`, `PlinxSettingsLink`, `PlinxSettingsChoice` (now
  upstream's picker page, `SettingsOptionsView`) and `PlinxSettingsToggle`
  render the same section pages there and register with `settingsFocus`.
  Menu follows the remote rules and closes through the shell's
  `closeSettings()`. `PlinxSettingsNavigationCoordinator`, `TvRatingChooser`,
  `PlinxSettingsChoiceList` and the private tvOS row types are deleted; the
  server detail and Manage profiles open as modals, as upstream's
  `TVAccountsSettingsView` did, and About's addresses are text. Pages that
  start with a text field (Youtarr, Parent PIN) register no control and fall
  back to Back. The Remote tests pass on a tvOS 27.2 simulator. Their first
  run found the split's own identifier (`settings.split`) copied onto its
  Back button, breadcrumb and pages, because it sat on a plain stack; it is a
  container now.
- **Step 4 landed.** Youtarr's Remove Configuration and the per-download
  delete in Manage Downloads (both entry points) ask first, in an alert with
  Cancel. `SettingsNavigationUITests` covers both on iPhone.
- **Step 5 landed.** `PlinxApp/Core/Safety/ParentPINApproval.swift` holds
  `DestructiveManageAction`, `ParentPINApproval` (its initializer is
  file-private, so only the approver mints one) and `ParentPINApprover`.
  `approve` refuses while the gate is locked, so it never unlocks the gate.
  `MediaQuickActions.delete(_:approval:)`, `unmatch(_:approval:)` and
  `LibraryManageActions.perform(_:on:approval:)` (Empty Trash) consume the
  approval before any server call; quick actions built without an approver
  (every kid screen) refuse them. `ParentPINConfirmationView` reuses the gate's
  number pad and Siri Remote digit pad (`NumberPadEntryField`,
  `TvParentalNumberPad`). Delete asks for it inside its impact modal after
  Delete is pressed; Unmatch and Empty Trash present it after their alert.
  `LibraryManageController` and the action rows are restored in
  `PlinxApp/Core/Features/Library/LibraryManageMenu.swift`; upstream's library
  menu entry and its tvOS dialog are not, because Manage lists the actions as
  rows.
- **Step 6 landed.** `ParentManageView` (`PlinxApp/Views/Settings/Manage/`) is
  the Manage section on every platform, and `SettingsSection.isManageAvailable`
  is on. `ParentManageViewModel` lists the enabled servers whose
  `services.authorization` allows managing libraries or deleting media; an
  offline server is listed but disabled; an empty list explains itself and
  offers Switch profile when the account owns a server the active profile
  cannot manage; with no PIN, a banner links to the Parent PIN page. Each
  Manage visit holds one `ParentPINApprover`. The server page
  (`ParentManageServerView`) has Find a Title (`ManageTitleSearch`, movies and
  shows through `MediaServices` search, policy-filtered and without the
  profile's hidden libraries) and the server's movie and TV libraries,
  hidden ones marked. The library page lists the restored actions; the title
  page (`ParentManageTitleView`) lists `manageActions(for:)` as rows with
  `mediaManagePresentation`, marks Unmatch and Delete with "PIN" and disables
  them without one, and lists a show's seasons or a season's episodes. Rows
  register with the Apple TV settings focus system; search results and
  children use `PlinxSettingsCustomLink`. The Debug-only Manage fixture
  (`PLINX_UI_TEST_MANAGE=admin`) makes the sample account own its server for
  `ManageUITests` and `ManageTVUITests`. `ManageUITests` passes on iPhone and
  iPad, and `ManageTVUITests` on a tvOS simulator.
- **Step 7 landed.** The parent guide has a Manage section with the fresh-PIN
  rule; using-plinx, the Apple TV guide, downloads-and-offline, privacy and
  safety ("Manage and the fresh-PIN rule"), the integration doc, the testing
  and UI-testing docs, the branding file list and the fork plan's P6 status
  describe the built structure, and `website/sidebars.ts` lists this page
  under Product & Safety. The Manage empty state and a server whose libraries
  cannot load use `PlinxStateView`, and the Apple TV PIN prompt's Confirm uses
  the destructive `PlinxButtonStyle`, as the
  [design-system consolidation](design-system-consolidation.md) asks. Find a
  Title results stay rows, as this page asks, not `MediaItemCard`s.
- **Design-system tokens (2026-11-25).** Settings took the PlinxUI tokens and
  components with no layout change (consolidation step 8, area 5). Most swaps
  kept their value; these changed one, and are accepted rather than kept as
  local literals:
  - Apple TV settings rows fill with `surfaceSubtle` (8% white, was 7%), and
    an off toggle's glyph is `textTertiary` (55%, was 58%).
  - The Manage title page's header poster has `Radius.badge` corners (6, was
    8), like the small posters in Manage's rows.
  - Set PIN's Next and Save are `PlinxButtonStyle(.primary)` on iPhone and iPad
    (a component swap): 64 points tall instead of the bordered button's
    height, which moves the footer about 15 points down.
  - Playback and audio > Advanced playback > Audio offset shares the player's
    sync bar stepper. Its step buttons are `surfaceRaised` plates (14% white,
    was 12%) with `Radius.compact` corners (12, was 10); while held they take
    the accent tint and outline instead of 28% white.

  Set PIN's step title and error keep their system text styles, since the
  type roles are smaller on Apple TV.

1. **Section model and shells.** `SettingsSection`; `PlinxSettingsView`
   becomes the gated shell with the iPhone section menu and the iPad sidebar;
   iPad presentation per decision 2.
2. **Section views.** Split the root into section views; merge the library
   pages (with the stable-key migration), the Playback and Audio pages, and
   Appearance; move Log Out, Youtarr and the volume cap; add direct Manage
   profiles and Manage Downloads entries.
3. **Apple TV split.** Restore and adapt upstream's `SettingsView`,
   `SettingsNavigation` and `SettingsList`; move every tvOS page to
   `settingsFocus` and `SettingsPicker`; merge the account screens; About rows
   as text.
4. **Confirmations.** Youtarr Remove and the per-download delete.
5. **Fresh-PIN rule.** `ParentPINApprover`, the approval-taking signatures,
   `ParentPINConfirmationView`, and the restored `LibraryManageController`.
6. **Manage.** `ParentManageView`, server, library, search and title pages,
   and the Debug-only admin fixture.
7. **Docs.**

## Open risks

- **Apple TV has run on a simulator only.** The Apple TV split's Remote tests
  and `ManageTVUITests` pass on a tvOS simulator; the Remote pass on an Apple
  TV is still open (fork plan, What remains).
- **Restoring the tvOS split can regress focus.** Upstream's split relies on
  focus gates, debounced previews and focus-candidate preferences; Plinx adds a
  persistent shell header above it. Budget time for the Remote tests.
- **Manage follows the active profile.** With a kid's Plex Home profile
  active, Manage is empty (decision 5).
- **Manage cannot reach blocked titles.** Title search is filtered by the
  family's policy and visible libraries, so an over-ceiling or unrated title
  (with unrated hidden) cannot be found, and Jellyfin search returns nothing
  once any Jellyfin library is hidden (open owner decision in the fork plan).
  Parents manage those titles on the server.
- **Families without a PIN lose destructive Manage actions.** By design; the
  banner and docs must say so.
- **Shared lockout.** Wrong PINs in Manage count toward the gate's lockout, so
  a parent who mistypes five times waits 60 seconds before unlocking Settings
  again.
- **iPad presentation change** (decision 2) can affect the Plex sign-in lease,
  which assumes Settings stays on screen while sign-in leaves the app.
- **Settings scope is device-wide for most values.** Labeling it fixes the
  confusion, but parents may ask for per-profile ratings; that is a separate
  feature.
- **Theme music** is new parent-facing audio; confirm it respects the volume
  cap before shipping the toggle.
