---
sidebar_position: 4
---

# Using Plinx

For a quick cross-device feature overview, see the [product tour](product-tour.md).

## Where media comes from

Plinx plays media from the family's own servers: Plex Media Servers reached
through a Plex account, and Jellyfin servers. A parent connects them during
setup or later under **Accounts and servers** in protected settings. Each
profile can use several servers at once; Home, Library and Search combine
them.

## Home and libraries

**Continue Watching** combines in-progress titles from every connected
server, with the next episodes of shows you are watching at the end of the
same row. **My Favorites** lists the movies, shows, seasons, and episodes
added with Favorite on a title's page, sorted by title; it appears
once there is at least one favorite the current parent controls allow. Plex
favorites are saved on this device for each profile; Jellyfin favorites belong
to the Jellyfin user, so profiles that sign in as the same Jellyfin user share
them. Recently added rows load from the same library catalogs used by
Library Browse. Parents can select which libraries appear and how home
sections are arranged. Movie and TV libraries can be combined or split, while
YouTube and other none-agent video libraries remain separate landscape rows.
If one library is temporarily unavailable, other Home rows can still load.
If a pull-to-refresh cannot reach the server, Home keeps the rows that were
already on screen instead of replacing them with a disconnected state.

Open Libraries to browse an individual library, its recommendations,
collections, and full grids. The available sections reflect the current parent
controls.

On iPhone and iPad, a library's header is a single row: the back button, the
library name, and one icon button for each view. The star opens Recommended,
the grid opens Browse, and the stack opens Collections when a parent has
enabled it. The view buttons match the back button's size. When the row is
too narrow for that, such as the largest button size on a small iPhone, the
view buttons step down a size so the library name stays readable.

### Recommendations

A library's Recommended view shows the server's own recommendation rows. When
the server returns none that the parent controls allow, Plinx adds a
**Recently Added** row, without the titles already in Continue Watching.

Plex builds few or no recommendation rows for libraries without an agent, such
as YouTube downloads and home videos. For those Plex libraries Plinx fills the
Recommended view from the videos' own details:

- **Recently Added**, **Newest Videos** (by release date), and **Not Watched
  Yet**;
- **More from** a channel, for up to four channels with the most videos, when
  the library has more than one channel;
- **Watch Again**, most recently played first;
- up to three rows for the video categories with the most videos, when the
  library has more than one category.

Channels and categories come from the video's Plex studio and genre, which is
where Youtarr stores a YouTube channel name and category. A row appears only
when it has videos and does not simply repeat the row above it, so a library
with no watch history or a single channel shows fewer rows. Every row passes
the same rating rules as the rest of Plinx. Jellyfin libraries, and Plex movie
and TV libraries, keep the server's own rows plus the Recently Added row.

On iPhone and iPad, tap a row's title to see all of its titles; on Apple TV,
select the **See all** card at the end of the row. A title on that page does
the same as on the row: a title starts playing, and a collection opens.
Recently Added, Newest Videos, and Not Watched Yet page
through the whole library. Channel, category, and Watch Again rows are built
from the 200 most recently added videos and show up to 60 of them each, on the
row and on its page. Parents can hide or reorder every row, Plinx's included,
for each library under Settings > Kids and content > Libraries, Recommended
Rows. The same page shows or hides each library for the current profile.

Collections are hidden by default for new installations. Parents can enable
them with Collection Button on the same Libraries page; an existing saved
preference is preserved.

Visible libraries are chosen separately for each profile. A library a parent
hides for a profile disappears from that profile's Home, Library, and Search.
Libraries hidden in an earlier version of Plinx stay hidden for every profile
after the update, until a parent changes a profile's visible libraries.

## Search

Search looks across every connected server. Results are filtered by the same
rating and visibility rules used throughout Plinx, so a blocked item does not
become discoverable just because it matches a search term. Results from a
library hidden for the current profile are left out. When the same title is on
more than one server, Plinx opens the best allowed copy without asking.

