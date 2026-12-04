// ─────────────────────────────────────────────────────────────────────────────
// ButtonRole_SnapshotTests.swift — each PlinxButtonStyle role in its resting,
// pressed and disabled states, and chips selected and not
// (docs/product/design-system-consolidation.md, step 5).
//
// The drawn surface (`PlinxButtonSurface`) is rendered with each state passed
// in, because a ButtonStyle's pressed state cannot be forced from outside. The
// Apple TV branch (focused) only compiles for tvOS, which this suite does not
// run on. Layer snapshots do not render system materials, and the package has
// no tint, so the accent resolves to the system accent. Baselines live in
// __Snapshots__/ButtonRole_SnapshotTests/; missing ones are recorded on the
// first run (which then fails once).
// ─────────────────────────────────────────────────────────────────────────────

#if canImport(XCTest) && canImport(UIKit)
import XCTest
import SnapshotTesting
import SwiftUI
@testable import PlinxUI

@MainActor
final class ButtonRole_SnapshotTests: PlinxSnapshotTestCase {
    private static let size = CGSize(width: 320, height: 120)

    private static let roles: [(name: String, role: PlinxButtonStyle.Role)] = [
        ("primary", .primary),
        ("secondary", .secondary),
        ("destructive", .destructive),
        ("brand", .brand),
        ("chip", .chip(isSelected: false)),
        ("chip-selected", .chip(isSelected: true)),
        ("tile", .tile(isProminent: false)),
        ("tile-prominent", .tile(isProminent: true)),
    ]

    func test_buttonRoles_resting() {
        for entry in Self.roles {
            assertSnapshot(of: host(entry.role), as: Self.strategy, named: entry.name)
        }
    }

    func test_buttonRoles_pressed() {
        for entry in Self.roles {
            assertSnapshot(of: host(entry.role, isPressed: true), as: Self.strategy, named: entry.name)
        }
    }

    func test_buttonRoles_disabled() {
        for entry in Self.roles {
            assertSnapshot(of: host(entry.role, isEnabled: false), as: Self.strategy, named: entry.name)
        }
    }

    func test_compactDestructiveIconButton() {
        let view = PlinxButtonSurface(
            role: .destructive,
            width: .fit,
            minHeight: nil,
            isCompact: true,
            isPressed: false,
            isFocused: false,
            isEnabled: true
        ) {
            Image(systemName: "rectangle.portrait.and.arrow.right")
        }
        assertSnapshot(of: container(view), as: Self.strategy, named: "destructive-compact")
    }

    /// The actions under a title's Play button, one resting and one active, in a `PlinxActionRow`.
    func test_actionRow() {
        let view = PlinxActionRow {
            Button {} label: {
                PlinxActionLabel("Restart", systemImage: "arrow.counterclockwise")
            }
            .buttonStyle(.plinx(.action(isActive: false)))
            Button {} label: {
                PlinxActionLabel("Watched", systemImage: "checkmark.circle.fill", isActive: true)
            }
            .buttonStyle(.plinx(.action(isActive: true)))
        }
        assertSnapshot(of: container(view), as: Self.strategy, named: "action-row")
    }

    private static var strategy: Snapshotting<UIViewController, UIImage> {
        .image(perceptualPrecision: 0.98, size: size)
    }

    private func host(
        _ role: PlinxButtonStyle.Role,
        isPressed: Bool = false,
        isEnabled: Bool = true
    ) -> UIViewController {
        let isTile: Bool
        if case .tile = role { isTile = true } else { isTile = false }
        let view = PlinxButtonSurface(
            role: role,
            width: .fill,
            minHeight: nil,
            isCompact: false,
            isPressed: isPressed,
            isFocused: false,
            isEnabled: isEnabled
        ) {
            Label {
                Text(verbatim: "Play")
            } icon: {
                Image(systemName: "play.fill")
            }
        }
        .frame(height: isTile ? 88 : nil)
        return container(view)
    }

    private func container(_ content: some View) -> UIViewController {
        let view = content
            .padding(20)
            .frame(width: Self.size.width, height: Self.size.height)
            .background(PlinxBrand.shell)
            .environment(\.colorScheme, .dark)
        let controller = UIHostingController(rootView: view)
        controller.view.frame = CGRect(origin: .zero, size: Self.size)
        return controller
    }
}
#endif
