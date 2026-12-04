# Plinx Documentation

## Read This First

Use this directory as the canonical Markdown source of truth for Plinx. The
public Docusaurus site in `website/` renders these files without duplicating
their content.

For family-facing guidance, begin with `docs/welcome.md` and `docs/user/`.

Recommended reading order for most work:

1. `docs/architecture/overview.md`
2. `docs/architecture/repo-boundaries.md`
3. `docs/development/setup.md`
4. `docs/development/testing.md`

## Find The Right Doc

| Question | Source of truth |
|---|---|
| How the app is composed at runtime | `docs/architecture/overview.md` |
| How `project.yml` builds the app targets | `docs/architecture/runtime-build-graph.md` |
| Where a change belongs in the codebase | `docs/architecture/repo-boundaries.md` |
| Current repository layout and what is generated vs canonical | `docs/architecture/source-tree.md` |
| Codebase layers and the content-safety boundary | `docs/architecture/strimr-integration.md` |
| Where the absorbed Strimr code came from and how upstream changes are ported | `docs/maintenance/upstream-strimr.md` |
| Local setup and daily build commands | `docs/development/setup.md` |
| Which tests to run for a given change | `docs/development/testing.md` |
| Snapshot and UI test strategy details | `docs/development/ui-testing.md` |
| CI behavior and documentation guardrails | `docs/development/ci.md` |
| Automatic internal TestFlight delivery and credential setup | `docs/development/testflight-delivery.md` |
| Read-only Xcode Cloud monitoring | `docs/development/xcode-cloud-monitoring.md` |
| Calendar versioning, release promotion, and release tags | `docs/development/versioning-and-releases.md` |
| Brand assets, theme rules, and UI branding expectations | `docs/product/branding.md` |
| One design system: PlinxUI tokens, shared components, and the restyle steps | `docs/product/design-system-consolidation.md` |
| Settings layout, the parent gate, and the parent Manage area | `docs/product/settings-structure.md` |
| Seerr requests in Discover and unified Search, and their build status | `docs/product/seerr-discover.md` |
| Privacy, safety, secrets, and release validation rules | `docs/security/privacy-and-safety.md` |
| App Store submission copy | `docs/release/app-store.md` |
| Corresponding source and license obligations | `docs/release/open-source-compliance.md` |
| Why Plinx absorbed Strimr and what remains of that plan | `docs/maintenance/strimr-hard-fork-plan.md` |
| Future cleanup candidates outside this pass | `docs/maintenance/cleanup-roadmap.md` |
| Absorbed Strimr base, exact Swift package pins, and Xcode version | `docs/maintenance/current-dependencies.mdx` |

## Repo Map

| Path | Role | Status |
|---|---|---|
| `PlinxApp/` | Application shell, Plinx screens, the absorbed media stack (`Core/`, `Platform/`), app tests, resources | Canonical |
| `Packages/PlinxCore/` | Safety policy, rating normalization, parental gate logic, app-domain utilities | Canonical |
| `Packages/PlinxUI/` | Plinx design system and reusable UI | Canonical |
| `scripts/` | Build, simulator, validation, and test commands | Canonical |
| `.github/workflows/` | CI enforcement and build automation | Canonical |
| `assets/branding/` | Marketing/reference brand assets | Canonical reference assets |
| `screenshots/` | Product screenshots for docs/store material | Reference material |
| `docs/` | Engineering documentation | Canonical |
| `website/` | Docusaurus renderer, navigation, and theme | Canonical presentation layer; not a second doc source |
| `PlinxApp/Plinx.xcodeproj/` | Generated deployment mirror for Xcode Cloud | Tracked, but generated from `project.yml` |
| `build/`, `.build/`, `.swiftpm/`, `DerivedData/` | Generated local artifacts | Never source of truth |

## Change Matrix

| Change type | Update docs | Minimum validation |
|---|---|---|
| App structure, target composition, package boundaries | `docs/architecture/overview.md`, `docs/architecture/runtime-build-graph.md`, `docs/architecture/source-tree.md` | `./scripts/ui_tests.sh --core`, `./scripts/ui_tests.sh --ui`, app unit tests |
| Layer, provider, or content-safety boundary change | `docs/architecture/repo-boundaries.md`, `docs/architecture/strimr-integration.md`, `docs/security/privacy-and-safety.md` | `SafeMediaServicesTests`, tests covering the touched layer, and any affected live parity checks |
| Port of an upstream Strimr change | `docs/maintenance/upstream-strimr.md` | Tests covering the touched layer |
| Branding, theme, assets, or kid-facing UI chrome | `docs/product/branding.md` | Branding/unit tests, relevant snapshot tests, targeted UI tests |
| Safety, privacy, logging, secrets, or parental gate behavior | `docs/security/privacy-and-safety.md`, `docs/development/testing.md` | Safety/unit tests, targeted UI tests, release/archive validation when applicable |
| Scripts, CI, or contributor workflow | `docs/development/setup.md`, `docs/development/testing.md`, `docs/development/ci.md` | Run the modified script locally when possible; run docs guard |
| Release metadata or submission workflow | `docs/release/app-store.md`, `docs/development/ci.md` | Archive validation and any release-script checks touched by the change |
| User-facing product behavior, support, or privacy disclosure | `docs/user/`, `PRIVACY_POLICY.md` when legal disclosure changes | Documentation site build plus focused app validation |

When a change does not alter the source of truth, still refresh the relevant doc in the same PR or confirm that no update was needed.
