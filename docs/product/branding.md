# Plinx Branding Guide

## Purpose

This file is the canonical branding and design-language guide for Plinx. It exists so future work can follow the actual product language already in the app instead of re-deciding the same visual rules.

When screenshots, old notes, or memory conflict with code, the code-backed sources named in this document win.

## Source Of Truth

### Canonical asset sources

- `assets/branding/` for reference exports, logos, app-store material, and reusable marketing assets
- `assets/branding/brand-manifest.json` for identity colors, spacing, and export rules
- `scripts/branding/generate-assets.mjs` for deterministic vector tracing and platform exports
- `PlinxApp/Resources/Assets.xcassets/` for packaged runtime assets
- `PlinxApp/Resources/LaunchScreen.storyboard` for launch-screen asset usage

### Canonical code sources

- `Packages/PlinxUI/Sources/PlinxUI/Brand/PlinxBrand.swift`
- `Packages/PlinxUI/Sources/PlinxUI/Tokens/ColorRoles.swift` (color roles)
- `Packages/PlinxUI/Sources/PlinxUI/Tokens/TypeRoles.swift` (text roles)
- `Packages/PlinxUI/Sources/PlinxUI/Tokens/Radius.swift` (corner radii)
- `Packages/PlinxUI/Sources/PlinxUI/Tokens/Motion.swift` and `Tokens/Metrics.swift`
  (generic layout metrics); the rail spacing and card sizes of each
  `MediaCarousel.Layout` live next to the rail in
  `PlinxApp/Core/Views/Media/MediaCarousel.swift`
- `Packages/PlinxUI/Sources/PlinxUI/Components/PlinxButtonStyle.swift` (buttons, chips, the press)
- `Packages/PlinxUI/Sources/PlinxUI/Components/PlinxMediaCard.swift` (the media card, its badge, progress, rating chip,
  status line and placeholder)
- `PlinxApp/Views/Common/MediaItemCard.swift` (the card adapter for app items and its touch contract)
- `Packages/PlinxUI/Sources/PlinxUI/Components/PlinxStateView.swift` (empty, error, offline and unavailable states)
- `Packages/PlinxUI/Sources/PlinxUI/Components/PlinxPageHeader.swift` (the one iPhone and iPad page header and
  its `PageHeaderMetrics`)
- `Packages/PlinxUI/Sources/PlinxUI/Components/PlinxRequestStatusBadge.swift` (where a child's ask stands; the
  status model is the app's `KidRequestStatus`)
- `Packages/PlinxUI/Sources/PlinxUI/Components/PlinxHairline.swift` (the one-pixel `strokeSubtle` rule between
  rows and under the search bar; never a system `Divider` tinted over)
- `Packages/PlinxUI/Sources/PlinxUI/Surfaces/PlinxGlass.swift` (glass roles and variants)
- `Packages/PlinxUI/Sources/PlinxUI/Surfaces/PlinxVideoScrim.swift` (the dark gradients drawn straight on video)
- `Packages/PlinxUI/Sources/PlinxUI/Surfaces/PlinxRowSurface.swift` (the plate of a selectable Apple TV list row)
- `Packages/PlinxUI/Sources/PlinxUI/Surfaces/PlinxFocusSurface.swift`
- `Packages/PlinxUI/Sources/PlinxUI/Surfaces/PlinxCardFocus.swift`
- `Packages/PlinxUI/Sources/PlinxUI/Mascot/PlinxLoadingStateView.swift`
- `PlinxApp/App/ThemeExtensions.swift` (accent palette, preferences and chrome buttons)
- `PlinxApp/App/AppearanceSetup.swift`
- `PlinxApp/Views/Common/PlinxBrandLogoView.swift`
- `PlinxApp/Views/Common/PlinxBrandedLoadingView.swift`
- `PlinxApp/Views/Auth/SignInView.swift`
- `PlinxApp/Views/Auth/PlinxOnboardingChrome.swift`
- `PlinxApp/Views/Auth/ProfileSwitcherView.swift` and
  `ProfileSwitcherView+tvOS.swift`
- `PlinxApp/Views/Player/PlinxPlayerControlsView.swift`
- `PlinxApp/Views/Player/PlinxPlayerTimelineView.swift`
- `PlinxApp/Views/ParentalGateView.swift`
- `PlinxApp/Views/RootTabView.swift`
- `PlinxApp/Views/KidsMainTabPicker.swift`
- `PlinxApp/Views/PlinxTVFocusCoordinator.swift`
- `PlinxApp/Views/Settings/PlinxSettingsChrome.swift`,
  `PlinxSettingsControls.swift` (`PlinxSettingsPage`, rows, choices and
  toggles) and `PlinxSettingsShells.swift` (the iPhone section menu and the
  iPad sidebar)
- `PlinxApp/Views/Settings/Manage/` (the Manage section: `ParentManageView`,
  the server, library and title pages, and `ParentPINConfirmationView`, which
  reuses the parental gate's number pads)

### Canonical semantic hooks

UI tests read design roles as accessibility values. Every hook goes through
`plinxDesignSemantic(_:)` (`PlinxButtonStyle.swift`), which sets the value in
Debug builds only, so VoiceOver never reads a design name in a shipped app. UI
tests run in Debug. `BrandingAssetsTests.test_sourcesUseOneDesignSystem` fails
on a branding hook set with a bare `accessibilityValue`.

- `PlinxBrandingSemantics.fullColorLogoAssetName`, and each logo's asset name
  (`PlinxBrandLogoView`)
- `PlinxBrandingSemantics.parentalGateTitleColorValue`,
  `parentalGateUnlockStyleValue` and `parentalGateTVUnlockStyleValue`
- `PlinxBrandingSemantics.signInPrimaryButtonStyleValue`
- `PlinxBrandingSemantics.heroLoadingStyleValue`
- the button roles: `plinxPrimary`, `plinxSecondary`, `plinxDestructive`,
  `plinxBrand`, `plinxChip`, `plinxChipSelected` and `plinxTile`
- the Apple TV player, profile and track hooks (`darkPlinx…`,
  `profilePlinxSurface`, `selectedPlinxTrack`)

### Code beats screenshots

Screenshots in `screenshots/` are useful references, but they are not the authority when the shipped theme has changed. If a screen is restyled, update this file and tests first; refresh screenshots second.

## Brand Definition

Plinx should feel like:

- safe for children
- calm for parents
- playful without chaos
- premium without looking corporate
- tactile and soft instead of sharp or austere

The current visual language is:

- deep dark application shell for media browsing
- restrained lime/teal ambient light on selected branded dark-shell surfaces
- translucent liquid-glass interaction surfaces
- soft rounded geometry with strong corner radii
- clear white foreground text on dark shells
- accent-driven interactive feedback, with green as the default but user-selectable accents allowed

## Brand Pillars

### 1. Safety first

The brand must communicate calm control, not stimulation overload. Even when playful, it should still feel supervised, trustworthy, and intentional.

### 2. Soft physicality

Buttons and panels should feel touchable and slightly squishy. This comes from:

- frosted material
- bright edge highlights
- depth shadows
- short, deterministic easing with a static Reduce Motion alternative
- continuous-corner geometry

### 3. Friendly contrast

Plinx relies on clear contrast, but avoids harsh neon-on-black or generic gamer styling. The palette uses softened greens, teal, white, charcoal, and muted neutrals.

### 4. Branded simplicity

The UI should not look busy. Large branded moments belong on entry, gate, and shell surfaces. Content rows themselves stay fairly restrained so poster art remains readable.

## Visual Signature

The most recognizable Plinx combination is:

- deep green-black app shell
- contextual lime/teal ambient light on entry, loading, and empty states
- full lime-to-teal color on the parental gate and other intentionally saturated brand moments
- white or very light text
- green/teal accent action affordances
- rounded translucent panels and controls
- Plink Loop mark and friendly rounded wordmark used sparingly but confidently

If a new surface does not look like it belongs beside the home screen, parental gate, settings screen, and sign-in flow, it likely needs to be adjusted.

## Logo System

### Primary runtime logo assets

- `BrandMarkColor`
- `BrandMarkWhite`
- `BrandMarkCharcoal`
- `BrandWordmarkWhite`
- `BrandLockupOnLight`
- `BrandLockupOnDark`
- `BrandLockupWhite`
- `BrandLockupStackedOnGradient`

### Preferred usage

Use `BrandLockupOnLight` when:

- the logo sits on a neutral or softened surface
- the logo appears inside a contained hero panel
- the background is light enough or desaturated enough for the full-color mark to read clearly

Use `BrandLockupOnDark` when the logo sits directly on the dark shell. Use
`BrandLockupWhite` when the logo sits on the canonical lime-to-teal gradient or
another saturated brand-color surface. This keeps both the loop and wordmark
clearly visible instead of layering the gradient loop over a similar gradient.
Use `BrandWordmarkWhite` below the hero loading beacon when the animated mark
and wordmark need to remain independent. Use
`BrandLockupStackedOnGradient` when:

- the background is a dedicated saturated gradient
- the surface is a full-screen branded moment
- the logo is functioning as a centered gate emblem

### Logo behavior rules

- Never substitute Strimr branding or upstream app art.
- Never reconstruct the loop or wordmark from live text, symbols, or ad hoc shapes.
- Never recolor the logo ad hoc in SwiftUI.
- Never stretch, crop, rotate, outline, or shadow the logo differently per screen unless the asset itself was designed for that purpose.
- Do not use the logo as repeated decoration in content-heavy browsing screens.
- Keep the logo as a hero or anchor element, not background wallpaper.

### Sizing guidance from current app usage

- `PlinxBrandLogoView` defaults to `maxWidth: 240`
- sign-in uses a 132-point lockup on compact layouts and a 176-point lockup
  on spacious iPad layouts as a compact anchor above the connection headline
- the home header lockup fills the existing chrome row: 195 by 52 points at
  the default button size, capped at 56 points high
- the home header uses the approved lockup mark and wordmark with the internal
  gap reduced by 50% to keep the identity compact in the tab chrome
- tvOS sign-in uses a much larger logo treatment

Default rule:

- 220-280 pt max width for standard hero/logo moments on iPhone and iPad
- larger only for dedicated onboarding, app-transition, or tvOS hero layouts

The persistent tvOS shell uses a compact 220 by 52-point lockup on Home only.
Every other root destination replaces that leading lockup with its contextual
title; a library detail uses the library name and Settings uses `Settings`.
The title and the lockup's Plinx mark start on the Apple TV content edge
(`LayoutMetrics.tvContentEdgeInset`): the lockup gives back the mark's own
inset in it (`PlinxTVShellMetrics.brandMarkInset`), so the mark, not the
lockup's box, stands on the edge. A library detail screen (its Recommended,
Browse and Collections tabs) adds no second title and no page-level Back: the
persistent Library destination and the remote's Menu do that job. A page
pushed on top of a tab keeps the tab's title in the shell and starts with its
own band below it: a labeled Back, then the page's title (a collection, a
playlist, a See all page, a person, My asks, a Discover section page, a
Youtarr channel), or the labeled Back alone above a title page's own title
column (see "Media-detail actions" and "List rows, hub and person pages").
Parent-only Settings subpages also show a visible Back below the shell, so a
parent can pop a subpage without leaving and re-entering the gate.

## Loading hierarchy

Loading is semantic rather than screen-specific. Use `PlinxLoadingStateView`
and choose one role:

| Role | Presentation |
|---|---|
| `appTransition` | Full identity beacon plus the canonical app-owned wordmark, reserved for launch/session hydration/first load |
| `content` | Regular beacon inside an established page; delayed briefly to prevent flashes |
| `inline` | Compact logo-free perimeter inside an existing action or row |
| `playback` | High-contrast medium beacon on black video for preparation and buffering |

