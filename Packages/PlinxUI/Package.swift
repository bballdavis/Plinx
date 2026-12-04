// swift-tools-version: 6.0
import PackageDescription

// ─────────────────────────────────────────────────────────────────────────────
// PlinxUI — Liquid Glass Theme Engine, Views, Navigation
// ─────────────────────────────────────────────────────────────────────────────
//
// PlinxUI is the presentation layer for Plinx. It owns:
//   • Tokens — color, type, radius, metric and motion roles every screen uses
//   • Surfaces — the plinxGlass roles, the focus surface and the card focus
//   • Components — PlinxButtonStyle, the one button style, with its press;
//     PlinxMediaCard, the one media card, with its badge, progress and
//     placeholder; PlinxStateView, the empty, error, offline and
//     unavailable states
//   • BabyLockOverlay — touch-absorbing parental protection
//   • PlinxLoadingStateView and PlinxLoadingIndicator — the loading system
//
// Module Boundary:
//   PlinxUI imports PlinxCore (for HapticManager and model types).
//   PlinxUI does not import the app's media stack (PlinxApp/Core).
//   Content reaches PlinxUI views only after the app's safety boundary
//   (SafeMediaServices in PlinxApp/Core/Safety) has filtered it.
//
// ─────────────────────────────────────────────────────────────────────────────

let package = Package(
    name: "PlinxUI",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v18),
        .tvOS(.v18),
        .macOS(.v14)
    ],
    products: [
        .library(name: "PlinxUI", targets: ["PlinxUI"])
    ],
    dependencies: [
        .package(path: "../PlinxCore"),
        // Test-only (PlinxUITests): pinned exactly like every remote package (AGENTS.md); never bundled in the app.
        .package(url: "https://github.com/pointfreeco/swift-snapshot-testing", exact: "1.19.7"),
    ],
    targets: [
        .target(
            name: "PlinxUI",
            dependencies: [
                .product(name: "PlinxCore", package: "PlinxCore")
            ],
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "PlinxUITests",
            dependencies: [
                "PlinxUI",
                .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
            ],
            exclude: [
                "Snapshots/__Snapshots__",
                "__Snapshots__"
            ]
        )
    ]
)
