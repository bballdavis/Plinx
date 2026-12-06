# Architecture Overview

## Release Safety Boundaries

`ParentalAccessCoordinator` is the single authorization state for settings and
other parent-only surfaces. Every content source a provider exposes passes one
boundary: `MediaServices.init` wraps each service in `SafeMediaServices`,
which asks `ContentSafetyGate` about every title (`PlinxApp/Core/Safety`).
Playback checks each title again in `PlinxPlaybackLauncher` and at the player's
load site. Playlists are reduced to allowed entries, and a download plays only
for the profile that owns it and only while the current policy allows it.

The 2026.08 App Store release ships iOS, iPadOS, and tvOS product routes.
Downloads remain limited to iOS and iPadOS. Live TV is not offered. Seerr
discovery and requests were off for kids in that release; they are on in
internal TestFlight builds from 2026-11-29, behind each profile's own Seerr
link.

## Product Model

Plinx is one codebase. In November 2026 it absorbed the source of Strimr, the
open-source Plex and Jellyfin client it used to build against; that code is
now Plinx code, edited in place. Plinx owns the whole app: the product shell,
branding, safety rules, parental controls, the provider layer for Plex and
Jellyfin, sessions, playback, and downloads.

Core constraints:

- Kid safety is the top-level product requirement.
- Zero collection is the privacy baseline.
- No external links in kid-facing UI.
- One implementation per concept: change or delete the original instead of
  adding a wrapper or a same-named replacement.
- Enforce content safety at the boundary, not screen by screen.

## Runtime Shape

`PlinxApp/project.yml` defines one app target per platform (`Plinx-iOS`,
`Plinx-tvOS`). Each compiles a single module from:

- the Plinx layer: `PlinxApp/App`, `Views`, `ViewModels`, and `Adapters`
- the absorbed media stack: `PlinxApp/Core` and
  `PlinxApp/Platform/<platform>`
- the local packages `Packages/PlinxCore` and `Packages/PlinxUI`
- Swift packages pinned exactly in `project.yml`: AetherEngine (playback),
  GRDB (the offline store), and SwiftAssRenderer (ASS and SSA subtitles)

AetherEngine is consumed only by the app targets. See the
[runtime build graph](runtime-build-graph.md) and the
[codebase architecture](strimr-integration.md) for the composition root,
sessions, and the safety boundary.

## Module Ownership

### `PlinxApp/App`

The composition root (`PlinxApp.swift`), lifecycle hardening,
`ParentalAccessCoordinator`, settings sanitizing, the App Review sample
library, UI-test bootstraps, and the Youtarr client.

### `PlinxApp/Views`, `ViewModels`, `Adapters`

Plinx presentation: root tabs and onboarding, profile selection, Home,
Library, Search, detail screens, player chrome and timeline, parent settings
(including sign-out), the downloads grid, playback launch, and watched state.
Offline on iPhone and iPad, the downloads grid is the whole app, with a compact
connection banner (`PlinxConnectionRecoveryView`, banner style) above its
title and no Back button. At launch `PlinxLaunchHold` keeps Plinx loading on
screen until a server answers, a definitive failure (no network path, a
failed update, no server left to try) or a five-second grace period, so the
offline root never flashes while the app is still connecting.
`PlinxSessionRecovery` decides when the session root
repeats work that failed while the device was locked or offline, such as a
background launch that could not read the Keychain. A library's Recommended
tab is driven by `PlinxLibraryRecommendedModel`, which adds Plinx's own rows
to the server's and opens their "see all" page, `PlinxHubDetailView`; the
[absorbed codebase guide](strimr-integration.md#library-recommendations)
describes both.

### `PlinxApp/Core`

The shared media stack: sessions, accounts and the server registry, the Plex
and Jellyfin providers, the content-safety boundary (`Core/Safety`), feature
view models, the player controller, models, networking, the offline store and
downloads (iOS), and the settings store.

### `PlinxApp/Platform/<platform>`

Platform screens kept from upstream: player wrappers and views, detail and
library pieces, downloads (iOS), and settings sections Plinx reuses.

### `Packages/PlinxCore/`

Plinx domain logic with no app dependencies:

- `SafetyPolicy`, `SafetyInterceptor`, and rating normalization
- parental gate helpers
- app-domain utilities like haptics

### `Packages/PlinxUI/`

The Plinx design system, and the only one: the absorbed upstream theme
(`Core/Views/Theme`) is gone. Visual tokens and shared components live here;
screens don't declare their own.

- `Brand/`: `PlinxBrand`, the identity colors and gradient
- design tokens in `Tokens/` with Plinx values: color roles, text roles, corner radii, motion and generic layout
  metrics. The rail spacing and card sizes of each `MediaCarousel.Layout` depend on app types and stay next to the
  rail in `PlinxApp/Core/Views/Media/MediaCarousel.swift`
- surfaces in `Surfaces/`: the `plinxGlass` roles, the focus surface and the Apple TV card focus
- components in `Components/`: `PlinxButtonStyle`, the one button style, with chips, the press and
  `plinxDesignSemantic(_:)`, which exposes a design role to UI tests in Debug builds only; `PlinxMediaCard`, the one
  media card (poster, landscape and folder shapes, badge, progress, rating chip, Discover status line and loading
  placeholder), which the app draws through its `MediaItemCard` adapter (`PlinxApp/Views/Common/MediaItemCard.swift`);
  and `PlinxStateView`, the one empty, error, offline and unavailable state
- `Mascot/`: the loading indicator in its compact, regular and hero sizes, and `PlinxLoadingStateView`
- `BabyLock/`: the touch lock the app root applies (`.babyLock(isEnabled:)`)
- `Views/PlinxRefreshable.swift`: pull to refresh with the Plinx indicator
- `Views/PlinxNavigationBarNeverMinimizes.swift`: `plinxNavigationBarNeverMinimizes()`, which keeps a system
  navigation bar, with its title and buttons, while its page scrolls (iOS 27 would otherwise minimize it on a short
  window); every page that shows the system bar applies it inside its navigation stack

The app keeps only what needs app types: the accent palette, the chrome size and animation preferences and the
chrome buttons (`PlinxApp/App/ThemeExtensions.swift`), the card adapter, the branded loading view and the branding
semantics (`PlinxApp/Views/Common`).

## Practical Editing Rules

1. Put a change where its concept lives: shared session, provider, model, and
   player behavior in `Core`; a platform screen in `Platform/<platform>`;
   Plinx presentation in `Views`, `ViewModels`, and `Adapters`; app wiring in
   `App`; policy and design primitives in the packages.
2. Content safety belongs in `Core/Safety`. A new provider requirement needs a
   classification in `SafeMediaServices.reviewedRequirements` and coverage in
   `SafeMediaServicesTests`.
3. Keep persisted identifiers, such as the Keychain key
   `strimr.plex.authToken`, unless a migration preserves families' sign-in and
   data.
4. Port upstream Strimr changes by hand, following
   [upstream Strimr provenance](../maintenance/upstream-strimr.md).