Card rails and grids show the card placeholder
(`PlinxMediaCard.placeholder(shape:width:artworkHeight:showsLabels:showsStatus:metadataLineCount:)`,
which draws `PlinxMediaCardPlaceholder`: the card's footprint in
`surfaceSubtle`, its artwork block and then a bar for each label line the card
draws, in that line's type role) while their first page or next page loads;
whole screens use the `content` beacon. By default the placeholder draws a
title bar and one metadata bar. A page of rails from several sources, such as
Discover, gives each expected rail its own placeholder under its real title
rather than one beacon for the page, so sections settle one by one and the
page scrolls meanwhile; a rail that comes back empty fades out
(`Motion.crossfade`). On Apple TV a Discover placeholder card, in a rail or a
Seerr grid, also draws the loaded card's state line and each of its metadata
lines (`showsStatus`, `metadataLineCount`), so the rail or grid keeps its
height when its cards arrive.

Visible and spoken labels must arrive as caller-resolved
`LocalizedStringResource` values. Never pass a localization key as ordinary
display text. Indeterminate native full-screen spinners are not part of the
Plinx language; determinate progress bars and genuinely compact action progress
remain valid.

Loading and focus transitions use 180-240 ms easing. Reduce Motion renders a
static complete loading perimeter and suppresses focus scaling. Do not add
random tilt, repeated bounce, or independently animated logo pieces.

## Empty, error, offline and unavailable states

Every screen draws these four states with one view, `PlinxStateView`. It
shows one static glyph (`IconSize.state`: 64 points, 88 on Apple TV) in the
accent on a `surfaceSubtle` circle, a `sectionTitle` and a `bodyText` message in
`textSecondary`, at most 320 points wide (640 on Apple TV). Nothing animates,
so Reduce Motion has nothing to remove; a state never bounces or spins.

| Kind | Glyph | Default copy | Action |
|---|---|---|---|
| `.empty` | `sparkles.tv` | "Nothing here yet" / "Ask a grown-up to add videos." | None |
| `.error` | `wifi.exclamationmark` | "We couldn't reach your videos" / "Check the Wi-Fi, then try again." | Secondary "Try again" |
| `.offline` | `wifi.slash` | "You're offline" / "Your downloads still work." | Secondary "Go to Downloads", when a screen passes the action |
| `.unavailable` | `eye.slash` | "This isn't available" | None |

- Kid screens use the default copy. They never show a server's error text, and
  an empty playlist or library never hints that the content controls hid
  something.
- Try again draws only on `.error` and Go to Downloads only on `.offline`; the
  view ignores either action on any other kind.
- No kid screen shows `.offline` today, so Go to Downloads never shows: when
  every server is unreachable and the profile has downloads, the tab shell
  replaces every tab with the offline Downloads root (`showsOfflineDownloadsRoot`).
  The state view keeps the action for a screen that needs it later.
- The Downloads tab's own empty state is `PlinxStateView(.empty)` with the
  Downloads copy.
- Search's empty page on Apple TV is `PlinxStateView(.empty)` too, titled
  "What would you like to watch?" with no message. It stands centred in the
  space below the field, as do Search's loading, no-results and error states
  and its typing prompt, so the page never scrolls before there are results.
- `.unavailable` always uses its fixed copy, so it can never name a title the
  safety boundary refused. A screen whose server left the profile shows it.
- Parent screens (Manage sheets, profiles, server details, subtitle search)
  may pass their own title and the service's message.
- Loading is not one of these states: use the loading hierarchy above.

## Selection and focus

Selection is persistent state; focus is the live remote target. They must be
visually distinct:

- selection uses an accent fill, indicator, or checkmark that remains visible
- live focus adds the shared brighter gradient ring, restrained scale, and shadow
- shape, ring, and/or icon changes accompany color so focus is never conveyed by color alone
- exactly one element should be visibly focused after a tvOS screen settles

The Apple TV root shell is persistent and owns the Home-only Plinx lockup,
contextual destination title, primary destinations, and Settings action.
Moving focus across destinations does not switch screens; Select activates
one. Header hover is transient: it never changes which content region receives
a Down request, and selecting a destination immediately aligns the screen,
selection styling, and live header focus on that destination. Moving Up from
content returns to the owning active destination, including Library for its
nested screens. Only the active tab stack is mounted, so hidden content cannot
remain a focus candidate. Its compact glass capsule is a top-layer overlay
rather than a reserved full-width band: the capsule stays centered
independently of the leading identity, while heroes and backgrounds can
continue behind both.
Scrollable foreground content reserves only enough initial clearance to remain
readable and focusable. A Down request from the shell must always reassert a
real focus transfer into the visible content region, including immediately
after switching from Library back to Home.
Returning Up is one atomic focus handoff: the active page requests its owning
header destination before releasing local focus. Never clear page-local focus
first, because an unfocused frame lets tvOS briefly choose the geometrically
nearest navigation item.

Main-navigation selection never uses a title underline on iOS, iPadOS, or
tvOS. Accent fill plus icon/text color and the shared ring provide the selected
cue. On tvOS, the ring, fill, content, shadow, and optional scale form one focus
surface so the ring always follows the scaled outer shape. Reduce Motion keeps
the fill and ring while resolving the scale to 1.0.

Two focus treatments exist, both in `Packages/PlinxUI/Sources/PlinxUI/Surfaces`:

- `plinxFocusSurface(isSelected:isFocused:style:)` for buttons, rows and chips:
  the gradient ring, an optional accent fill and a restrained scale.
  `PlinxFocusSurfaceStyle.calmPremium` is the default; `.tvButton(cornerRadius:)`
  adds a 12% accent fill for Apple TV buttons (every `PlinxButtonStyle` role and
  chip, and controls that must draw their own button body); `.tvSettings(cornerRadius:)`
  is the Settings variant (no scale, accent fill 14%).
- `plinxRowSurface(isSelected:cornerRadius:)` is the plate under a selectable
  Apple TV list row, such as the player's panels: `surfaceSolid` with a
  `strokeSubtle` hairline, or, while selected, a 14% accent fill with a 1.5-point
  accent 50% outline. Focus goes on top with `.tvSettings`.
- `plinxCardFocus(isFocused:cornerRadius:)` for media artwork, the only card
  focus on Apple TV: a 4-point accent ring just outside the artwork, an accent
  glow and a 1.08 scale, applied to the artwork only. Whole-card buttons use
  `.buttonStyle(.plinxCard(cornerRadius:))`. Labels are never dimmed, and
  Reduce Motion drops the scale but keeps the ring. Upstream's lift-only card
  focus is gone. The See all card at the end of an Apple TV rail
  (`PlinxSeeAllCard`) takes the same card focus on its tile and presses like
  the cards (`PlinkButtonStyle`).

## Settings surfaces

Settings remains parent-gated. iPhone and iPad keep touch-native grouped
navigation over the ambient shell. tvOS uses large dark-glass rows with the
shared focus surface, deterministic first-focus restoration, and explicit Move
Up/Move Down actions instead of drag-only reordering. Legal, privacy, support,
and source links stay inside this gated surface and never appear in kid-facing
navigation. Focused tvOS Settings controls remain at 1.0 scale with white
content, a 14% accent tint, a 3-point accent-gradient ring, and a restrained
shadow; do not layer the native bright focus plate over this treatment.
Every tvOS Settings row stands on one plate, `PlinxSettingsRowPlate`
(`surfaceSubtle`, `Radius.row`, at least 76 points tall, content 22 points in
from its edges). A button row draws it through its button style; a row whose
own controls take focus draws it with `plinxSettingsControlRow()`, so Maximum
Playback Level's minus and plus, Appearance's steppers (Button size, Banner
artwork count) and Home screen's section-order rows, with their Move Up and
Move Down arrows, sit on the same plate as the rows around them, and the plate
itself never takes focus. The split ignores the horizontal safe area and pads
by `LayoutMetrics.tvContentEdgeInset` itself: the sidebar's plates start on
the leading content edge under the shell's Settings title, the detail rows end
on the trailing one, and the detail column's title, breadcrumb, Back and
section headers start on the column's leading edge, in line with its rows.
Each column's scroll view reaches past its column by the room the focus glow
needs, so no row's ring is clipped and no row is inset.
tvOS Search and Settings text and secure-entry controls use one Plinx-owned
dark rounded surface, white entered text, subdued light placeholders, and the
shared gradient focus ring. Their native keyboard host remains visually
transparent so the system white editing plate cannot appear. Never layer a
Form row plate or a second field capsule behind that surface.

### Clear-space rule

Maintain clear space around the mark equal to at least 25% of its width. For a
lockup, use at least the height of the lowercase `i` dot. Do not let labels,
controls, or cards sit tightly against the identity.

## Color System

## Design tokens

The color roles live in `Packages/PlinxUI/Sources/PlinxUI/Tokens/ColorRoles.swift`.
Their names follow upstream Strimr's design system, so hand-ports stay cheap;
their values are Plinx's. A screen does not declare its own colors: if a role is
missing, add it there and document it here. `PlinxUI` `TokenTests` and
`BrandingAssetsTests` pin these values and their contrast on the shell.

| Token | Value | Role |
|---|---|---|
| `appBackground` | `PlinxBrand.shell` / `#0B120E` | default screen background; no asset-catalog color duplicates it |
| `textPrimary` | white | titles and body copy |
| `textSupporting` | `Color(white: 0.82)` | onboarding and supporting copy, section supporting text |
| `textSecondary` | white 65% | metadata |
| `textTertiary` | white 55% (6.2:1 on the shell) | the quietest text; never lower on kid screens |
| `selectionAccent` | `.accentColor` | selected states and accent stripes |
| `surfaceSubtle` | white 8% | quiet fills, rows |
| `surfaceRaised` | white 14% | raised fills, resting chips |
| `surfaceSolid` | `PlinxBrand.surface` / `#18211D` | opaque surface on Apple TV and behind focus |
| `strokeSubtle` | white 18% | hairlines (`PlinxHairline`) |
| `strokeHairline` | white 8% | the faint outline of a card, tile or row surface; the media card's hairline |
| `strokeAccent` | accent 42% | resting stroke of chrome and glass controls |
| `overlayScrim` | black 60% | dims what sits behind a modal or panel |
| `heroShade` | black 20% | light dim over hero artwork on media detail, so the title and actions read |
| `badgeBackground` | black 65% | status badges over artwork |
| `progressTrack` | white 30% | watch-progress track |
| `progressBuffered` | white 55% | buffered part of a timeline |
| `progressFill` | `.accentColor` | watch progress; progress is state. The player timeline draws its own colors |
| `destructive` | `Color.red` | log out, delete, remove |
| `warning` | `.orange` | the one caution color |
| `success` | `.green` | done: saved, downloaded, connected; never the only cue |

Identity colors stay in `PlinxBrand`: lime `#9EEE73`, teal `#399E91`, shell
`#0B120E` and surface `#18211D`. The accent is always the root `.tint()` from
the selected `PlinxAccentColor`; nothing reads a fixed teal "accent". Live TV's
indicator and guide colors live next to Live TV
(`PlinxApp/Core/Features/LiveTV/LiveTVStyle.swift`); they are not shared roles.

Rules:

- Use `appBackground` for dark-shell screen roots.
- Use white for dominant titles on dark surfaces.
- Use `textSupporting` for supporting titles and copy where a neutral light-gray is needed.
- Do not introduce purple-tinted neutrals for section titles or dark-shell chrome.

## Identity gradient

From `PlinxBrand.gradient`:

- top color: lime `#9EEE73`
- bottom color: teal `#399E91`
- direction: top to bottom

This is the canonical identity gradient and should be used for:

- the loop mark
- default app-icon background

## Documentation site

The public documentation site uses the same identity endpoints as the app:

- lime `#9EEE73` for high-emphasis actions on the dark hero and primary links
  in dark mode
- teal `#399E91` for primary links in light mode and the hero action hover
- shell `#0B120E` for dark navigation and foreground text on lime

Do not substitute a separate teal or green palette for the website. Supporting
hover shades may be derived from the two identity endpoints, but every primary
accent must resolve to lime or teal.

The repository README opens with the same look: a banner with the dark lockup,
the site's headline and lime tag line beside the app on iPad and iPhone, then a
card for each highlight. `scripts/release/frame_readme_art.mjs` draws them from
the site's home-page art into `docs/assets/readme/`. The README itself stays
short and links to this site for every guide.

The sticky navigation bar must remain opaque enough to preserve text and logo
contrast while content scrolls beneath it. Use a near-opaque white surface in
light mode and the canonical shell in dark mode. Do not make the navigation
transparent over the homepage hero.
- the existing tvOS sign-in portal
- the parental gate
- selected dedicated marketing artwork

Do not replace it with arbitrary green gradients.

## Contextual ambient treatment

`PlinxAmbientBackground` keeps `#0B120E` as the stable base and introduces:

- a large lime source near the top-leading edge at 4-6% opacity
- a large teal source near the bottom-trailing edge at 6-8% opacity
- no required motion or meaning
- no placement beneath dense poster grids or controls when contrast suffers

Use it for sign-in surroundings, launch/hero loading, and spacious empty
states. The parental gate deliberately uses the full identity gradient instead.
Pure black remains appropriate for video playback.
- subtle dark vertical overlay for depth

Use this richer treatment for:

- onboarding
- sign-in/auth
- large hero brand-first moments

Do not use it behind dense content browsing surfaces; it is too loud for content-heavy screens.

### Onboarding surfaces

On iPhone and iPad, onboarding sits on the ambient dark shell with a compact
on-dark identity, left-aligned headline, step indicator, and glass primary
action. Compact layouts scroll rather than clip at larger Dynamic Type sizes;
wide iPad layouts can place the next-steps summary beside the sign-in copy.
Use the [sign-in rules](#sign-in) for the information sheet and sample-library
entry. There is no bright enclosing portal on these touch-device screens.

On tvOS, adapt the same hierarchy to one wide, overscan-safe portal:

- keep the full-color logo inside the portal as its first landmark
- place the large QR plate before the grown-up instructions in reading order
- preserve the grown-up cue, connection title, and kid-profile next-step copy
- keep the status and Refresh Code action grouped directly beneath the
  instructions instead of separating them with flexible empty space
- make Refresh Code the initial focus target and give it a dark-teal glass
  base, accent edge, inset white outline, subtle scale, and restrained glow;
  suppress the platform focus plate so the control remains recognizably Plinx
  while still reading clearly from couch distance
- align the status and action to the instruction column and keep the action
  narrower than that column rather than spanning the remaining portal width
- keep errors inside the instruction column instead of moving them below the
  portal or changing the portal's overall position

## User accent palette

From `PlinxAccentColor`:

| Accent | Current value |
|---|---|
| `orange` | system orange |
| `red` | `Color(red: 0.93, green: 0.15, blue: 0.15)` |
| `blue` | `Color(red: 0.2, green: 0.5, blue: 0.98)` |
| `green` | `Color(red: 16/255, green: 185/255, blue: 129/255)` |
| `teal` | `Color(red: 0.18, green: 0.72, blue: 0.72)` |
| `pink` | `Color(red: 0.95, green: 0.35, blue: 0.6)` |
| `yellow` | `Color(red: 0.98, green: 0.8, blue: 0.1)` |
| `purple` | `Color(red: 0.6, green: 0.28, blue: 0.98)` |

Rules for accent behavior:

- `green` is the default and the strongest expression of the current brand.
- User accent can change controls and emphasis, but must not change the foundational brand gradient.
- Accent applies to selected tabs, toggles, strokes, icons, pills, and button emphasis.
- New feature UIs should respond to `.accentColor` rather than hard-coding green.
- Even when accent is purple, the app should still read as Plinx because the shell, gradients, logo, and geometry remain constant.

## Color usage rules

### Preferred combinations

- dark shell + white title + accent control
- brand gradient + dark shell-colored text for the parental gate
- ambient shell + full-color identity for hero loading
- charcoal card + white label + muted gray secondary text
- accent stroke + low-opacity accent fill for interactive cards or buttons

### Avoid

- white backgrounds for normal browsing/settings shells unless the entire surface is a deliberate full-screen branded exception
- generic iOS blue buttons when the app already has accent-aware controls
- using orange as the dominant shell brand
- multicolor rainbow UI elements outside intentional content art or accent-picker contexts

## Typography

## Canonical scale

Text roles live in `Packages/PlinxUI/Sources/PlinxUI/Tokens/TypeRoles.swift`.
iPhone and iPad follow Dynamic Type; Apple TV has no text-size preference, so
its sizes are fixed. Cast names and characters keep full text contrast on Apple
TV whether or not the card is focused; focus changes only the avatar's ring and
lift, never the label's opacity.

| Role | iPhone and iPad | Apple TV | Use |
|---|---|---|---|
| `heroTitle` | `.largeTitle.bold()` | 56 bold | hero brand moments, detail titles |
| `sectionTitle` | `.title3.bold()` | 30 bold | rail and section titles, such as Home's rows |
| `tileTitle` | `.title2.bold()` | 38 bold | prompt and panel titles |
| `tileGlyph` | 30 bold | 30 bold | glyphs of the fixed-size touch-remote tiles |
| `tileGlyphProminent` | 44 black | 44 black | the touch remote's play and pause glyph |
| `tileGlyphLabeled` | 34 semibold | 34 semibold | a touch-remote glyph above the tile's own label (the tabletop Unlock tile's lock) |
| `actionGlyph` | `.title3.weight(.semibold)` | 32 semibold | the glyph of a title-page action (`PlinxActionLabel`) |
| `actionLabel` | `.caption.weight(.semibold)` | 22 semibold | a title-page action's label, up to two lines |
| `rowTitle` | `.headline` | 30 semibold | list and settings rows |
| `cardTitle` | `.subheadline.weight(.semibold)` | 24 semibold | media card titles |
| `cardMetadata` | `.caption` | 20 | card support text |
| `bodyText` | `.body` | 26 | explanatory copy |
| `facts` | `.subheadline` | 24 | metadata lines |
| `eyebrow` | `.caption2.weight(.semibold)`, uppercase | 18 semibold | the small label above a title |
| `badge` | `.caption2.bold()` | 18 bold | badges |
| `buttonLabel` | `.title3.bold()` | 28 bold | primary button labels |
| `secondaryButtonLabel` | `.headline` | 24 bold | secondary and destructive button labels |

Implementation note:

- Typography uses the SF Rounded system design throughout the app.
- The app root applies `.fontDesign(.rounded)` so system text in the shared
  `Core` and `Platform` screens inherits the same friendly treatment.
- Brand moments whose size is really layout, such as the 40 and 58-point
  sign-in headline and the home lockup, stay in `PlinxBrandLayoutMetrics`.
  The Apple TV shell's page title, which stands where Home shows the logo,
  is 44 bold (`PlinxTVShellMetrics.contextTitleSize`), and the Apple TV text
  entry's visible text mirrors its hidden UIKit field at 30 medium
  (`PlinxTVTextEntry.fontSize`). The shell's tab labels sit 16 points in
  from their selected pill (`PlinxTVShellMetrics.labelHorizontalPadding`).
- Apple TV system text styles run large (title 3 is about 48 points), so
  Apple TV screens use the roles: the title page's subtitle and tagline are
  `rowTitle`, its summary `bodyText`, its facts and ratings `facts` in
  `textSecondary`, its episode titles `cardTitle` (always `textPrimary`,
  watched or not); its content-rating and resolution badges are
  `MediaFactsLine`'s outlined badges (`badge`); the hero's facts and ratings
  are the title page's, on one line; the hero's summary is `bodyText` in
  `textSupporting`; the player's track rows are `rowTitle` over `facts`;
  server choice's subtitle is `bodyText`; the profile picker and its PIN stage
  use the roles listed under [Profile Selection](#profile-selection). The
  title page's Read more shows only when four lines cut the summary short.
- Timers, PINs, and other numeric information may retain monospaced digits.
- Do not swap in random font families or novelty typefaces.
- The personality comes from weight, spacing, surface treatment, and color, not from decorative type.

## Usage rules

- Pick the role, never a size: a screen that needs a size no role has adds a
  role here first.
- Card labels stay on one line, and onboarding keeps its Dynamic Type cap
  (`.dynamicTypeSize(...accessibility1)`).
- The frozen tvOS player title keeps its pre-token 36-point semibold size
  (`PlinxApp/Platform/tvOS/Player/Controls/PlayerControlsView.swift`).

## Typography behavior rules

- Keep line lengths short in brand-first surfaces.
- Favor medium-to-bold weight over all-caps shouting.
- Use white or near-white on dark shells.
- Use dark green-charcoal text on the bright brand gradient when a heading needs strong contrast.
- Do not use tiny low-contrast helper copy on kid-facing screens.

## Geometry And Surface Language

## Corner-radius system

Radii live in `Packages/PlinxUI/Sources/PlinxUI/Tokens/Radius.swift`:

| Token | Value | Use |
|---|---:|---|
| `Radius.badge` | 6 | small status marks, small posters in list rows |
| `Radius.compact` | 12 | compact glass, small controls, search fields |
| `Radius.card` | 14 (18 on Apple TV) | media artwork |
| `Radius.control` | 16 | secondary buttons, tvOS header controls, settings action buttons |
| `Radius.row` | 18 | tvOS settings rows, list rows, touch-remote tiles, the focus surface default |
| `Radius.controlLarge` | 20 | primary buttons, tvOS onboarding actions |
| `Radius.glass` | 22 | default glass |
| `Radius.overlay` | 24 (28 on Apple TV) | panels and prompts over video or a page, toasts |
| `Radius.hero` | 28 | hero glass |

The frozen player header keeps its own radius
(`PlinxPlayerControlLayout.headerCornerRadius`), and the auth hero container
stays at 34.

Rules:

- Prefer continuous-corner rounded rectangles.
- Use a token, never a literal; a missing radius is a new token here first.
- Avoid sharp rectangles or tiny radii unless a native control makes it unavoidable.

## Layout metrics

Generic layout metrics live in `Packages/PlinxUI/Sources/PlinxUI/Tokens/Metrics.swift`
(`LayoutMetrics`):

| Metric | iPhone and iPad | Apple TV | Use |
|---|---:|---:|---|
| `pageMargin` | 16 | 24 (trailing; the leading side comes from the safe area) | horizontal page inset, and the `railPageMargin` environment default |
| `tvContentEdgeInset` | n/a | 80 (the safe area) | the leading and trailing edge every Apple TV page lines up on |
| `detailSectionMargin` | 16 | 0 (safe area) | sections under a detail header |
| `chipSpacing` | 8 | 16 | gap between chips, room for the tvOS focus scale |
| `cardLabelSpacing` | 8 | 20 | artwork to card labels |
| `heroLogoMaxSize` | 320 × 120 | 480 × 120 | the box a title logo may fill in a hero |
| `detailHeroHeight(for:)` | 16:9 of the width, between 320 and 55% of the height | the same | iOS detail backdrop |
| `castAvatarSize` / `castCardWidth` | 96 / 120 | 176 / 200 | cast rails |
| `railVerticalInset` | 0 | 20 | room for a focused card to grow |
| `libraryTileSpacing` | 16 | 48 | library tiles |
| `libraryGridColumns` | adaptive, 300 to 560 wide | three columns | library tiles |

On Apple TV, every page lines up on `tvContentEdgeInset`, 80 points from the
screen's leading and trailing edges, which is the tvOS safe area. A view
inside the safe area needs no padding of its own to stand on it; a view that
ignores the horizontal safe area (the browse page, a pushed page's scroll
view, the Settings split, a hero's column) pads by the token. The shell's page
title and Home's Plinx mark, the hero column, a pushed page's band, section
and rail titles, the first card of every rail, grids, Discover's chips and
fields, Search's field and a title page's column all start on it, and grids,
fields and Settings rows end on the trailing one. Only focus rings and
focus-scaled cards reach past it, and rails run on past the trailing edge.

`railBleed(pageMargin:)` stretches a rail to the screen edges while its first
card lines up with the page. The rail spacing and card sizes of each
`MediaCarousel.Layout` depend on the app's media layouts, so they live next to
the rail (`PlinxApp/Core/Views/Media/MediaCarousel.swift`): spacing 12 between
posters and 16 between landscape cards (28 and 32 on Apple TV), and a base card
height of 180 or 240 points for posters and 90 or 124 for landscape cards by
size class (320 and 180 on Apple TV).

## Icon sizes

An SF Symbol drawn on its own takes an `IconSize` token
(`Packages/PlinxUI/Sources/PlinxUI/Tokens/IconSize.swift`) with its weight,
`.font(.system(size: IconSize.prompt, weight: .bold))`; a glyph beside text
in a `Label` takes the text's type role instead.

| Token | iPhone and iPad | Apple TV | Use |
|---|---:|---:|---|
| `IconSize.state` | 64 | 88 | the glyph of `PlinxStateView` |
| `IconSize.notice` | 56 | 56 | a page's notice that a title can't be shown (the blocked title page) |
| `IconSize.prompt` | 48 | 48 | the glyph above a short prompt (Search's prompts on iPhone and iPad, and its typing prompt on Apple TV) |
| `IconSize.rowAction` | 40 | 40 | a list row's trailing action glyph (the play glyph at the end of a Downloads list row) |
| `IconSize.placeholder` | 36 | 36 | a glyph standing in for missing details (File Information); missing artwork, such as a library tile's, takes the card's `PlinxCardArtworkPlaceholder` |
| `IconSize.tile` | 24 | 40 | the glyph on a text tile (the folder tile, the See all card's chevron, an Apple TV library banner's glyph) |
| `IconSize.control` | 24 | 24 | a glyph alone in a control (the play glyph in the Apple TV title page's Play, the delete key of the Apple TV profile PIN pad) |
| `IconSize.badge` | 13 | 16 | a glyph in a small badge (the touch lock's badge, a profile card's lock and checkmark, a profile's badge on Apple TV) |

The frozen player chrome keeps its own glyph sizes, and sign-in and the
parental gate's keypad, which are a grown-up's, keep theirs.
`BrandingAssetsTests` fails a Plinx screen (`Views/`) that sizes a lone glyph
with a point literal.

## Where literals may stay

Screens draw with the tokens above: no system bordered button, point size,
white opacity, literal corner radius or system material.
`BrandingAssetsTests.test_screensKeepNoStep8Literals` scans every app source
for them and allows only these, each for the kinds it names:

| Where | May keep | Why |
|---|---|---|
| The frozen player chrome (eight files, listed in the test) | everything | the chrome is frozen ([design-system consolidation](design-system-consolidation.md#rules-this-design-keeps)) |
| `Core/Features/LiveTV/`, `Core/Features/Player/Live/` | everything | Live TV waits for its own design |
| `SubtitleOverlayView` | white opacities, radii | the parent's subtitle appearance settings choose them |
| `ProfilesSettingsView` (Apple TV name field) | white opacity | it matches the system form rows above it |
| Sign-in, the onboarding provider, server and Jellyfin screens, the parental gate | point sizes, white opacities, radii (as listed) | a grown-up's brand layout and glyphs |
| `PlinxContentView` and `*UITestHarness` files | point sizes (harnesses: everything) | Debug UI-test routes, not shipped |

Layout that no token names stays in the screen: per-platform heights,
paddings and the tab picker's per-size radii, shadows, and the gradients and
blurs over artwork. A new exception is a new row in the test and here.

## Material system

Plinx uses frosted glass and layered translucency, especially for controls and
overlays. All glass goes through one modifier, `plinxGlass(_ role:in:)`
(`Packages/PlinxUI/Sources/PlinxUI/Surfaces/PlinxGlass.swift`). Plinx draws
material glass on every supported OS version, not the system Liquid Glass
effect, so every device gets one look; revisit when the minimum reaches 26.

| Role | Recipe | Use |
|---|---|---|
| `.chrome(isActive:)` | thin material, accent stroke 42% (85% when active), accent shadow 14% radius 10 y 6 | icon and header buttons (`PlinxChromeButton`); the frozen player header draws the same numbers itself |
| `.control(variant)` | thin material, white hairline, specular highlight and depth shadow from the variant | glass controls, floating tab chrome |
| `.panel` | black 50% base under thin material, white 12% hairline, black 35% shadow radius 30 y 8 | modals, task sheets, toasts, the quick-action sheet |
| `.video` | `.panel` over playing video | player badges, prompts, feedback and panels over video |

The player badges (video quality and the sleep timer, `playerBadgeStyle()`)
were small upstream capsules in native Liquid Glass on iOS and tvOS 26 and
ultra-thin material before. Since the glass step of the
[design system consolidation](design-system-consolidation.md) (owner decision
5A, one material look on every OS) they draw the `.video` recipe, dark base
and shadow included, on iPhone, iPad and Apple TV. That change is intended:
the badges are player overlays, not the frozen player chrome, even where the
Apple TV controls show them. The Apple TV player has not been captured since,
because no tvOS simulator runtime was available.

Every role draws an opaque surface under Reduce Transparency: `surfaceSolid`
for chrome and controls, black 88% for panels and video. Video glass is also
opaque black 88% on Apple TV HD and the first Apple TV 4K, which drop frames
when glass samples video (`DeviceCapabilities.prefersOpaqueVideoOverlays`).
Text drawn straight on video, with no surface behind it, uses
`videoTextShadow()`. The dark gradients behind such text are `PlinxVideoScrim`
(`Packages/PlinxUI/Sources/PlinxUI/Surfaces/PlinxVideoScrim.swift`):
`controlsTop` and `controlsBottom` behind the player header and transport
(black 55% and 70%, the values the chrome was frozen with), `panel` behind the
info panel (clear, then black 75% a quarter of the way down and 90% at the
bottom), and `pauseDim` (black 35%) with `pauseCorner` (black 85% to 50% to
clear from the bottom leading corner) for the pause screen. A prompt or modal
over video dims with the flat `overlayScrim` instead.

Use glass for:

- buttons
- floating tab chrome
- quick-action sheets
- overlay controls
- selective hero/support surfaces

Do not cover every panel in glass just because the modifier exists. Content browsing still needs visual restraint.

## Liquid glass specifications

`.control` variants are `PlinxGlassVariant` values. `PlinxGlassVariant.standard`:

- corner radius: 22 (`Radius.glass`)
- highlight opacity: 0.45
- shadow opacity: 0.25
- highlight offset: `(-4, -6)`
- shadow offset: `(6, 8)`
- highlight blur: `10`
- shadow blur: `12`

Compact variant (`PlinxGlassVariant.compact`):

- corner radius: 12 (`Radius.compact`)
- lighter/smaller highlight and shadow

Hero variant (`PlinxGlassVariant.hero`):

- corner radius: 28 (`Radius.hero`)
- stronger highlight and shadow

Rules:

- Use the existing roles and variants before inventing new ones.
- If a new variant is necessary, document why the existing three are insufficient.

## Motion And Interaction

## Motion personality

Motion should feel:

- springy
- tactile
- soft
- slightly playful
- never chaotic

Motion roles live in `Packages/PlinxUI/Sources/PlinxUI/Tokens/Motion.swift`.
Under Reduce Motion, `Motion.animation(_:reduceMotion:)` keeps only the fades.

| Token | Value | Use |
|---|---|---|
| `focus` | `.easeOut(duration: 0.18)` | focus and selection changes |
| `focusScale` | `.spring(response: 0.35, dampingFraction: 0.85)` | focus scale |
| `press` | `.spring(response: 0.25, dampingFraction: 0.8)` | a button or tile pressed and released |
| `interactive` | `.spring(response: 0.3, dampingFraction: 0.7)` | selection that follows a tap; the `PlinkButtonStyle` press (dropped under Reduce Motion, which keeps only its dim) |
| `crossfade` | `.easeInOut(duration: 0.2)` | outgoing content fades (survives Reduce Motion) |
| `hero` | `.easeInOut(duration: 0.24)` | hero changes (survives Reduce Motion) |
| `ambient` | `.easeInOut(duration: 1.2)` | backdrops changing on their own (survives Reduce Motion) |
| `controls` | `.easeInOut(duration: 0.35)` | player controls fading (survives Reduce Motion) |
| `panel` | `.smooth(duration: 0.3)` | panels sliding over video |
| `showcase` | `.smooth(duration: 0.45)` | the home hero moving to the rows |

## Interaction rules

- `PlinxButtonStyle` is the one button style; see "Buttons And Controls".
- Branded interactions should trigger the Plinx feedback pattern:
  - haptic
  - spring-scale press
- Do not promise or synthesize UI audio unless a respectful, user-controlled bundled sound is designed and tested.
- Selected or emphasized controls may tilt, lift, or glow slightly.
- Back buttons and tab items may have subtle playful motion when the setting allows it.

## Media-detail actions

On iPhone and iPad, media details use the absorbed detail screen
(`Platform/iOS/MediaDetail`) inside the Plinx back control. Play is the wide
`PlinxButtonStyle(.primary)` action, accent glass like every other primary.
The row under it is `PlinxActionRow` with `PlinxButtonStyle(.action(isActive:))`
buttons: rounded secondary glass plates of equal width that together span
Play's width, each with a `PlinxActionLabel` (the glyph in the accent above a
short label that says the state). In order: **Restart**, only when there is
progress to restart from (without progress Play already starts at the
beginning, so the row leaves it out); **Watched** ("Mark Watched" until the
title is watched); **Favorite** when the server supports favorites;
**Download** ("Queued", "Preparing 40%", "Downloading 40%", "Downloaded" or
"Download failed"); and **File Info**. Watched, Favorite and Downloaded take the
stronger primary glass and read as selected. When an action would get
narrower than its minimum, which scales with Dynamic Type, the row wraps into
balanced rows (five become 3 + 2, four become 2 × 2) and labels wrap to two
lines. There is no Mark Unwatched: the Watched button toggles back.

Kids see no More menu. It appears as the row's last action only when it holds
something: while the parental gate is unlocked (Watchlist when supported,
Shuffle, Add to Playlist and the Manage menu), SharePlay when the SharePlay
presentation policy is enabled, or a series' copies on other servers. Parents
manage titles from Settings > Manage, not from a detail page. Playing the
downloaded copy while the server is reachable is done from Downloads; offline,
Play already uses it. The earlier Plinx-only action style
(`PlinxMediaDetailActionStyle`) was retired with the absorption.

On Apple TV, More Info is a scrollable detail page rather than a compact Home
hero. Supportive trailing backdrop artwork fades into a readable leading detail
column with the title or title logo (an episode or season shows its series
logo or name with its own title under it, as on iPhone and iPad), the iPhone
and iPad facts line (`MediaFactsLine`: year, edition, runtime or "2 seasons"
and two genres, then the content rating and, once a version is active, its
resolution as outlined badges), the iPhone and iPad ratings
(`MediaRatingsLine`), Play, the action row, the tagline, a four-line synopsis
with a Read more/Show less disclosure, and status. There are no genre pills,
no studio and no second year line. Every title surface (the title page on
iPhone, iPad and Apple TV, the Apple TV hero and the player's info; the Seerr
title page shows no scores) draws a title's ratings with
`MediaRatingsLine`: Rotten Tomatoes critics first, then its audience, IMDb,
TMDB and Jellyfin's community score (`MediaRatingSource.displayRank`), each
score in `facts` beside its source's mark, as `MediaRating.formattedValue`
gives it, in `textSecondary` (the player's info keeps its scores in
`textPrimary`). IMDb and TMDB scores read out of ten (8.1). Rotten Tomatoes
scores read as the percentages Rotten Tomatoes shows (92%), whether they come
from Plex or are Jellyfin's critic score: from 60% the critics' score takes
the tomato and the audience's the upright popcorn; below it, the rotten splat
and the spilled popcorn (`rating.rt.rotten`, `rating.rt.spilled`), as Rotten
Tomatoes marks them. Jellyfin's community score reads out of ten with a star.
VoiceOver reads each as its source then its score. A Plex title's ratings are
its `Rating` list plus the scores its `ratingImage` and `audienceRatingImage`
name, so a title an older agent matched, which sends no `Rating` list, shows
its scores too. A title without ratings shows none: a score that names no
source (`MediaItem.rating`) is never shown, here or anywhere else. The iPhone
and iPad playlist row ends its year, runtime and content rating with the first
of its entry's ratings in this order, beside its mark
(`MediaDisplayItem.listLeadRating`); a Plex playlist entry names only two
scores, so it can lead with another source than the title page. The
content column is
78% of the safe width and starts on the content edge
(`LayoutMetrics.tvContentEdgeInset`) with no inset of its own, as do the Back,
the season chips and every rail below it. The rows below the column take the
page's whole width, as on the Seerr title page: their first card stands on the
content edge and they run on past the trailing one. The labeled Back
(`PlinxTVBackButtonLabel` in `PlinxButtonStyle(.secondary)`) sits on the
content edge below the persistent shell chrome. Play is the first focus
target; a series' Play waits for the episode it starts, so focus rests on Back
until Play can be pressed and then moves to Play, if that is within a second
of the page opening (`PlinxTVPageFirstFocus.handOffWindow`, as for a pushed
page's first item) and the child has not already moved. A Down from the
shell, and closing a player that Play opened, also return focus to Play; while
a reload disables Play, Play takes the focus back from Back only within that
second, so a press already on its way to Back never starts a video. Up from Play reaches Back; Up from Back returns to shell
navigation; Menu goes back. Resume/Play spans the reading column as
`PlinxButtonStyle(.primary)` on one centred line: the play glyph in its
progress ring, then "Resume · 12 min", or "Play S1 · E1" for a series. The
same action row as iPhone and iPad sits under it in the `.action` role's Apple
TV focus style (Restart when available, Watched, Favorite, File Info; no
Download on Apple TV); SharePlay, when enabled, follows as a full-width
secondary action. Episode cards keep their titles in `textPrimary` whether
watched or not; the watched badge and the progress bar show the state.

The Seerr title page shares this page's layout, labeled Back and backdrop:
one Apple TV title-page family (`PlinxTVTitlePageMetrics`,
`PlinxTVTitlePageBackdrop`), and one artwork frame and fade shared with the
browse hero (`PlinxTVTitleArtworkFrame`), so the artwork sits on the trailing
side under the same leading and bottom fade on Home, on a library's hero, on
the Plinx title page and on the Seerr title page. Both title pages add the
same leading shade over it. Each page draws its artwork only once it has
loaded, so the page's own background shows until then and when there is none.
Season, episode, cast, extras, and related rows continue below the detail
column in the same scrolling page, with one useful season empty state when no
seasons are present.

The tvOS action row offers Play, then Restart when available, Watched,
**Favorite** when the server supports favorites, and **File Info**. Kids can favorite titles; it
is a harmless account write, and favorites appear in the **My Favorites** row
on Home on both platforms. Below the detail column, an **Extras** row shows
the server's trailers and clips, which play in the Plinx player and pass the
same content checks as any other title. The tvOS detail page has no Manage
menu, playlist editing, or track pickers.

Watchlist and Shuffle are not offered on the tvOS detail page.

## Playful animation settings

The product already supports a user preference via `PlinxAnimationPreference.playfulAnimationsEnabled`.

Rules:

- Playfulness must degrade gracefully when disabled.
- Disable ornamental motion before disabling clarity-preserving motion.
- Never make critical navigation depend on animation.

## App Chrome

## Global shell

Current shell pattern:

- dark or black root background
- white primary labels
- accent-selected interaction states
- transparent navigation bar
- transparent tab environment with custom floating picker

From `AppearanceSetup`:

- navigation bars are transparent
- title text is white
- navigation button tint follows current accent
- tab tint follows current accent
- unselected tab items are muted white

This is canonical. Do not reintroduce opaque default UIKit bars for normal kid-facing shells.

## Floating tab picker

The bottom navigation should feel:

- docked but floating
- soft-cornered
- glassy
- playful when selected

Rules:

- selected tab state should use accent emphasis
- inactive tabs should stay readable but clearly secondary
- the bar itself should read as a distinct branded object, not a default system bar

## Page header

Every iPhone and iPad page header is PlinxUI's `PlinxPageHeader`: one row
with an optional leading Back button, the page title, then the page's chrome
buttons. Screens never lay out their own header row, so a page and the next
one, or a library's Recommended, Browse and Collections tabs, put the header
in exactly the same place.

| Metric (`PageHeaderMetrics`) | Value | Use |
|---|---:|---|
| `topPadding` | 8 | from the top of the safe area to the row |
| `horizontalPadding` | 16 | leading and trailing inset (the page margin) |
| `bottomPadding` | 10 | under the row, before the page's content |
| `itemSpacing` | 12 | Back button to title, title to the trailing buttons |
| `trailingSpacing` | 8 | between two trailing buttons |
| row height | the chrome button's side: 39, 52 or 78 | the parent's button size (Settings > Appearance) |

Rules:

- The row is as tall as a chrome button whether or not the page shows one,
  so a title-only page (Library, Search) and a page with buttons (Home,
  Downloads) line up. The app hands the button size to PlinxUI through the
  `plinxChromeControlSideLength` environment value
  (`plinxChromeButtonSizeEnvironment()` at the app root).
- Leading and trailing controls are `PlinxChromeButton`s (or
  `PlinxChromeIconLabel` inside a link). The Back button is always the
  leading control, `chevron.left` in chrome glass.
- A tab's own page (Library, Search, Discover, the offline Downloads root)
  uses `PlinxPageTitle(_:role: .tab)`, so its top bar matches Home's: the
  title takes the place and size of Home's Plinx lockup. It starts where the
  Plinx mark does, 16 points plus the mark's own inset in the lockup
  (`tabIdentityLeadingInset`, 9.5 points at the default button size), which
  also keeps it clear of a display's rounded corner. Its capitals stand as tall
  as the wordmark's "P" (`tabTitleFontSize`: 46 points at the default button
  size, 34 small, 49 large; bold rounded). Its line keeps its natural height,
  centered in a box of the lockup's height
  (`tabIdentityHeight`, the row capped at 56), so the row stays a chrome button
  tall and the title sits on the trailing buttons' center line. A long title
  or a narrow window shrinks it to 60% before it truncates. The size follows
  the parent's button size, as the lockup does, not Dynamic Type.
- A page opened from a tab, beside its Back button (a library, a collection,
  Downloads from Home, Settings), uses `PlinxPageTitle` in its default `.page`
  role: the `sectionTitle` role (title 3, bold), one line, leading-aligned,
  shrinking to 75% before it truncates. Home shows its lockup in the title
  slot, at the same height and leading inset as a tab's title.
- A page puts the header first in its scroll view (Home, Search, Library, a
  library's tabs, "see all" pages, a Seerr row) or pins it with
  `safeAreaInset(edge: .top)` (Downloads, Discover, My asks, a collection,
  Settings, a title page). Either way it starts at the safe area, never under
  a visible system navigation bar, so the resting position is the same. A
  library tab's content padding sits below the header, never around it.
- A title page (Plinx and Seerr) uses the header with only its Back button,
  over the backdrop.
- The title takes all the room between the Back button and the trailing
  buttons, which end at the page margin inside the safe area. The library
  header's tab buttons match the Back button while the whole title fits
  beside them (shrinking at most 10%); otherwise they step down a size when
  that lets the whole title show, and only when no size does, they keep the largest size that leaves
  the title 88 points, where it shrinks to 75% and then truncates
  (`LibraryHeaderLayoutPolicy`).
- Home, Library and Search lay their content out at the header's 16-point
  margin (`PlinxRootContentMetrics`), so the header lines up with the rows
  and tiles below it.
- Larger Dynamic Type sizes may make a page title taller than the buttons;
  the row then grows, the same on every page.
- Apple TV keeps its persistent shell header and page bands
  (`PlinxTVPageContextRow` on every pushed page there, the person page,
  playlist and Youtarr channel included, except the title pages, which show
  the labeled Back alone); onboarding (sign-in, server and
  profile choice) keeps its own chrome row with the step indicator. On iPhone
  and iPad, pages that use the system navigation bar (Settings' pushed pages,
  licenses, a Youtarr channel with its search field, a playlist, a person,
  sheets with Cancel and Done) keep the system bar.
- A system navigation bar stays in place while its page scrolls
  (`plinxNavigationBarNeverMinimizes()` on the page's own content). From iOS
  27 the system would otherwise minimize the bar on a short window, such as a
  closed iPhone Duo, and a sheet's Cancel, Done or Download button would go
  with it. The call goes on the content inside the page's navigation stack,
  on the stack's root page and on every page pushed onto it; set on the app's
  root, on the view that presents a sheet or around the stack, it does
  nothing. Modals built on `TaskModalNavigationView` and Settings pages built
  with `PlinxSettingsPage` get it from those wrappers; any other sheet or
  pushed page with a system bar adds it itself.

`PageHeaderUITests` measures the header on every reachable page of the
sample library, on iPhone and iPad.

## Header treatment

Section headers in content areas should use:

- large white or near-white main label
- `textSupporting` for supporting metadata
- accent underline or accent-led emphasis sparingly

Do not turn every section header into a full gradient or decorated banner.

## Surface Patterns By Screen Type

## 1. Full-screen branded moments

Examples:

- parental gate
- splash/loading
- sign-in/onboarding

Required traits:

- intentional surface-role pairing: white identity on saturated brand color,
  full-color identity on the dark shell
- centered logo moment
- strong vertical spacing
- minimal competing UI
- large clear action affordance

These are the highest-intensity brand surfaces in the product.

## Loading system

Plinx loading states use one visual language at three intentional scales:

- **Compact** is the app-wide default for individual controls, cards, rows,
  pagination, and other local waits. It is a 20-point rounded-square gradient
  perimeter on iPhone and iPad, 30 points on tvOS, with no logo and no
  background plate.
- **Regular** is for video-level buffering and deliberate local waits that need
  more presence. It uses a thicker high-contrast perimeter, a translucent
  center, and a restrained Plinx mark so the underlying video remains legible.
- **Hero identity** is reserved for full-page branded loading. It promotes the
  existing animated rounded-square beacon to hero scale—approximately the size
  of the previous static logo—with the full-color Plink Loop centered inside.
  The outlined white `Plinx` wordmark sits directly beneath the beacon. Keep the
  perimeter animation and Reduce Motion behavior; do not add a second static
  logo or visible loading copy.

The app exposes two semantic loading contexts rather than allowing screens to
assemble these pieces independently:

- **App transition** fills the ambient shell with the hero identity. Launch,
  session hydration, and the initial empty home load use the same centered
  footprint so state changes do not move or resize the brand.
- **Content** centers the regular indicator with optional contextual copy. It
  is used when navigation or screen identity is already visible and never adds
  a second lockup.

Do not place the Plinx logo in compact indicators; the mark becomes noise at
inline sizes. Do not use the hero beacon inside video tiles, buttons, cards,
rows, or navigation chrome. Do not show a visible buffering caption over video;
keep that status available to assistive technology. Home hero loading also
keeps its loading status in accessibility semantics instead of displaying
redundant “Loading home” copy.

`PlinxProgressViewStyle` is installed at the app root. Indeterminate
`ProgressView` instances therefore use the compact logo-free treatment by
default, while an explicit large control maps to regular. Determinate download
and watch progress remains linear and must keep its numeric semantic value.
Pull-to-refresh keeps the native gesture but replaces its activity presentation
with a scaled regular Plinx square and hides the native spinner.
Reduce Motion replaces the perimeter-chasing highlight with a static complete
gradient perimeter for square indicators and stops the hero identity pulse. It
does not hide the loading state. The square and loop never rotate.

The static OS launch storyboard uses the same shell, ambient treatment, center
point, and exact 184-by-260-point hero footprint because launch screens cannot
animate. Its `LaunchHeroIdentity` vector asset keeps the complete lime-to-teal
perimeter, centered full-color loop, 24-point gap, and 150-point white
wordmark. The first active app loading state adds a time-derived perimeter
chase without relocating or rotating the square or loop. Reduce Motion retains
the complete static gradient perimeter.

## 2. Dark-shell browsing screens

Examples:

- home
- library
- search
- downloads
- settings

Required traits:

- dark root shell
- media art or content cards as the visual focus
- white typography for main content labels
- restrained neutral secondaries
- accent only for interactivity and emphasis

These surfaces should feel calm and content-led, not promotional.

## 3. Overlay and action surfaces

Examples:

- quick actions
- close buttons
- small floating controls
- pills

Required traits:

- glass or softened dark material
- strong corner radius
- white foreground labels/icons
- accent stroke or accent fill at low opacity

On tvOS, holding Select on a Plex media card opens the Plinx quick-action
surface without also activating the card. Home, Search, Library, Collection,
and Playlist cards share this behavior. The sheet uses dark rounded actions,
white labels, and the shared gradient focus ring; downloads remain absent on
tvOS. Menu dismisses the sheet and returns focus to the originating card, and
so does leaving what the sheet opened: Back from its More Info page, or
closing the player its Play started. The sheet is a system presentation, and
the chosen action runs once the window has a focused item again (tvOS gives
the focus back to the card a frame after the sheet closes), or after at most
half a second, so the page pushed and the player presented both remember the
card.
The More Info page keeps watched state in its shared action row. The Apple TV
player has no quick actions: a Select hold there belongs to the focused
control, such as a repeating sync step, and never opens a sheet over the
video. The iPhone and iPad player has no More Actions button either: marking
a title watched and opening its details happen on its title page and card.

## Key Screen Rules

## Sign-in

On iPhone and iPad, the welcome screen, provider choice, sign-in, profile
selection, and server selection use the quiet onboarding shell: dark ambient
background, compact on-dark lockup, left-aligned headline, step indicator, and
shared glass actions.

One `SignInView` draws the first step of account setup in three modes that
share this composition (lockup row with the step indicator, "Grown-up step"
eyebrow, heavy rounded headline, supporting subtitle, glass actions, and on
larger iPad layouts the What happens next card beside or below the copy):

- **Welcome** (first launch only): the headline "Connect your family's
  library", **Continue** as the one primary action, and the footnote "Sign-in
  help and the sample library".
  Continue opens provider choice.
- **Provider choice**: the headline "Where is your library?" with **Continue
  with Plex** and **Continue with Jellyfin** as two equal options in the same
  glass primary treatment and size. Choosing Plex starts the plex.tv sign-in on
  this screen, which shows its waiting, Cancel, and error states in place;
  choosing Jellyfin opens the Jellyfin server and user form. Pushed from the
  welcome screen it shows the onboarding back control. When a parent adds a
  connection later (another account at first launch, Settings, or the profile
  picker), account setup starts here; from Settings or the profile picker it
  shows a cancel control and no sample library.
- **Plex sign-in** on its own ("Connect your Plex library", **Continue with
  Plex**, the plex.tv footnote): reconnecting a Plex account, and the Apple TV
  QR code after choosing Plex.

All three keep step 1 of 3 in the step indicator.

- Use a 132-point lockup and 40-point headline on compact layouts; use a
  176-point lockup and 58-point headline on expanded layouts.
- Profile and server choice use a 36-point headline on compact layouts and
  52 points on expanded ones (`PlinxBrandLayoutMetrics`). Copy uses the text
  roles (`textPrimary`, `textSupporting`, `textSecondary`), cards and fields
  the `surfaceSolid` fill with the `strokeHairline` outline, and an onboarding
  error is `PlinxOnboardingErrorMessage` (`warning` icon and outline on
  `surfaceSolid`, `Radius.control`). The profile picker's load error shows that
  message with Retry in `PlinxButtonStyle(.secondary)`; its lock and active
  badges are fixed `IconSize.badge` glyphs (bold and heavy) in their fixed
  26-point circles (34 on Apple TV) on `badgeBackground` and the accent, so
  they never outgrow the circle at large text sizes; its PIN field is compact
  control glass with an accent outline.
- Server choice's No servers heading keeps its system text style (title 3
  bold, 48 points on Apple TV), since no type role has that size on Apple TV.
- The information sheet's sample-library entry is `PlinxButtonStyle(.secondary)`.
- Each mode's main action is `PlinxButtonStyle(.primary)` at 84 points on
  compact layouts and 70 on expanded ones; provider choice shows two of them
  at equal weight, never one large and one small. Pushed onboarding screens
  hide the navigation bar and show the onboarding back control.
- Offer the sample library only while no account exists (first launch), never
  when reconnecting or adding an account later.
- Place the 44-point minimum **Sign-in information** control at the top right
  of the What happens next card on expanded layouts. Compact layouts keep it
  beside the welcome screen's help footnote or the Plex sign-in screen's
  plex.tv footnote, using a smaller icon with the same 44-point tap target. Its native, scrollable sheet explains Plex login
  and offers the clearly labeled **Explore the Demo Library** text action.
  Keep sample access inside this sheet rather than adding a competing large
  button to sign-in.
- Give the help sheet a Done action and support ordinary swipe dismissal.
  Dismissing it must not start a session. Selecting the demo first dismisses
  the sheet, then starts the sample session.
- Apple TV keeps the QR-based portal composition for all three modes: the
  lime-to-teal portal, white lockup, a white plate on the left, and the
  grown-up pill, headline, and focusable actions on the right. Welcome and
  provider choice show the Plinx mark on the plate; Plex sign-in shows the QR
  code. Welcome focuses **Continue**; provider choice stacks Plex and Jellyfin
  as two equal focusable plates, Plex focused first, and Menu goes back a step.
  At first launch the welcome portal and the Plex sign-in portal add a quiet,
  focusable Explore the Demo Library action below the main action.

## Parental gate

Current parental gate language:

- full lime-to-teal brand gradient
- centered white stacked logo on iPhone and iPad
- shell-colored stacked logo on tvOS
- dark shell-colored text for headings and challenge content
- oversized challenge typography
- `PlinxButtonStyle(.brand)` for the green Unlock action, preserving the
  shared glass geometry, highlight/shadow tokens, haptics, and press motion;
  `.brand` is used nowhere else
- on tvOS, a shell-filled Unlock key with a persistent lime-to-teal border and
  brighter focused border/glow
- while the tvOS gate is locked, a near-opaque shell navigation capsule with
  high-contrast labels and a shell-colored Settings context title; unlocked
  Settings returns to the standard dark-shell header treatment

Rules:

- This surface must feel clearly separate from kid browsing mode.
- The gate should look authoritative but not scary.
- Avoid clutter, extra copy, or unnecessary links.
- PIN and math entry use the native numeric keyboard on touch devices with a
  44-point field target. The Done accessory reserves room for its button and
  the bottom safe area, including when a hardware keyboard is attached.
- Keep incorrect-PIN feedback visible until the parent begins a new entry.

## Home

Current home language:

- dark shell
- white section titles
- colorful poster art providing most of the visual saturation
- floating navigation chrome
- small accent affordances instead of broad accent floods

Rules:

- Let media art carry the color richness.
- Brand should frame the experience, not compete with cover art.
- The home lockup should consume the height already reserved by the search and
  settings controls. Scale it with that chrome row, capped at 56 points high,
  without pushing the first content section down.
- Section titles should remain large and readable. tvOS browse rows use a
  30-point bold rounded title, while vertical section gaps stay compact enough
  to keep the next row visible without clipping the focus halo.
- On tvOS, the main header is a persistent top overlay: use 52-point controls,
  22-point icons, footnote labels, 108-point minimum tab widths, and 16-point
  corners. Center the controls-width glass capsule independently of the leading
  identity: the 220 by 52-point lockup on Home or a single contextual title on
  every other destination. Do not leave empty glass or a separator spanning
  the hero.
- On tvOS, hero artwork should overscan to the top-right edge and extend behind
  the first content row. Blend it gradually on the left, then fade it through
  that first row into the dark shell below. Never draw the title over the
  artwork. Home's hero and both title pages place and fade their artwork with
  one frame and mask.
- On the tvOS Home shelf boundary, use a narrow viewport-edge alpha fade that
  reveals the actual pinned hero artwork/background beneath the transparent
  shelf; never paint a black, shell-colored, or material transition band over
  the boundary. Card titles and subtitles use their card artwork's real
  scroll-view position, fading only as the artwork's last visible slice leaves
  the viewport, so text never floats behind a scrolled-away card.
- On tvOS, Home follows the content edge rule in
  [Layout metrics](#layout-metrics). Its rows keep no inset of their own
  before their first card, so the first card's ring and scale reach into the
  margin.
- On tvOS, the hero's leading column stands on the content edge without a
  surrounding panel, in fixed slots so titles, ratings and rows do not move as
  focus changes: the identity (120 points, a hero logo's height), the facts
  (34) and the summary (100), each drawn even when it is empty. First the
  title's identity: its clear logo up to `heroLogoMaxSize`, else its name in
  `heroTitle` on at most two lines (also when a parent turns title logos off),
  in a box no wider than a logo and never past where the artwork begins, on
  the dark side of the backdrop's leading fade. Then the facts line
  (`MediaFactsLine`) with the outlined content-rating badge, followed on the
  same line and spaced like the facts by the title's ratings as both title
  pages draw them (`MediaRatingsLine`; see
  [Media-detail actions](#media-detail-actions)). For an episode or a season
  they are its series' ratings. They keep their full width, so a long facts
  line truncates before them; a title without ratings shows none, never a
  bare score. Then a three-line `bodyText` summary in `textSupporting`. Use a
  restrained text shadow for contrast. The first title shows at once from its
  listing, and its logo and ratings fill in as they load. After that the
  column keeps the previous title while the next one's logo and ratings
  resolve, for at most 0.4 seconds (`TvBrowseHeroMetrics.titleHoldLimit`),
  then shows the next title with what has loaded and crossfades its logo in.
  The column ends above the filter row or the first rail.
- A tvOS browse page that has no hero by design (a library's Collections)
  gives its hero band to the rows (`reservesHeroBand: false`), so the filter
  row and rows start right under the shell's band. A page whose rows are
  still loading keeps its band, so opening a library or switching between
  Recommended and Browse never moves the chips. The band closes and reopens
  with `Motion.hero` (at once under Reduce Motion), and the focused chip keeps
  its focus.
- On tvOS library detail screens, the chips are one leading-aligned row on the
  content edge, below the hero column and before the first content section,
  never in front of the artwork: the Recommended, Browse and Collections chips
  in the chip role, then on Browse its Back (out of a folder), Type, Filters
  and Sort chips after a 24-point gap. An open Type or Sort panel lists its
  choices in a row underneath. The row spans the page and is one focus
  section, so Up from any card in the first row reaches it, and Up from any
  chip returns to the shell's Library destination.
- On iPhone and iPad library detail screens, the back button, library name, and Recommended/Browse/Collections controls share one header row. The view controls are icon-only (star, grid, stack), use the chrome-button shape, and match the back button's size. The selected view is filled with the accent color; the others use a thin material with an accent outline. When the row cannot fit them at that size beside a readable title, they step down to the next chrome-button size rather than wrapping to a second row. A row's "see all" page uses the same header with the row's name and no view controls, and the library's card shape.
- On tvOS, a library's first card column, its section titles and the hero
  column's text all start on the content edge. Grids use leading alignment and
  carousels do not add a second leading inset. Recommended's hub titles are
  plain `sectionTitle` titles in `textPrimary`, with no accent underline. Its
  rails use the rail spacing and `railVerticalInset`, run past the trailing
  edge and stop on it when scrolled to the end. A rail whose hub can open its
  page (`Hub.canOpenDetail`, the rule iPhone and iPad use) ends with a See all
  card at the rail's card size, which pushes the row's See all page
  (`PlinxHubDetailView`) on the Library stack. The library page focuses its
  selected chip only when it first appears; coming back from a page it opened
  (a title, a See all page), focus returns where the child left it, such as
  the See all card.
- On tvOS, library Browse and Collections grids fit as many columns of the
  rail's card size (`LayoutMetrics.cardSize`) as the width allows with the
  rail gap, and widen the cards so the columns span the content edges: seven
  227-point posters or five 326-point thumbnails on a 1920-point screen.
  Collections uses the same grid, card and labels as Browse. The layout is
  the pushed pages' (`PlinxTVPageGridLayout`), so rows stand the rail gap plus
  the focus halo apart, as on a pushed page; a library grid waits for its
  measured width before it draws.
- On tvOS, the Library tab's banners run from one content edge to the other
  with no padding of their own, 32 points below the shell's clearance, with a
  `tileTitle` label, an `IconSize.tile` glyph and `Radius.glass` corners.
- On iPhone and iPad, library Browse and Collections grids fit as many columns
  as the width allows (posters at least 104 points wide, 16:9 thumbnails at
  least 160) and widen the cards so the columns span the full width with
  equal 12-point gutters. An iPhone in portrait shows three poster columns or
  two thumbnail columns. If cards reach their maximum width, the grid keeps
  the page's leading margin, in line with the header, and leaves the rest on
  the trailing side.
- The iPhone and iPad Downloads grid uses the same column maths
  (`DownloadsGridLayoutPolicy`), with larger posters: at least 150 points wide
  whenever two fit, so an iPhone in portrait keeps two large posters, with a
  maximum high enough that the cards always reach the trailing margin. A phone
  held sideways uses the library's poster columns instead, so a whole poster
  fits on screen, and so does a window too narrow for two large posters, so it
  still shows two columns. A wide video or a movie with a wide poster takes two
  poster columns, and a row keeps an empty column only when the next download
  cannot fill it. When every download is a wide video, the grid uses the
  library's thumbnail columns, as Browse shows a clip library. Titles in a row
  start on one line, and the text under each poster grows with the reader's
  text size.
- tvOS library detail screens do not add a local Back tile (Browse's Back chip
  only leaves a folder). Move Up from the local filter row returns focus to
  the persistent Library destination; Menu dismisses the detail screen.
- On tvOS, hero artwork should overscan slightly past the top and right edges so the shell background never peeks through there. The pinned artwork backdrop continues beyond the hero content guide while navigation, identity, and metadata keep their stable positions.
- tvOS selected media tiles should scale up slightly and use a 4-point solid accent border around the scaled outer artwork bounds plus a short, fully fading accent glow (`plinxCardFocus`, through the shared card). Reserve at least 24 points around horizontal carousels for the halo; only horizontal carousel clipping may be disabled.

## Expanding iPhone displays

The touch browse roots use the restrained ambient shell across the entire
display, including the side status area on an open iPhone Duo. Decorative
backgrounds extend beyond the safe area. The floating bottom navigation is
centered on the full display, including the side status area; its vertical safe
inset remains intact. Header actions and other edge controls keep the system's
safe insets. Do not identify a device model to choose a layout.
The navigation capsule keeps its normal button proportions: centering it on
the display must not stretch it across a wide phone window. Flexible tab widths
shrink only when the available width requires it.

The Library tab's list of libraries runs its banners across the whole display
on an iPhone Duo, open or closed, under the side status area, with the
16-point margin counted from the display edges; the page header keeps its safe
inset. A window has a side status area when its safe area is wide on one side
and nearly zero on the other (`LayoutMetrics.sideStatusAreaInsets(_:)`, which
the player's landscape chrome also uses), so a landscape iPhone's camera
housing, which insets both sides, stays clear, and iPads and portrait iPhones
lay the list out as before.

Horizontal rails run to the display edges, under the side status area of an
open iPhone Duo, on Home and on a library's Recommended tab alike: the rail
bleeds past the page margin (`railBleed(pageMargin:)`) while its first card
keeps the margin. Card grids (a library's Browse and Collections tabs, a
collection, a "see all" page, and Downloads) stay inside the safe width: they
fit as many columns as the content width allows and widen the cards to fill
it, starting at the same 16-point margin as the header and rails. Each grid
page holds its scroll view to the width its container offers and sizes the
columns from that width (`libraryGridPageWidth(_:)`): a scroll view grows to
fit wider content, so a grid sized from a guess could otherwise widen its own
scroll view past the safe area.

Playback fits the original video aspect ratio into the full display width,
including the space normally used by the side status area. Letterboxing is
expected when the screen and video have different proportions. The landscape
player header and timeline reclaim a large, one-sided status-sidebar inset so
they span the full display, including on the closed Duo. Ordinary camera/notch
insets and vertical safe areas remain protected.
Chrome spacing follows the live container dimensions when opening, closing,
or rotating the device, with tighter vertical spacing in short landscape windows.

The iPhone and iPad player header holds, in order: Back, the title, the sleep
timer badge while a timer runs, then Picture in Picture, Fit/Fill, and
Settings. The touch lock sits above the timeline.

- **Settings** opens the player's Settings panel, which starts with an
  **Audio & Subtitles** section: an Audio row and a Subtitles row, each showing
  the current choice and opening its own page. Audio holds the audio tracks,
  audio sync, Night Mode and Dialogue Boost; Subtitles holds Off and the
  subtitle tracks, subtitle sync, appearance, and subtitle search (only while
  the parental gate is unlocked). Reset remembered track choices follows when
  there are any. Version, quality, display, the sleep timer and statistics come
  after. It is the only route to track choices. While a subtitle offset is
  active, a dot marks the Settings button and the Subtitles row. Choosing a
  sync or appearance closes the panel so the video can be watched while
  adjusting.
- **Sleep timer:** the badge shows the time left and opens Settings.
- **Picture in Picture** appears only when a parent has enabled it, and only
  in landscape or on wider screens.

The tabletop (half-folded) layout matches: its Settings tile opens the same
panel and carries the same dot; it has no separate tracks tile.

In landscape, a Fit/Fill icon button sits between Picture in Picture and
Settings in the player header and uses the same 63-point glass control size. Fit is the default;
Fill preserves the video's proportions while cropping its edges to cover the
display. The choice lasts for the current player session, including queue and
renderer changes, and survives auto-hiding controls. Portrait temporarily uses
Fit and hides the button; returning to landscape restores the session's choice.
Only the video render layer changes: controls and separately rendered subtitles
retain their normal layout. Downloaded playback uses the same control.

Every iPhone and iPad player header button (Back, Picture in Picture,
Fit/Fill, and Settings) uses the Back button's thin-material
glass, accent stroke, and shadow, so all of them read at the same opacity over
video. An active Fit/Fill state strengthens only the stroke.

The touch timeline keeps its 64-point touch target, but its track sits near the
bottom of that target, directly above the elapsed and remaining time labels.
The auxiliary row sits in the empty space above the timeline hump, a few
points above the hump's highest point. It holds the touch lock on the leading
side and the skip-intro or skip-credits action and status badges on the
trailing side. The touch lock replaces the earlier rotation lock: while locked,
every control except the lock itself is hidden in place, so a child cannot
pause, seek, or leave by accident. While paused the hump settles flat and
only the dot remains (see [Player controls](#player-controls)). The hump is
centered on the playback position: its peak is the current time, the played color stops at the peak, and
at the start or end of a video the hump is clipped at the track's end, so only its
trailing half shows at the start and only its leading half at the end.

Open landscape onboarding uses the tablet composition: sign-in copy and the
primary action sit beside the next-steps summary; profile and server selection
place their introduction beside the choices. Intermediate landscape widths use
tighter gutters and a smaller display headline so both columns fit. Open portrait
uses the expanded single-column treatment, like a small tablet, rather than
forcing landscape columns. Closed displays retain compact phone onboarding.
Compact sign-in places its primary action in a separate lower section: an
84-point-tall button centered across the display with 24-point side margins,
followed by the sign-in explanation. This section can extend beneath a lateral
status region while retaining the bottom safe inset.

Full-screen transition identities, loading animations, and playback buffering
use the full display center in both closed and open configurations. The static
launch storyboard already constrains its identity to the root view center;
SwiftUI transition states must ignore container safe areas to match that anchor.
Contextual full-width loading states ignore lateral insets; inline indicators
stay centered within their owning control or row.

## Settings

Current settings language:

- dark shell
- individual softened charcoal rows without a second enclosing panel
- white text with muted gray support labels
- accent icons and toggles
- touch-only close controls on iOS and iPadOS

Rules:

- Settings should feel parent-safe and serious, but still clearly part of Plinx.
- Use accent for the actionable part of each setting, not as page wallpaper.
- Section labels group controls; on tvOS, do not wrap already surfaced rows in
  another tinted container.
- On tvOS, use a near-full-screen parent modal with large grouped rows,
  30-point primary labels, and readable supporting copy. Do not add an X close
  control: the persistent main navigation is the primary exit, and Menu pops
  one Settings subpage or closes the Settings root.
- Every focusable control in tvOS Settings and its subpages uses the shared
  accent-ring Settings focus surface with no scale. Disable native white tvOS
  focus plates for navigation rows, toggles, text fields, adjustment buttons,
  and choice grids; persistent choices may retain the quieter selected ring.
- Every tvOS Settings subpage reserves the persistent shell clearance and adds
  one visible Back action above its scrollable content. The inset must prevent
  titles and rows from scrolling under the Plinx lockup or navigation capsule.
- While Settings or its parental gate is visible, Settings—not the originating
  content tab—owns the selected navigation appearance. Selecting any content
  destination immediately closes and relocks Settings, then restores that
  tab's saved navigation and focus state. Selecting Settings again is a no-op.
- Focused Settings rows keep their normal geometry: use a dark row, white
  text/icons, 14% accent fill, a 3-point accent-gradient outer ring, and a
  restrained shadow with no native white focus plate.
- tvOS rating choices use neutral text and a selected checkmark. Accent outlines communicate focus; never place accent-colored rating text on an accent-colored pill.
- Manage pages are ordinary Settings pages: rows of actions with their
  symbols, Delete from Server and Unmatch in the destructive role, and a
  trailing "PIN" value on the actions that ask for the parent PIN. Search
  results, seasons and episodes are rows with a small poster, the title, and
  a muted facts line (kind, year or episode number, rating); never playable
  cards, and never a Play button.
- The parent PIN prompt of a destructive Manage action is a compact modal
  (a medium sheet on iPhone and iPad, a dialog on Apple TV) with the parental
  gate's secure number entry or digit pad, a destructive Confirm and a Cancel.
  On Apple TV the digit pad takes its dark-panel look (`surfaceSolid` keys
  with light digits, an accent Confirm key, the Plinx focus surface), and its
  Confirm key is the only Confirm: the action bar keeps Cancel alone.
  Wrong-PIN and lockout messages are red caption text under the entry.
- The parental gate's wrong-PIN and lockout messages sit on the bright brand
  gradient, so they are `textPrimary` caption text with an alert glyph on a
  `badgeBackground` capsule (`ParentalGateMessage`), at least 4.5:1 over both
  ends of the gradient (`BrandingAssetsTests`), never red text.
- Settings and Manage keep their layout (settings structure owns it) and take
  only tokens and components: status text uses `success` (connected, PIN set),
  `warning` (relay, unreachable) and `destructive` (errors); small posters in
  rows use `Radius.badge`; Set PIN's Next and Save are
  `PlinxButtonStyle(.primary)` on iPhone and iPad. Set PIN's step title and
  error keep their system text styles (subheadline and caption), which no type
  role matches on Apple TV. Text inside system List and
  Form rows keeps the hierarchical `.secondary` and `.tertiary` styles, which
  follow the row and a focused Apple TV row; tokens apply to surfaces Plinx
  draws itself. On Apple TV the settings rows fill with `surfaceSubtle`, the
  toggle glyph uses the `buttonLabel` size with `textTertiary` when off, and
  the settings action button uses `secondaryButtonLabel` in `textPrimary`.
- A toast's icon is `success` or `warning`. Reading cards in Apple TV task
  modals take the settings focus surface (`.tvSettings`) when focused, and the
  Apple TV library filter sheet shows the content beacon while its options
  load.

## Profile Selection

Current profile-switcher language:

- dark shell background
- fixed-height profile tiles for every account state
- green outline and soft glow for the active profile
- subtle glass or charcoal tile fill, never a full bright selection box
- dark Plinx logout control with a restrained red destructive cue and the
  shared gradient focus ring

Rules:

- Keep every profile tile the same height, even when a profile has no username or email.
- Use the active-state ring and glow to indicate selection separately from the
  brighter live-focus treatment; never expose the native white focus plate.
- Keep logout compact and clearly destructive; it should not inherit the
  oversized home-shell chrome treatment or the standard system button plate.
- On tvOS, profile cards, PIN display cells, number/delete keys, Cancel, and
  Retry all retain dark Plinx surfaces with readable white content and the
  shared focus ring.
- The Apple TV picker stands on the content edge with no horizontal padding
  of its own, and its scroll view does not clip, so a focused card's scale and
  glow show in full. "Who's watching?" is `heroTitle` over a `bodyText`
  subtitle in `textSecondary`, at most 1000 points wide. Each card matches the
  iPhone and iPad card: a 168-point round avatar over the name (`rowTitle`)
  and a support line (`cardMetadata`), on an opaque `surfaceSolid` plate with
  `Radius.overlay` corners. Every card reserves its support line, so a card
  without one is as tall as the others. The active profile keeps an accent
  outline and checkmark badge, so selection shows without focus; focus is the
  Plinx focus surface on the whole card (`.tvButton(cornerRadius:
  Radius.overlay)`). The lock and checkmark badges are `IconSize.badge` glyphs
  in 34-point circles, and a card that needs a PIN says so to VoiceOver with
  the "Enter PIN" hint. Manage profiles, Close or Cancel, and Retry are
  `PlinxButtonStyle(.secondary)` and Log Out `.destructive`, both hugging
  their labels. Switching dims the card with `overlayScrim`. The PIN stage is
  a `heroTitle` over a `bodyText` prompt, with `tileTitle` keys and PIN dots,
  `Radius.control` dot cells, `.tvButton` keys, the delete glyph at
  `IconSize.control`, and a `.secondary` Cancel.

Gating (`PlinxProfileSwitchRules`):

- Continuing as the last active profile opens without the parental gate.
  With no profile remembered as last active, every choice asks for the gate.
- Choosing a different profile, Manage profiles, adding a connection, and
  Log Out ask for the parental gate first, unless Settings already unlocked
  it. The gate relocks after the action.
- The profile-management sheet (modal on Apple TV) shows the parental gate in
  place of its content whenever the gate is locked, as Settings does.
- Log Out removes every account (Plex and Jellyfin) and asks for confirmation.
- The profile choice inside first-time account setup is a grown-up step and is
  not gated again.

## Player controls

The iPhone, iPad, and Apple TV timeline uses a raised white circular crown with
rounded shoulder transitions into the horizontal track, plus a separate position
dot. The dot center is the true playback position. At the beginning
and end, crop the arch at the track boundary into a half-arch profile while
keeping the entire dot visible; never move the zero or duration endpoints
inward to fit the shape.

The hump shows that the video is playing. While paused it settles down onto
the track until only the dot remains on a flat line, and when playback
resumes it rises back into the hump (an owner-approved change to the frozen
chrome, after Rivian's scrubber). The rise scales the arch's height toward the
track, so every step in between keeps its smooth shoulders; it moves with
`Motion.playbackHump` (a 0.45-second smooth curve with no bounce) and, under
Reduce Motion, switches without animating. A scrub keeps the hump raised,
paused or not, so the handle under the finger or remote looks as it always
has. The played color still ends at the dot, raised or flat; the track ends,
the dot, the labels and the rest of the chrome do not move.
`PlayerTimelineUITests` pins both shapes (pixels above the dot) on iPhone,
iPad and Apple TV, and `BrandingUITests.test_playerChrome_headerOrderAndSizeUnchanged`
checks that pausing moves nothing else.

On touch devices, use a 6-point track, a 22-point-radius circular crown rising
22 points, with 6-point shoulder fillets inside the same 56-point arch envelope,
and a 12-point dot in a reserved 64-point control row. The invisible handle
target is at least 64 by 64 points and shifts inward at the endpoints. Only
dragging that target seeks: track taps and handle taps do nothing. Preserve
the finger's initial offset so an off-center grab does not jump. Labels stay
below the control, with monospaced digits and space for hours.

Apple TV uses an 8-point track, a 34-point-radius circular crown rising 34
points, with 8-point shoulder fillets inside the same 84-point arch envelope,
and an 18-point dot in an 88-point row. Left/right retains accelerated directional
scrubbing and commits after 0.4 seconds without another move, or on focus
loss. Focus uses no surrounding box: the position dot changes to the active
accent and grows to 125% without shifting the timeline's position mapping.

Both platforms preview the new time while playback continues and seek once
the interaction finishes. The buffer remains anchored to actual playback,
not the preview. Unknown or invalid duration disables seeking. The timeline
is one accessible adjustable playback-position control; decorative shapes
and duplicate labels stay out of accessibility navigation.

The timeline also carries the media's structure, each part controlled by a
player setting:

- **Chapters** are cut as small gaps in the track. No gap is cut under the
  raised hump, too close to either end, or too close to another gap.
- **Skip segments** (intro, credits) are drawn as brand-tinted spans along the
  track.
- **Scrub preview:** while scrubbing, a preview frame and the chapter title
  float above the timeline when the server provides thumbnails.
- **End time:** the clock time the video will finish can replace the
  remaining-time label.

On Apple TV, directional presses still commit 0.4 seconds after the last move.
Swipes on the Siri Remote touch surface scrub as well; a swipe that does not
scrub is passed on to the controls. Back during a scrub cancels it and returns
to the playing position, and leaving the timeline cancels an uncommitted
scrub.

On tvOS, transport, jump, Skip Intro/Ending, audio, subtitle, and track-choice
controls use app-owned dark rounded surfaces. Live focus adds the shared
lime-to-teal ring, restrained glow, and optional scale; persistent track
selection remains visible as a quieter checkmark/ring. Never allow the native
white tvOS focus plate to replace these surfaces.

## Player overlays and panels

Everything the player lays over the video, other than the frozen chrome above,
draws with the PlinxUI tokens, surfaces and button roles. The Debug
`playerOverlays` UI-test route shows each one with fixture media.

- **Info panel.** It rises from the bottom over `PlinxVideoScrim.panel`. Its
  tabs are chips; on iPhone and iPad, Play from start (which drops its title
  when the row is narrow) and the close control are chips in the same row.
- **Chapters and queue.** Cards whose artwork takes `plinxCardFocus` on Apple
  TV. A chapter thumbnail shows the card placeholder while it loads or when
  there is none, never a spinner. The current chapter carries a checkmark in
  `textPrimary` on `badgeBackground`; the playing queue item carries Now
  Playing (`PlayerQueueCurrentBadge`) on a `badgeBackground` capsule, 8 points
  in: the label in `textPrimary`, which reads at 4.5:1 or better over any
  artwork whatever accent a parent picks, after a 6-point `selectionAccent`
  dot.
- **Pause screen.** `PlinxVideoScrim.pauseDim` and `pauseCorner` behind the
  details, which use the text roles.
- **Prompts, feedback and badges.** Up Next and the sleep timer check-in are
  `.video` glass at `Radius.overlay` with a `.primary` and a `.secondary`
  button; seek and player feedback and the player badges are `.video` glass.
  On Apple TV a player message (a sleep timer or skip confirmation) stands at
  the top centre, under the header while the controls show, so it never covers
  a subtitle.
- **Sync and zoom bars.** `.video` glass at `Radius.overlay` with white text;
  Done is `.plinx(.primary)`. On Apple TV, reset is a compact `.secondary` and
  the step buttons, which repeat while held, draw the same compact plate
  themselves (`surfaceSolid` with `PlinxFocusSurfaceStyle.tvButton`). On iPhone
  and iPad the step buttons are `surfaceRaised` plates at `Radius.compact`
  (`PlaybackOffsetStepPlate`). They have no press scale, so while held a plate
  adds a selected chip's accent tint (30%) and outline (68%): the color change
  is their only press cue. Reset stays a bare glyph, because it also sits beside
  the title of the Settings audio offset row, which shares this stepper. On
  Apple TV one Select steps once (the button's own action) and a held Select
  repeats. The value reads in its buttons' unit: audio in milliseconds,
  subtitles in seconds (`+0.1 s` buttons, a `+0.3 s` value).
- **Apple TV panels.** The Settings menu and its submenus, the audio and
  subtitle panels and subtitle appearance share one row: `plinxRowSurface` on
  `Radius.row` with the `.tvSettings` focus, text in the text roles, a
  checkmark in `selectionAccent` for the current choice and a `textTertiary`
  chevron for a submenu. Focus never scales a row or turns it white. This row
  is not exactly the audio and subtitle panel's earlier one, which changed
  too: 18-point corners instead of 20, an opaque `surfaceSolid` plate instead
  of 92%, a `strokeSubtle` (18%) hairline instead of 10%, and the `.tvSettings`
  focus (selection ring 0.72, glow 10, focus fill 0.14) instead of 0.62, 16
  and 0.10. It is compiled, not run, and is in the owner's Apple TV Remote
  pass.
- **Subtitle appearance on iPhone and iPad.** A `.video` glass panel at
  `Radius.overlay` beside or under the video, its title in `rowTitle` and Done
  a compact `.primary`; the appearance sections inside keep the Settings list.
- **Touch remote (tabletop).** `.tile` buttons whose glyphs use `tileGlyph`
  and, for play and pause, `tileGlyphProminent`. The Unlock tile's lock, above
  its own label, uses `tileGlyphLabeled` (34 semibold, its size before the
  roles).
- **Player Settings sheet (iPhone and iPad).** A system list like Settings;
  its version rows draw their title and detail in `textPrimary` and
  `textSecondary`.
- **Buffering.** `PlinxVideoBufferingOverlay`, the playback loading beacon, is
  the player's only buffering indicator; upstream's spinner is gone.

The frozen chrome keeps its own literals, and so do the parts that follow the
parent's subtitle appearance settings (subtitle text, its caption box and the
preview's stand-in video) and the black behind video.
`BrandingAssetsTests.test_playerOverlaysDrawWithPlinxUI` fails if a player
overlay takes a system button style, a white or primary opacity, a material, a
font size, a literal corner radius or a spinner again.

## Content Cards And Media Tiles

## Card priorities

Card design should prioritize:

1. artwork readability
2. title legibility
3. content-type clarity
4. progress/status clarity

Branding on cards is intentionally restrained.

## The media card

Every kid-facing media card is one card: `PlinxMediaCard` in PlinxUI, drawn
for app items by `MediaItemCard`. Home, Library (Recommended, Browse and
Collections on both platforms), collection pages, the Apple TV playlist grid,
the "see all" pages, the detail Extras and Related rails, and hub and person
pages use it. Search results are list rows whose thumbnails are the card with
its labels off, with the rating chip beside the title.

| Part | Rule |
|---|---|
| Shapes | `.poster` (2:3) for movies, shows, seasons and collections; `.landscape` (16:9) for clips, Other Videos and Continue Watching; `.folder`, a 2:3 `surfaceRaised` tile with the folder glyph and the folder's name inside (`rowTitle`, with a chevron) |
| Artwork | Clipped to `Radius.card` with a 1-point white 8% hairline. While it loads, or when the item has none, a `surfaceSubtle` block with the item's type glyph in 20% white. A title-only tile (`surfaceRaised`, the title in `cardTitle`) stands in when only the title is known |
| Badge | One mark at the top trailing corner, 8 points in, on a `badgeBackground` circle or capsule: watched (checkmark), episodes left (a count), downloaded or downloading (iPhone and iPad). Watch state comes first; the download badge shows only when there is none. Continue Watching shows no watch-state badge |
| Progress | A capsule 10 points in from the artwork's sides and bottom edge, 4 points tall (6 on Apple TV), `progressFill` on `progressTrack`. Clamped to a full bar; none at zero. Its accessibility value is a percentage |
| Rating chip | The US rating (`G`, `PG`, `TV-Y7`) at the bottom leading corner in a `badgeBackground` capsule, above the progress when both show. Search rows and Discover cards show it, so a kid can always see the rating that let a title through |
| Status line | Discover only: one line under the artwork, Watch (the accent), Ask, Asked, On its way or Video (`textSecondary`) |
| Labels | The title in `cardTitle` and `textPrimary`, then up to two metadata lines in `cardMetadata` and `textSecondary`, each on one line. Never dimmed on Apple TV. On Apple TV Home they fade only as the artwork's last visible slice leaves the shelf |
| Focus (Apple TV) | `plinxCardFocus` on the artwork only. The 20-point label gap reserves the halo, so a focused card (scale 1.08 plus the 4-point ring) never covers its labels and the labels never move |
| Touch | A tap opens. A completed long press opens quick actions and never also opens the item. On Apple TV the card is a plain button without the native focus plate; holding Select opens quick actions |
| Settings | Cards ignore the upstream interface settings (poster size, watch badges, card labels, spoiler protection), which no Plinx screen exposes |

The Downloads poster is the card's artwork too (iPhone and iPad): the card's
radius and hairline and the downloaded badge once the file is kept
(`DownloadPosterCardModel`). While the server prepares a transfer or it
downloads, the poster draws the card's progress capsule in the card's place,
measured as a download (`PlinxCardProgress(measure: .downloading)`), so
VoiceOver says "Downloading" rather than the card's "Watched so far". Before
any fraction is known (preparing at 0%, or a live transcode with no length) it
is an empty track. It keeps the Downloads layout around it. Each row has one
poster slot as tall as its tallest poster, and every artwork sits on the
slot's bottom edge, so the titles below share one line. While a download runs,
a 2-point accent outline surrounds the poster. The title uses `cardTitle`,
with the status line below it. Downloads' list rows use small posters with `Radius.badge` on a `surfaceSubtle` row with
`Radius.compact`, and their trailing play glyph is `IconSize.rowAction`. Both
press like every card (`PlinkButtonStyle`), which only dims under Reduce
Motion.

The connection recovery card and banner draw on `plinxGlass(.panel)` (the
card with `Radius.overlay`, the banner with `Radius.control`); Try Again is
`PlinxButtonStyle(.primary)`, compact in the banner. Their title and message
keep system text styles (headline and subheadline: 38 and 29 points on Apple
TV), which no type role matches on Apple TV.

Rails leave room for the halo: on Apple TV Home, 14 points above each card
and on each side between cards (so the visible gap between cards is 52
points) on top of the row's own inset; the first card stands on the content
edge, and its ring and scale reach into the page margin. Library rails and
grids, and the grids of pushed pages, keep the rail's 28 to 32-point gutters.

## Card rules

- Poster and tile art should retain rounded corners.
- Progress and metadata overlays should stay compact.
- Brand overlays should not obscure content art.
- Accent-colored status chips are allowed, but should be small and meaningful.
- Use neutral or white text first; use accent only when it communicates state or action.
- A screen never draws its own card. If a screen needs a card part that is
  missing, add it to `PlinxMediaCard` and document it here.
- On Apple TV, a rail that opens a page of everything in it ends with the See
  all card (`PlinxSeeAllCard` in PlinxUI; `PlinxSeeAllCardFace` with
  `plinxSeeAllCardStyle()` inside a navigation link): a `surfaceSolid` tile
  with the card hairline, exactly the rail's card artwork size
  (`PlinxSeeAllCard.artworkSize(shape:width:artworkHeight:)`: poster,
  landscape or square), a chevron (`IconSize.tile`) on a `surfaceRaised`
  circle over "See all" in `rowTitle`, standing where the next card would,
  with no labels under it. It takes the card focus on its tile and presses
  like the cards. Discover's rails (Seerr rows, New Videos, All Videos,
  Browse Channels), a library's Recommended rails and a title page's related
  rows show it: the library's only when the hub can open its page, a related
  row's only when the server says the hub has more titles than the row holds
  and the hub can open its page (`Hub.canShowViewAll`; `MediaCarousel` ends
  the row with it, opening `PlinxHubDetailView` through
  `MainCoordinator.Route.hubDetail`). A section title takes no focus on Apple
  TV, so the card is the rail's only way to its page there. VoiceOver reads
  the row's title for the card, with See all as the hint.

## Card geometry

- portrait cards for movies/TV
- landscape cards for clips/other videos
- rounded rectangles rather than hard edges

That distinction is part of the experience and should not be blurred casually.

## List rows, hub and person pages

- A playlist entry on iPhone and iPad is a list row (`MediaListRowMetrics`):
  the position number in `facts` and `textTertiary`, a 16:9 thumbnail with
  `Radius.compact`, the card's white 8% hairline, the card's badge and a
  progress capsule 6 points in, then the title (`rowTitle`, `textPrimary`),
  the subtitle (`facts`, `textSecondary`) and the metadata (`cardMetadata`,
  `textTertiary`), spaced like card labels. The playlist header shows the kind
  as an eyebrow, the title in `tileTitle` and the facts and summary in
  `textSecondary`; while entries load it shows the content beacon.
- On iPhone and iPad, the person page lays its cards out with
  `PosterGridMetrics` (the page margin) and the See all page
  (`PlinxHubDetailView`) with the library grid. Both show the content beacon
  while their titles load, and the See all page the inline beacon while its
  grid loads more, on Apple TV too.
- Every Apple TV pushed page (a collection, a playlist, a See all page, a
  person, My asks, a Discover section page, a Youtarr channel, and Youtarr's
  Video details sheet) starts with one band, `PlinxTVPageContextRow`: a Back
  button (`PlinxTVBackButtonLabel` in `PlinxButtonStyle(.secondary)`), then
  the page's title in `tileTitle`, on a `heroShade` band under the shell
  header. Back and the title stand on the content edge
  (`LayoutMetrics.tvContentEdgeInset`). The band is one focus section, so Up
  from anywhere in the page's first row reaches Back; Up from Back returns to
  the shell's tab, and Menu pops one page. A sheet, which has no shell above
  it, passes `clearsShell: false`, and Menu or Back closes it. A person's
  name shows once, in the band, above the portrait.
- The content under the band stands on the same edges: its scroll view
  (`PlinxTVPageScrollView`) runs to the screen's sides, so a focus-scaled card
  in the outer columns is never clipped, and pads its content by the token on
  both sides. The collection, playlist, See all, person and Seerr grids
  (`PlinxTVPageGrid`) fit as many columns of the rail's card size as the
  width allows with the rail gap and widen the cards to span both content
  edges (seven posters about 227 points wide, or five landscape cards about
  326), with rows the rail gap plus the focus halo apart. The Seerr grid is
  the one on a Seerr row's page and under Discover's Movies and Shows chips.
  One layout (`PlinxTVPageGridLayout`) sets these columns for every Apple TV
  card grid: the pushed pages, the library's Browse and Collections tabs and
  Youtarr's Channels page, which sizes it from the channel card. Youtarr's
  All videos page fills the same edges the same way from the video card's
  width. The page's own spacings
  live in `PlinxTVPageMetrics`.
- A pushed page focuses its first item when it opens (a playlist: Play), or
  the item the child left when coming back from a title. Back holds the focus
  while the content loads and when there is none. Content that arrives within
  one second of the page appearing (`PlinxTVPageFirstFocus.handOffWindow`)
  takes the focus from Back, but only while Back still holds it and no item
  has had it; content that arrives later leaves Back focused, so a child
  already pressing Back never lands on a title. Video details is the
  exception: it always opens on Back and never moves the focus to Ask, because
  Ask sends the request at once with no confirmation step. Down from Back
  reaches Ask, and Up from Ask reaches Back.
- The Apple TV playlist's Play is `PlinxButtonStyle(.primary)` and Shuffle
  `.secondary`; the Play and Shuffle row is one focus section.

## Buttons And Controls

## Button roles

`PlinxButtonStyle` (`Packages/PlinxUI/Sources/PlinxUI/Components/PlinxButtonStyle.swift`)
is the one button style. Use `.buttonStyle(.plinx(role))`; `width: .fit` hugs
the label instead of stretching, and `.controlSize(.small)` gives the compact
geometry (44 points, `Radius.compact`) for inline and icon buttons.

| Role | iPhone and iPad | Apple TV | Use |
|---|---|---|---|
| `.primary` | ultra-thin glass with a 30% accent fill, accent stroke, inner highlight and accent glow; `Radius.controlLarge`; at least 64 tall; white `buttonLabel` | `surfaceSolid` with a 32% accent fill, white label, at least 72 tall | the one main action of a screen, such as Play or Continue |
| `.secondary` | the same glass with an 18% accent fill; `Radius.control`; at least 52 tall; label in the accent | `surfaceSolid`, white label | supporting actions, Cancel, Retry |
| `.destructive` | `.secondary` geometry with a red fill, stroke and label | the same, with a red label | log out, delete, remove |
| `.brand` | lime-to-teal gradient, shell label, default glass highlight and shadow | shell fill with a gradient border | the parental gate's Unlock only |
| `.chip(isSelected:)` | capsule; resting `surfaceRaised` with a white label; selected 30% accent fill, accent outline, white label and a checkmark | the same, with `plinxFocusSurface` focus | filters, seasons, panel tabs |
| `.tile(isProminent:)` | `Radius.row` tile on `surfaceRaised`; prominent takes the primary glass | not used | the tabletop touch remote |
| `.action(isActive:)` | `Radius.control` plate in the secondary glass (active: the primary glass, read as selected) filling the width `PlinxActionRow` gives it; at least 64 tall; a `PlinxActionLabel` (accent glyph over an `actionLabel` that wraps to two lines) | `surfaceSolid` (active: 32% accent fill), at least 104 tall, `plinxFocusSurface` focus | the equal-width actions under a title's Play button (Restart, Watched, Favorite, Download, File Info) |

On iPhone and iPad the glass roles press down to 0.96 with `Motion.press`, the
outline tightens and the glow drops, with a haptic. On Apple TV, every role
draws its own `plinxFocusSurface` (gradient ring, 12% accent fill, 1.035 scale)
and the native white focus plate is never shown. Disabled buttons fade to 60%
(50% on Apple TV). Non-button chips use `plinxChip(isSelected:isFocused:)`.
Buttons that draw their own label, such as cards and rows, press with
`PlinkButtonStyle`; tvOS custom labels keep `plinxTVFocusButton`, which is
PlinxUI's `PlinxFocusSurfaceButtonStyle` (the press plus `plinxFocusSurface`,
with focus read inside the button) with the native plate off. The title page's
episode stills take the card focus (`plinxCardFocus`), never a bare lift.
Apple TV has
no pill style of its own: every Apple TV page's labeled Back
(`PlinxTVBackButtonLabel`) is `.secondary`, the title page's Read more a
compact `.secondary`, the library's tab chips and Browse controls are
`.chip`, and the title page's season pills use `plinxChip`. A chip's checkmark
means a choice in effect (a display type, a sort, active filters): the library's
Type and Sort toggles are never selected and show their open panel with a
chevron that points up. Settings keep
their own `PlinxSettings*` styles and layout, drawn with tokens of the same
values. In Debug builds each role exposes its name as its accessibility value
for UI tests: `plinxPrimary`, `plinxSecondary`, `plinxDestructive`,
`plinxBrand`, `plinxChip` or `plinxChipSelected`, and `plinxTile`
(`plinxDesignSemantic`). The Debug `designGallery` UI-test route draws every
role and the shared media card.

Player-mode selection surfaces should follow the same rules:

- use accent-aware glass rows and modal controls
- avoid default system blue checkmarks, tints, and selection glyphs
- keep audio, subtitle, and track choices visually aligned with the rest of the Plinx shell
- prefer branded accent strokes and soft fills over bright flat selection states

## Close and chrome buttons

Current shell buttons (`PlinxChromeButton`) use:

- icon-only treatment
- `plinxGlass(.chrome())`: thin material, 42% accent stroke and a soft accent
  shadow, the same numbers as the frozen player header, which reads them from
  `PlinxGlassMetrics`. Under Reduce Transparency the shell buttons turn opaque
  (`surfaceSolid`), while the player header keeps its thin material.
- accent icon color
- larger tap targets

Rules:

- Icon buttons must stay large and obvious for children and parents.
- Do not shrink shell buttons into tiny toolbar affordances.

## Copy And Tone

## Copy voice

Plinx copy should be:

- warm
- direct
- reassuring
- short
- low-jargon

## Do

- tell the user what to do next
- keep labels concrete
- use plain, parent-friendly wording
- make kid-facing labels simple and readable

## Avoid

- corporate marketing language inside the app
- clever jokes that reduce clarity
- overloaded instructional paragraphs
- link-like “learn more” patterns on kid-facing surfaces

## Accessibility And Readability

## Required behavior

- maintain strong contrast on dark-shell surfaces
- keep touch targets large
- preserve readable type sizing
- avoid accent-only meaning where a label or icon is needed
- support motion reduction through the existing playful-animation preference where appropriate

## Contrast rules

- white or near-white on dark shell is preferred
- dark green-charcoal on bright gradient is preferred
- muted gray is only for secondary/supporting text, never the main action

## Brand Do / Don't

## Do

- keep the dark shell + green-teal brand surface relationship intact
- use the logo as a hero anchor, not wallpaper
- use accent for interaction emphasis
- use soft glass and rounded geometry consistently
- let media art stay prominent in browsing flows
- keep branded full-screen moments sparse and confident

## Don't

- introduce Strimr branding anywhere in shipped Plinx surfaces
- replace the canonical green gradient with arbitrary alternatives
- use sharp-cornered panels for core branded surfaces
- flood content-heavy screens with giant brand gradients
- hard-code random colors when `.accentColor`, the color tokens, or the brand gradient already cover the case
- create visually unrelated feature islands with their own style system

## Implementation Rules For Future Work

When building a new screen:

1. Decide whether it is a full-screen branded moment or a dark-shell content moment.
2. Reuse existing logo, theme, accent, and glass patterns before introducing new ones.
   Visual tokens and shared components live in PlinxUI; screens don't declare
   their own. A missing color, type role, radius, metric or component goes into
   `Packages/PlinxUI` and this file first.
3. Use the existing typography scale before inventing one-off font styling.
4. Use accent for state and interaction, not for constant saturation.
5. Validate that the new screen still looks like it belongs next to sign-in, parental gate, home, and settings.

When changing branding:

1. Update code
2. Update this file
3. Update tests and screenshots as needed

## Brand-Sensitive Files To Review Together

Changes in these files usually imply a branding review:

- `Packages/PlinxUI/Sources/PlinxUI/Brand/PlinxBrand.swift`
- `Packages/PlinxUI/Sources/PlinxUI/Components/`
- `Packages/PlinxUI/Sources/PlinxUI/Surfaces/`
- `Packages/PlinxUI/Sources/PlinxUI/Tokens/`
- `PlinxApp/App/ThemeExtensions.swift`
- `PlinxApp/App/AppearanceSetup.swift`
- `PlinxApp/Views/Common/PlinxBrandedLoadingView.swift`
- `PlinxApp/Views/Common/PlinxBrandLogoView.swift`
- `PlinxApp/Views/Auth/`
- `PlinxApp/Views/ParentalGateView.swift`
- `PlinxApp/Views/RootTabView.swift`
- `PlinxApp/Views/KidsMainTabPicker.swift`
- `PlinxApp/Resources/Assets.xcassets/`
- `assets/branding/`

## Test Requirements For Branding Changes

Run these when branding, theme, assets, or branded shell behavior changes:

- `PlinxApp/UnitTests/BrandingAssetsTests.swift`: asset names and bundle
  lookups, the asset catalog, token values and contrast, radii, the source
  scan that keeps one design system, Debug-only branding hooks and `IconSize`
  glyphs in Plinx screens, the scan that keeps the player overlays on
  PlinxUI, the app-wide scan that keeps step 8's literals out
  (`test_screensKeepNoStep8Literals`; see "Where literals may stay"), and the
  scan that keeps every title surface's score beside its source
  (`test_screensDrawNoSourcelessScore`; see
  [Media-detail actions](#media-detail-actions))
- `PlinxApp/UITests/PlayerOverlayCaptureUITests.swift`: every player overlay
  and panel in portrait and landscape, for screen-by-screen comparison
- `PlinxApp/UITests/BrandingUITests.swift`: the parental PIN and gate, home and
  app-transition loading, content loading, the home header, sign-in, the
  loading and state galleries, the `designGallery` button roles and media card,
  media detail Play, the player's real Settings panel (Audio and Subtitles on
  top, selected and unselected audio rows, no playback speed), player buffering and loading, and the frozen
  player header
- relevant `Packages/PlinxUI` snapshot tests, on a 3x iPhone simulator (they
  skip on a 2x one; see `docs/development/ui-testing.md`)
- `PlinxApp/UITests/DesignAreaCaptureUITests.swift`: before-and-after
  captures of the screens a restyle touches, one test per step 8 area
- targeted UI tests for changed surfaces

Recommended additions when the visual language evolves materially:

- add or refresh snapshot coverage for any new branded component
- refresh at least one representative screenshot for the changed surface

## Documentation Update Rule

If any of the following changes, update this file in the same PR:

- logo asset policy
- full-screen brand gradient
- accent palette
- typography scale
- glass tokens
- button style rules
- app shell chrome
- branded auth, loading, settings, or parental gate conventions

This file is meant to prevent repeated explanation. If a reviewer or contributor would otherwise need to ask “what is the Plinx look supposed to be here?”, the answer should already live here.