When Discover has Youtarr videos, or (in test builds for now) the family's
Seerr, Search looks there too and shows the results in sections, always in
this order: **Watch Now** for what the libraries already have, **Ask a
Grown-Up** for movies and shows from Seerr, and **Youtarr** for Youtarr videos.
A section with nothing to show is hidden. A movie or show the library already
has appears under Watch Now only, so a child is never asked to request
something they can play.

## Asking for movies and shows

When a parent has set up Seerr, for a profile with its
own Seerr link, Discover adds movies and shows from the family's Seerr server,
with filter chips for **All**, **Movies**, **Shows** and **Youtarr**, and
Search adds an **Ask a Grown-Up** section. Each row scrolls sideways; tapping
a row's title (it has a **›**) opens everything in that row, such as every
popular movie, every Youtarr video or every channel. Every title shown has a known US
rating within the family's limits. A title's page has one button: **Ask a
grown-up** asks once, then shows **Waiting for a grown-up** with **Never
mind**. Cards say **Ask**, **Asked**, **On its way** or **Watch**. **My asks**
lists what the child asked for, grouped by Ready to watch, On its way, Waiting
for a grown-up and Not this time. A grown-up approves or declines in Seerr.
See the [parent guide](parent-guide.md#seerr-requests) to set it up.

## Playback

Choose an item to view its details, resume progress, select an episode, or
start playback. Under Play, a row of equal buttons says what each does and
its state: **Restart** (when there is progress to start over from),
**Watched** or **Mark Watched**, **Favorite** where the server supports it,
**Download** with its progress, and **File Info**. Plinx supports the audio tracks, subtitles, chapters, and
playback resume that the server provides.

Before a play queue is shown, Plinx fetches current metadata and re-applies
the active content policy. This protects direct actions, playlist playback,
autoplay of the next episode, and supported SharePlay-initiated playback
paths. Playback always runs at normal speed and always plays inside Plinx.

The player overlay keeps high-contrast rewind, play or pause, and fast-forward
controls centered over video; they scale up responsively on larger layouts.
The back control and the video title are large for easier reading and
targeting without adding a second persistent back button or rating chip over
the video.

On iPhone and iPad, the player header offers:

- **Settings**, which opens with **Audio** and **Subtitles** at the top (the
  tracks, their sync and options), then playback options and the sleep timer.
  A dot on the button means a subtitle offset is in effect;
- **Fit** and **Fill** in landscape. Fit shows the complete frame; Fill crops
  the edges to cover the display. The choice persists when controls hide and
  returns when you rotate back to landscape during the same playback session;
- **Picture in Picture**, in landscape and on wider screens, only when a
  parent has turned it on.

Leaving Plinx closes the player, and the video picks up where it left off
when you come back. On iPhone and iPad, a parent can allow watching outside
the app instead: with Picture in Picture on, a playing video moves into a
Picture in Picture window, and with background audio on, its sound keeps
playing. If neither applies, for example because the video was paused, the
player stays open and paused until you return.

When a sleep timer is running, the header shows how long is left. The header
appears and hides with the rest of the player controls. The touch lock above
the timeline hides every control except itself until it is unlocked, so a
child can watch without pausing or leaving by accident.

The bump in the timeline marks the current playback position at its peak.
Chapters appear as small gaps along the timeline and skippable intros or
credits as tinted spans. While you scrub, a preview frame and the chapter
title appear; the end time can be shown when that setting is on.

## Profiles and servers

When Plinx shows the family's profiles, continuing as the profile that was
last used needs no parent. Choosing a different profile, managing profiles,
adding a connection, or logging out asks for the parental gate. Parents manage
accounts and servers from **Settings > Accounts and servers**, and a server
they own or administer from **Settings > Manage** (see the
[parent guide](parent-guide.md#manage)). Cards and detail pages never offer
server actions to children. Downloaded media remains associated with the profile and server
that created it, so switching profiles does not expose another profile's
offline media.
