---
sidebar_position: 6
---

# Apple TV guide

Plinx 2026.08 supports streaming on Apple TV. Sign in and choose a server and
profile through the parent-managed setup flow before handing the remote to a
child.

## What works on Apple TV

| Task | Apple TV | iPhone and iPad |
|---|---|---|
| Browse, search, and play approved Plex or Jellyfin media | Yes | Yes |
| Parent gate, rating limits, and library visibility | Yes | Yes |
| Parent server management (Settings > Manage) | Yes, without Edit Metadata | Yes |
| Optional parent-configured Youtarr videos in Discover | Yes | Yes |
| Download and offline playback | No | Yes |

Youtarr remains optional and parent-configured. Apple TV never opens external
YouTube links from a kid-facing surface. When Discover also shows Seerr titles
(only for a profile with a working Seerr link), press
Down from the header to reach the filter chips (All, Movies, Shows, Youtarr)
and My asks, and Down again for the rows; Up from the chips returns to the
header. Each row ends with a **See all** card; select it to see everything in
the row. A Seerr title page opens with **Ask a grown-up** focused. Press Up
for its **Back** button, and Up again for the header. Search then
shows its results in rows: **Watch Now**, **Ask a Grown-Up** and **Youtarr**;
press Down from the search field to reach them. Set Seerr up for each kid as
the [parent guide](parent-guide.md#seerr-requests) describes;
**Approve Requests in Seerr** on Apple TV shows the address to open on
another device.

Selecting a Youtarr video opens its Video Details on **Back**, never on the
request button, because Plinx sends a request as soon as **Request** is
pressed, without asking for a parent PIN first. The request then waits for a
grown-up to approve it, as **My asks** shows. Press Down to reach
**Request**, and Select to ask.

## Use the Siri Remote

Use Up, Down, Left, and Right to move the visible focus ring. Press Select to
open the focused item or activate a control. Press Menu to dismiss a sheet or
return to the previous level. Settings remain behind the parental gate; unlock
them before changing profiles, servers, ratings, or library visibility.

Settings lists its sections on the left and shows the selected section on the
right. Move down the list to see each section, and press Right to change its
settings. Pages you open inside a section show their path at the top. Press
Menu to go back one page, again to return to the section list, and once more
to close Settings, which locks it again. Apple TV has no Downloads and
storage section, and About and legal shows the source, privacy, and support
addresses as text to visit on another device.

**Manage** works on Apple TV as on iPhone and iPad (see the
[parent guide](parent-guide.md#manage)), with the remote: choose a server,
then a library or **Find a Title**. Select the search field to type with the
on-screen keyboard; results, libraries, seasons, episodes and every action
are rows you reach with Up and Down. **Edit Metadata** is not offered on
Apple TV; use an iPhone or iPad for it. When **Delete from Server**,
**Unmatch** or **Empty Trash** asks for your parent PIN, the same number pad
as the parental gate appears: move to each digit, press Select, then select
**Confirm**. Press Menu to cancel.

Press and hold Select on a media card to open Quick Actions without also
opening or playing the card. The menu opens on **Play**, and can also mark
playable media watched or unwatched and open More Info. Press Menu to close
it. Closing it, going back from the More Info page it opened, or closing the
player it started all return you to the card you held. Library Recommended,
Browse, and Collections use the same interaction as Home, Search,
Collection, and Playlist screens. Most
rows on a library's Recommended tab end with a **See all** card; select it to
open a page with all of the row's titles.

A page you open from a row, such as a collection, a playlist, a See all page
or a person, shows **Back** and the page's name at the top and opens with its
first title focused (a playlist opens on **Play**). Press Up from the first
row to reach Back, and Up again for the header. Press Menu to go back.

A More Info page opens with **Play** (or **Resume**) focused. Press Up for
**Back**, and Up again for the header; Down from the header returns to Play.
On a More Info page, use the watched-state button in the row of buttons under
Play. A related row near the bottom of the page that has more titles than it
shows ends with a **See all** card too.
The player has no Quick Actions: holding Select during playback belongs to
the control you are on, and never opens a menu over the video.

Download actions are intentionally absent on Apple TV. Use an iPhone or iPad
when a parent needs to save authorized media for offline playback.
While a saved account reconnects, Apple TV shows loading and offers Retry if
the connection fails. The browsing tabs appear when streaming is ready;
Downloads does not appear.

## When the media server can't be reached

If none of the profile's servers can be reached, Apple TV shows a
**Connection unavailable** card in place of the browsing tabs: "Plinx can't
reach your media server. Make sure it's turned on, then try again." Choose
**Try Again** to reconnect; Plinx waits a few seconds for a server to answer
and returns to the tabs as soon as one does. If the Apple TV itself has no
network, the card asks you to connect first.

The card does not appear while Plinx is still connecting. Once shown, it
stays while **Try Again** runs, and the button keeps its focus, so you can
press it again when the retry ends. The Plinx header, Settings, and Discover
(when a parent set up Youtarr) stay available while it is shown.

## Troubleshooting

- If a server is missing, confirm the selected Plex account and profile can see
  it (or that the Jellyfin server and user are correct), then open **Accounts
  and servers** in protected settings to reconnect or choose it again.
- If the **Connection unavailable** card stays up, make sure the media server
  is turned on and reachable from the Apple TV's network, then choose **Try
  Again**.
- If focus seems lost, press Menu to dismiss the current sheet and use the
  directional controls to select a visible action. Every primary Apple TV
  action is intended to be reachable by remote navigation.
- If a title is not visible, a parent should check the active rating ceiling
  and library visibility. Plinx applies those rules before display and again
  before playback.
- If Youtarr is not visible, confirm that a parent configured the service and
  that the selected profile and content policy allow eligible videos.
