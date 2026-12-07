<a href="https://bballdavis.github.io/Plinx/">
  <img src="docs/assets/readme/banner.webp" alt="Plinx: family media, thoughtfully managed. For iPhone, iPad, and Apple TV. The Plinx Home screen on iPhone and iPad, showing the sample library." width="100%" />
</a>

<p align="center">
  <b>A parent-managed player for the Plex or Jellyfin library your family already has.</b><br />
  Parents choose the libraries and rating limits behind a parental gate. Kids browse, search, and watch what's approved.
</p>

<p align="center">
  <a href="https://bballdavis.github.io/Plinx/"><img alt="Documentation: bballdavis.github.io/Plinx" src="https://img.shields.io/badge/docs-bballdavis.github.io%2FPlinx-9EEE73?style=for-the-badge&labelColor=0B120E&logo=docusaurus&logoColor=9EEE73" /></a>
  <a href="https://bballdavis.github.io/Plinx/docs/user/platform-status"><img alt="Platforms: iPhone, iPad, and Apple TV" src="https://img.shields.io/badge/iPhone%20%C2%B7%20iPad%20%C2%B7%20Apple%20TV-399E91?style=for-the-badge&labelColor=0B120E&logo=apple&logoColor=white" /></a>
  <a href="https://bballdavis.github.io/Plinx/docs/user/getting-started"><img alt="Works with Plex and Jellyfin" src="https://img.shields.io/badge/works%20with-Plex%20%C2%B7%20Jellyfin-9EEE73?style=for-the-badge&labelColor=0B120E" /></a>
  <a href="https://bballdavis.github.io/Plinx/docs/user/privacy-policy"><img alt="Privacy: zero collection" src="https://img.shields.io/badge/privacy-zero%20collection-399E91?style=for-the-badge&labelColor=0B120E" /></a>
  <a href="LICENSE"><img alt="License: GPL-3.0" src="https://img.shields.io/badge/license-GPL--3.0-9EEE73?style=for-the-badge&labelColor=0B120E" /></a>
</p>

<h3 align="center">
  📖 <a href="https://bballdavis.github.io/Plinx/">Read the full guide at bballdavis.github.io/Plinx</a>
</h3>

<p align="center">
  <a href="https://bballdavis.github.io/Plinx/docs/user/getting-started">Getting started</a> ·
  <a href="https://bballdavis.github.io/Plinx/docs/user/parent-guide">Parent guide</a> ·
  <a href="https://bballdavis.github.io/Plinx/docs/user/apple-tv">Apple TV</a> ·
  <a href="https://bballdavis.github.io/Plinx/docs/user/youtarr">Youtarr</a> ·
  <a href="https://bballdavis.github.io/Plinx/docs/development/setup">Developers</a> ·
  <a href="https://bballdavis.github.io/Plinx/docs/architecture/overview">Architecture</a>
</p>

---

## ✨ Highlights

<table>
  <tr>
    <td width="33%" valign="top">
      <a href="https://bballdavis.github.io/Plinx/docs/user/parent-guide#seerr-requests"><img src="docs/assets/readme/card-seerr.webp" width="250" alt="Kids ask. You decide. A movie page on iPhone whose one button is Ask a grown-up." /></a>
      <br />
      <b>Seerr requests</b><br />
      Discover shows titles within the family's rating limits. A child can only ask; nothing is added until a grown-up approves it.<br />
      <a href="https://bballdavis.github.io/Plinx/docs/user/parent-guide#seerr-requests">Set up Seerr →</a>
    </td>
    <td width="33%" valign="top">
      <a href="https://bballdavis.github.io/Plinx/docs/user/youtarr"><img src="docs/assets/readme/card-youtarr.webp" width="250" alt="Videos you approve. The Discover tab on iPhone with sample videos from a Youtarr service." /></a>
      <br />
      <b>Youtarr discovery</b><br />
      A parent-managed Youtarr service adds filtered videos and requests, with no external links on kid-facing screens.<br />
      <a href="https://bballdavis.github.io/Plinx/docs/user/youtarr">Explore Youtarr →</a>
    </td>
    <td width="33%" valign="top">
      <a href="https://bballdavis.github.io/Plinx/docs/user/parent-guide"><img src="docs/assets/readme/card-controls.webp" width="250" alt="Clear controls, no clutter. Parental controls on iPhone with the movie and TV rating limits enlarged." /></a>
      <br />
      <b>Parental controls</b><br />
      Profiles, rating limits, library visibility, playback, and offline downloads, all behind the parental gate.<br />
      <a href="https://bballdavis.github.io/Plinx/docs/user/parent-guide">Read the parent guide →</a>
    </td>
  </tr>
</table>

## 🎬 Try it with no server

Every build ships a sample library of original movies, episodes, and videos, so you can look around before connecting anything.

