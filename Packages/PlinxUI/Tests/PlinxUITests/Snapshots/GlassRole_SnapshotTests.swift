// ─────────────────────────────────────────────────────────────────────────────
// GlassRole_SnapshotTests.swift — each plinxGlass role, normal and with Reduce
// Transparency (docs/product/design-system-consolidation.md, step 4).
//
// The surfaces are drawn over a striped backdrop so the strokes, shadows, the
// dark panel base and the opaque fallback are all visible. Layer snapshots do
// not render system materials, so the thin material itself reads as clear
// here; the app captures (DesignBaselineUITests) show it. The package has no
// tint, so the accent resolves to the system accent. Baselines live in
// __Snapshots__/GlassRole_SnapshotTests/; missing ones are recorded on the
// first run (which then fails once), on the simulator the suite runs on.
// ─────────────────────────────────────────────────────────────────────────────

#if canImport(XCTest) && canImport(UIKit)
import XCTest
import SnapshotTesting
import SwiftUI
@testable import PlinxUI

@MainActor
final class GlassRole_SnapshotTests: PlinxSnapshotTestCase {
    private static let size = CGSize(width: 260, height: 140)

    private static let roles: [(name: String, role: PlinxGlassRole)] = [
        ("chrome", .chrome()),
        ("chrome-active", .chrome(isActive: true)),
        ("control-standard", .control(.standard)),
        ("control-compact", .control(.compact)),
        ("control-hero", .control(.hero)),
        ("panel", .panel),
        ("video", .video),
    ]

    func test_glassRoles_normal() {
        for entry in Self.roles {
            assertSnapshot(of: host(entry.role, isOpaque: false), as: .image(perceptualPrecision: 0.98, size: Self.size), named: entry.name)
        }
    }

    func test_glassRoles_reduceTransparency() {
        for entry in Self.roles {
            assertSnapshot(of: host(entry.role, isOpaque: true), as: .image(perceptualPrecision: 0.98, size: Self.size), named: entry.name)
        }
    }

    private func host(_ role: PlinxGlassRole, isOpaque: Bool) -> UIViewController {
        let shape = RoundedRectangle(cornerRadius: Radius.overlay, style: .continuous)
        let view = ZStack {
            HStack(spacing: 0) {
                PlinxBrand.lime
                PlinxBrand.shell
                Color.white
                PlinxBrand.teal
            }
            Text(verbatim: "Up Next")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.white)
                .frame(width: 180, height: 72)
                .background {
                    PlinxGlassSurface(role: role, shape: shape, isOpaque: isOpaque)
                }
        }
        .frame(width: 260, height: 140)
        .tint(PlinxBrand.teal)
        .environment(\.colorScheme, .dark)
        let controller = UIHostingController(rootView: view)
        controller.view.frame = CGRect(x: 0, y: 0, width: 260, height: 140)
        return controller
    }
}
#endif
