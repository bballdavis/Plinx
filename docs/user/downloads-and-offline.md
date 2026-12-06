---
sidebar_position: 5
---

# Downloads and offline playback

Plinx can download authorized movies and episodes for offline playback. Choose
a download quality under **Downloads and storage** in protected settings to
balance storage use and video quality. The same section shows storage use,
clears the offline cache, and opens Manage Downloads. Downloads are available on iPhone and iPad only; Apple TV does not
offer download controls or offline playback.

From a show's details, Download opens a season-and-episode picker. From a
season's details, Download opens the episode picker for that season only; it
does not switch to other seasons. Select All queues every episode that is not
already downloaded, so Select All on a season's picker downloads the whole
season. You can also choose individual episodes before confirming.

## Download quality

The Original option downloads the selected source media part directly. The
remaining presets cap the video bitrate and
resolution, from 20 Mbps at 1080p down to 0.7 Mbps at 328p. The selected preset
applies to downloads started after the setting changes; it does not rewrite
files already stored on the device.

The download options (quality, version and tracks) come from the server. When
it cannot be reached, they say so in plain words and ask you to try again once
you are back online.

Reduced-quality presets are used only when they are estimated to save at least
20 percent. The estimate combines the selected video bitrate, 192 kbps stereo
AAC audio, and container overhead. If the estimate cannot meet that threshold,
that item downloads at Original quality instead.

For a reduced-quality Plex download, Plinx submits the item to Plex Media
Server's download queue. The Downloads tab shows a preparation phase while the
server prepares the item; a transcode of unknown length shows the bytes
received so far. The device transfer begins only when the queued media is
available. Server-side preparation can continue while Plinx is not active, and
Plinx resumes monitoring it when the correct server and profile return. The
parent-gated Manage Downloads screen (the pencil on the Downloads tab, or
Settings > Downloads and storage) shows storage use and each download's
quality. Deleting a download there asks you to confirm first. It removes only
the copy on this device. **Delete from Server** in Settings > Manage is a
different action: it deletes the title's files from the server, asks for a
confirmation and your parent PIN, and leaves any download of it on this device
until you delete that here.

This flow requires Plex Media Server 1.41.9 or newer and a Plex account that is
permitted to use server downloads/transcoding. A failed item stays on the
Downloads tab marked **Download failed**. Tap it to choose **Redownload** or
**Remove**. A redownload resumes or prepares the file again, rechecks the
current content rules, and needs a connection to the same server and profile.
If it cannot start, the failed item stays so you can try again later. Failed
items also appear in the parent-gated Manage Downloads screen.

The Downloads tab shows your downloads as a poster grid. The button in its
title row switches to a list. On iPhone and iPad, in both orientations, the
grid's posters line up in even columns that fill the screen's width. A wide
video takes two columns, and the titles in a row start on the same line. If
every download is a wide video, they line up like a video library's
thumbnails instead. With the iPhone held sideways the posters are smaller, so
a whole poster fits on screen.

## Download rules

- A download must be allowed by the current content policy, and so must each
  episode of a season or show.
- Each download belongs to the server and profile (Plex Home user or Jellyfin
  user) that created it, and only that profile sees it.
- The first time this version runs, Plinx moves the profile records that
  earlier versions kept for each download onto the downloads themselves.
  A download that was partly watched offline before the update resumes where
  that profile left off.
- A download with no profile record, such as one made before Plinx tracked
  profiles, belongs to no profile. Children never see it. A parent sees it
  under **Other downloads** in Manage Downloads and can delete it there, but it
  cannot be played. This includes older downloads that earlier versions showed
  to every profile; download them again from the profile that should have them.
- Signing in with a profile never takes over downloads that have no owner or
  belong to another profile.
- Plinx validates download integrity before it becomes available to play.
- HTML, JSON, XML, empty, truncated, and unsuccessful HTTP responses are never
  promoted to playable media.
- A title that later becomes blocked by a parent setting remains unavailable,
  even if it was downloaded earlier.

Use the Downloads tab to monitor, play, or remove offline media. If an item is
not available, reconnect to the intended server/profile and confirm the parent
rating and library settings still allow it.

During an internet or server outage, the profile's downloads stay available.
**Log Out** hides every download until the profile that made it signs in
again, but does not delete the media files.

When Plinx opens, it shows its loading screen while it signs in again and
tries the profile's servers, and goes straight to Home as soon as a server
answers. It never shows the offline view or a "not connected" message while it
is still starting. If no server has answered after five seconds, or sooner when
the device has no network at all, Plinx continues as before: the offline
Downloads view when the profile has downloads, otherwise Home, sign-in or the
**Connection unavailable** screen. Once Plinx is open, a lost connection shows
at once. Downloads is
then the whole app: a compact **Connection unavailable** banner with
**Try Again** sits above the Downloads title and never covers the downloads.
Downloads has no back button in this state, because the other tabs need a
connection. When a server can be reached again, the whole app comes back on
its own, on the tab the child was on before the connection dropped. If Plinx
opened without a connection, the child stays on Downloads, now with every tab
back. A video playing from Downloads keeps playing.
When the network comes back, Plinx retries on its own; **Try Again** shows
progress while a retry runs, which VoiceOver reads as "Reconnecting".

Apple TV has no downloads. When none of the profile's servers can be reached,
or Plinx could not find any server for the profile, Apple TV shows a
**Connection unavailable** card with **Try Again** instead of empty rows.

iOS can start Plinx in the background to finish a download, even while the
device is locked. Saved sign-ins and the server list Plinx keeps for offline
starts can only be read while the device is unlocked, so that start may find
no servers. Plinx connects its servers again as soon as the device is unlocked
or the app is opened, with or without a network; offline, the profile's
downloads appear as usual. Nothing is signed out: only **Log Out** removes
access.

The first time this version opens, Plinx moves your sign-in to accounts and
profiles, which needs a connection to Plex. If the device is offline then, for
example when the app updated at home and is first opened on a plane, the
offline Downloads view shows the downloads of the profile that was last signed
in before the update, and only that profile's, below the same banner. Other
profiles' downloads stay hidden until the update finishes and that profile is
chosen. The update finishes on its own when the network comes back. If the
device was locked when the updated app first started, Plinx tries again once
the device is unlocked. On a network that cannot reach Plex, Plinx shows only
the **Connection unavailable** card, without downloads, until the update can
finish; it never guesses whose sign-in it is holding.