| Device | How to open the sample library |
|---|---|
| iPhone, iPad | **Sign-in information** → **Explore the Demo Library** |
| Apple TV | **Explore the Demo Library**, just below **Continue** on the first screen |

The demo parental PIN is **`2468`**. Demo settings are kept apart from your family's. More in [Try Plinx without an account](https://bballdavis.github.io/Plinx/docs/user/getting-started#try-plinx-without-an-account) and the [product tour](https://bballdavis.github.io/Plinx/docs/user/product-tour).

## 🛠️ Build from source

The App Store listing is coming soon. Until then, build Plinx yourself on a Mac with Xcode ([which version](https://bballdavis.github.io/Plinx/docs/maintenance/current-dependencies)) and Homebrew.

**1. Clone the repository**

```bash
git clone https://github.com/bballdavis/Plinx.git && cd Plinx
```

**2. Install XcodeGen**

```bash
brew install xcodegen
```

**3. Build and run on a simulator**

```bash
./scripts/run_iphone_sim.sh
```

```bash
./scripts/run_ipad_sim.sh
```

```bash
./scripts/run_appletv_sim.sh
```

**4. Run the logic tests**

```bash
./scripts/ui_tests.sh
```

<details>
<summary><b>Prefer Xcode, or working on the docs site?</b></summary>
<br />

Open the project and run the `Plinx-iOS` or `Plinx-tvOS` scheme:

```bash
open PlinxApp/Plinx.xcodeproj
```

Preview the documentation site locally (Node 22 or later):

```bash
npm ci --prefix website && npm run start --prefix website
```

</details>

Full instructions: [developer setup](https://bballdavis.github.io/Plinx/docs/development/setup) · [testing](https://bballdavis.github.io/Plinx/docs/development/testing) · [CI](https://bballdavis.github.io/Plinx/docs/development/ci) · [releases](https://bballdavis.github.io/Plinx/docs/development/versioning-and-releases)

## 🧭 Find your way around

| I want to… | Start here |
|---|---|
| Set Plinx up for my family | [Getting started](https://bballdavis.github.io/Plinx/docs/user/getting-started) |
| Choose ratings, libraries, and profiles | [Parent guide](https://bballdavis.github.io/Plinx/docs/user/parent-guide) |
| Watch on the big screen | [Apple TV](https://bballdavis.github.io/Plinx/docs/user/apple-tv) |
| Take shows on the road | [Downloads and offline](https://bballdavis.github.io/Plinx/docs/user/downloads-and-offline) |
| Add parent-approved videos | [Youtarr](https://bballdavis.github.io/Plinx/docs/user/youtarr) |
| Know what Plinx keeps and shares | [Privacy and support](https://bballdavis.github.io/Plinx/docs/user/privacy-and-support) |
| See how the app is built | [Architecture overview](https://bballdavis.github.io/Plinx/docs/architecture/overview) |
| Find where every title is checked | [Codebase layers and the safety boundary](https://bballdavis.github.io/Plinx/docs/architecture/strimr-integration) |
| Port a fix from upstream Strimr | [Upstream Strimr provenance](https://bballdavis.github.io/Plinx/docs/maintenance/upstream-strimr) |
| Check the pinned packages and Xcode | [Current dependencies](https://bballdavis.github.io/Plinx/docs/maintenance/current-dependencies) |

<details>
<summary><b>What's in this repository</b></summary>
<br />

| Path | What lives there |
|---|---|
| `PlinxApp/` | The app: `Core` (sessions, providers, player, and the content-safety boundary), `Platform`, `Views`, `ViewModels`, `Adapters`, `App` |
| `Packages/` | `PlinxCore` (policy) and `PlinxUI` (design tokens and shared components) |
| `docs/` | Every guide; the site renders these files |
| `website/` | The Docusaurus site at [bballdavis.github.io/Plinx](https://bballdavis.github.io/Plinx/) |
| `scripts/` | Build, run, test, and release tools ([scripts guide](scripts/README.md)) |
| `assets/branding/` | Logos, app icons, and brand colors |

The [source tree](https://bballdavis.github.io/Plinx/docs/architecture/source-tree) page explains what each folder owns.

</details>

## 💚 Privacy, support, and license

- **Zero collection.** Plinx does not collect analytics, crash reports, or usage telemetry. Read the [privacy policy](https://bballdavis.github.io/Plinx/docs/user/privacy-policy).
- **Support.** Report reproducible problems in [GitHub Issues](https://github.com/bballdavis/Plinx/issues).
- **License.** Plinx is free software under the [GPL-3.0](LICENSE). It grew from [Strimr](https://github.com/wunax/strimr), whose code now lives in `PlinxApp/Core` and `PlinxApp/Platform`; see [open-source compliance](https://bballdavis.github.io/Plinx/docs/release/open-source-compliance) for notices and corresponding source.
