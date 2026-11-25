---
sidebar_position: 3
---

# Parent guide

Plinx keeps parent-only settings behind a math challenge or PIN. The gate is
also used for account, server, profile, and optional service configuration.

## Content controls

Parents can set separate movie and television rating ceilings. The default
limits are G and TV-Y, and parents can raise either limit to any supported
rating. Plinx filters browsing, search, playlists, and
playback; it checks content again immediately before playback starts.
Adult-only ratings, such as NC-17, X, or another country's 18, 19, or 21
certificate, are never shown.

Unrated or unknown media, including clips and home videos, stays hidden unless
a parent deliberately allows it. Library visibility is a separate choice: a
visible library can still have content blocked by its rating policy.

Seasons and episodes follow their show's rating. An episode of a show above
your TV limit stays hidden even when the episode itself has no rating, so
allowing unrated content (which many Jellyfin servers need before any TV shows
up) never opens episodes of a blocked show. An episode without a rating of its
own is judged by its show's rating.

Collections and playlists appear as plain tiles, without the poster collage
the server makes from their contents, because that collage can show titles
above your limits. Opening one lists only the titles your limits allow.

## Family settings

Settings is organized in sections. On iPhone, choose a section from the menu
under the Settings title; on iPad, Settings fills the screen and lists the
sections in a sidebar. Settings always opens on **Kids and content**, so the
rating limits come first. The sections are Kids and content, Playback and
audio, Subtitles, Appearance, Downloads and storage (iPhone and iPad),
Accounts and servers, Requests, Manage, Parental controls, and About and
legal.

Each section's notes say where its settings apply: to every profile on this
device (ratings, Home rows, Recommended rows, the player, subtitles,
appearance, downloads), to the current profile (which libraries it shows and
which servers it uses), or to the device (the parent PIN).

- **Kids and content**: movie and TV rating limits and whether unrated
  content is hidden; **Libraries**, one page that shows or hides each of the
  profile's libraries, turns Collections on or off, and chooses which
  Recommended rows each library shows and in what order, including the rows
  Plinx adds; **Home**, the Home rows and Recently Added libraries; and
  whether Search appears in the main navigation.
- **Playback and audio**: the maximum Plinx player output level, the bedtime
  (sleep) timer and Play next episode first; then whether Picture in Picture
  and background audio are allowed on iPhone and iPad (both are off until a
  parent turns them on; while both are off, leaving Plinx closes the player),
  skipping intros and credits, seek steps, timeline options, audio
  enhancements, and theme music on detail pages (off until you choose a
  level, and never louder than the maximum playback level). Streaming
  quality, read-ahead and audio formats are under Advanced Playback.
- **Subtitles**: subtitle appearance and behavior.
- **Appearance**: accent color, button size, library artwork, and playful
  animations.
- **Downloads and storage** (iPhone and iPad): download rules and quality,
  storage use, the offline cache, and Manage Downloads.
- **Accounts and servers**: Plex accounts and Jellyfin servers, which servers
  this profile uses, adding an account, switching and managing profiles, and
  Log Out.
- **Requests**: the Youtarr connection. Removing it asks you to confirm
  first, and stops showing its videos in Discover.
