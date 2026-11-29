---
sidebar_position: 6
---

# Optional Youtarr integration

Youtarr is an optional, parent-configured local service. It is disabled by
default, and its videos appear in the **Discover** tab only after a parent
saves a connection and explicitly turns on **Show Videos in Discover**.

## Connecting

Enter the address you open Youtarr at, such as `https://youtarr.example.com`.
Plinx removes a trailing `/api` or `/external-api/v1` on its own. Youtarr
keeps its external API off until the server sets `EXTERNAL_API_ENABLED=true`;
while it is off, Plinx says so instead of showing a generic error. If the
address opens the Youtarr website rather than its API, Plinx says that too.
When an authentication proxy protects Youtarr, turn on **Send Additional
Header** and enter the header the proxy lets through.

## Safety and access

Plinx checks Youtarr capabilities before showing catalog or request features.
Returned videos are filtered again on-device by both the Youtarr permissions
and the current Plinx rating policy. Unknown media types and unknown ratings
stay hidden unless both policies clearly permit them.

When Youtarr has requestable videos but every result is above the current
profile's rating limit, Discover says that nothing matches the profile instead
of describing the server catalog as empty. A parent can then review the
channel ratings in Youtarr or the profile rating ceiling in Plinx.

An API key must also be granted access to at least one channel in Youtarr.
Changing the Plinx profile rating does not grant channel access. If Discover
reports that no videos are available to the connection, a parent should check
both the key's channel grants and its rating rules in Youtarr.

## Discover

Discover combines eligible videos from all indexed channels into one discovery
feed. It shows newest videos in a landscape rail, then a separate channel
browser, and then the remaining landscape video grid. The feed is specifically
limited to videos that are not already downloaded and do not already have an
active request. Sending a request removes that video from Discover after
Youtarr confirms the result; an open Video Details then shows the request's
status (Waiting for a grown-up until a parent approves it), the same as My asks.
If the video had already been asked for and Youtarr doesn't say where that
request is, it shows **Asked**.

Video artwork is loaded through the configured Youtarr service. Plinx does not
contact a public thumbnail host directly or expose thumbnail links in the
kid-facing interface.

Discover keeps its current catalog visible while refreshing. Leaving the tab or
starting a newer refresh cancels obsolete requests silently; only a genuine
first-load connection failure replaces the catalog with the retry screen.
Leaving the tab also closes a channel or My asks page opened from it, so
Discover always opens on its first page.

When the family's Seerr server is also available to the profile (a test build
feature for now; see the [parent guide](parent-guide.md)), Discover becomes one
page with filter chips: **All** mixes the videos with movies and shows,
**Movies** and **Shows** narrow to Seerr titles, and **Videos** shows the
Youtarr videos. Its search button opens Search, which finds videos together
with library titles and Seerr titles.

Search finds Youtarr videos whenever Discover shows them: they appear in a
**Videos** section under the library's results.

## Requests and video details

Each video card shows one state line under the artwork: **Ask** while the
video can be asked for, **Asked** once it was, **On its way** while Youtarr is
downloading it, and **Video** once it is downloaded. Selecting the card opens
Video Details with larger landscape artwork, a full-width request button
(after asking, it shows the same status as My asks, such as Waiting for a
grown-up), duration and rating, and the additional description and technical information
available from Youtarr. This detail view stays inside Plinx and does not
provide links to YouTube or other external sites.

Press and hold a video card to choose More Info or its available request action
without opening the detail screen first. Discover loads more catalog pages only
as the child reaches the end of the rendered video feed; it does not download
the full catalog up front.

My asks lists requested videos, and the profile's Seerr asks when Seerr is on,
grouped by one shared status: Ready to watch, On its way, Waiting for a
grown-up, Not this time and Something went wrong. Each video shows its
thumbnail and channel. A cancelled request is not listed.

## Privacy and credentials

The connection address is stored on-device and the API key is held in the
system Keychain. If an authentication proxy protects Youtarr, a parent can
also configure one additional authentication header; its name and value are
stored together in the Keychain. Plinx sends these credentials only to the
configured Youtarr service and does not log them or response bodies. Turning
off the additional header and saving the connection deletes that header.

Saved secret fields display a password-style mask to show that a value exists.
The mask is only an indicator: Plinx does not place the saved secret into the
settings form.

For the technical transport and privacy rules, see [Youtarr privacy and safety](../security/youtarr-privacy-and-safety.md).