- **Manage**: server administration for parents who own or administer a
  server. See [Manage](#manage).
- **Parental controls**: the parent PIN and, on iPhone and iPad, touch lock.
- **About and legal**: the app version, open-source licenses, and the
  source, privacy, and support addresses.

The Plinx player plays at the maximum playback level you set (70% until you
change it). The level affects only the Plinx player. It is not hearing
protection and cannot limit device, headphone, AirPlay, receiver, or television
volume.

## Manage

**Manage** lets a parent look after the server from Plinx: scan a library for
new files, refresh metadata and artwork, fix a match, or delete a title from
the server. It lives only inside Settings, behind the parental gate, and
nothing in it plays a video or opens a kid screen. Leaving Settings locks the
gate again.

Manage lists the servers that the account in use may manage. On Plex, that is
a server the Plex account owns, while the profile in use is the Plex Home
admin (or the account has no Plex Home). On Jellyfin, it is a server where
the user is an administrator or may delete media. Rights follow the profile
in use, so with a child's Plex Home profile active, Manage is empty. It then
explains why and, when the account owns a server, offers **Switch Profile**
so you can switch to the admin profile. A server that is offline is listed
but cannot be opened until it answers again. In the sample library, Manage
only shows the explanation.

Open a server to see:

- **Find a Title**: search the server for a movie or show. Search follows your
  rating limits and the libraries this profile shows, so a title above your
  limits, or in a library hidden for this profile, does not appear. Manage
  those titles on the server itself. Choose a result to open its Manage page.
- **Libraries**: every movie and TV library on the server, including ones
  hidden for this profile, because library actions show no titles. A library
  offers **Scan Library Files** and **Refresh All Metadata**, and on Plex
  also **Analyze Library** and **Empty Trash**. Each one asks first.

A title's Manage page shows the title, then its actions: **Refresh
Metadata**, **Analyze**, **Edit Artwork**, **Edit Metadata** (iPhone and iPad
only), **Advanced Settings**, **Fix Match** (Plex) or **Identify**
(Jellyfin), **Unmatch** (Plex), and **Delete from Server**, as the server
supports them. A show lists its seasons, and a season its episodes, each with
its own Manage page. Results appear as short notices at the top of the
screen; the server finishes most changes in the background.

Server actions change the server for every profile and every app that uses
it.

### The parent PIN for destructive actions

**Delete from Server**, **Unmatch** and **Empty Trash** cannot be undone, so
each one asks twice, every time: first a confirmation (Delete shows what it
removes, such as the number of files or episodes), then your parent PIN. The
math question never approves them, even when Settings was opened with it.
A wrong PIN counts toward the same limit as the parental gate: after five
wrong PINs, both wait one minute.

Without a parent PIN, these three actions stay listed but cannot be used, and
Manage shows a **Set Parent PIN** link. The other actions work without a PIN.
Deleting a title from the server does not delete its downloads on this
device; remove those in Manage Downloads.

## Accounts and servers

Plinx can use Plex Media Servers through a Plex account and Jellyfin servers
at the same time. Add, reconnect, or remove a connection under **Accounts and
servers**. On iPhone and iPad, removing an account asks whether to keep or
delete the downloads made with it.

**Log Out** removes every account and server from the device. Before it
does, Plinx sends any watch progress recorded offline to the servers. Downloads
stay on the device but are hidden until the profile that made them signs in
again, and the parental gate locks.

## Profiles

When Plinx asks who is watching, continuing as the profile that was last used
needs no parent. Switching to a different profile, managing profiles, adding a
connection, and logging out all ask for the parental gate, unless Settings is
already unlocked. If Plinx does not remember who watched last, for example
after a Plex Home user or a profile was removed, choosing any profile asks for
the parental gate. Plinx never asks children to choose a profile again just
because they were away from the app for a while.

**Manage profiles** appears on the profile picker even when the current Plex
profile is a restricted one, because the parental gate, not the Plex profile,
decides who may manage profiles. **Log Out** on the profile picker is the same
full Log Out as in Settings.

Leaving Settings, or any change that reloads the app's main screens, such as
a profile switch or Log Out, locks the parental gate again. Leaving the app
locks it too: Settings and profile management opened from the profile picker
show the parental gate again when you come back.

Signing in to Plex from Settings on iPhone or iPad is the one exception,
because the sign-in itself takes you out of Plinx. While a Plex sign-in is
in progress, you can switch to a password manager, an authenticator, or your
email and come back to finish. If you are away for more than five minutes,
Plinx shows the parental gate when you come back and you start the sign-in
over. If the sign-in finishes or is cancelled while you are away, the gate
locks then.

## Safety boundaries

No external links appear in kid-facing UI. Plinx also keeps parental settings
separate from the browsing experience and fails closed when content metadata is
missing or uncertain. Live TV and requests to a Seerr server are not offered.
Test builds can preview Seerr requests: with the **Seerr requests (preview)**
switch on and a working Seerr link for the profile, Discover adds movies and
shows from your Seerr server that pass your rating limits, and a kid can only
**Ask a grown-up**. The request waits for you in Seerr, under the kid's own
Seerr user. Posters need Seerr's image caching; without it kids see plain
title tiles.

Some actions change the family's server or account, so Plinx shows them only
while the parental gate is unlocked: adding to a playlist and renaming or
deleting one, the Plex watchlist, subtitle search (including automatic
subtitle search), and server administration, which parents reach only through
[Manage](#manage). Kids also don't see Shuffle on a media details page.
Starting SharePlay from Plinx is not offered.

For the engineering policy behind these rules, see [privacy and safety](../security/privacy-and-safety.md).
