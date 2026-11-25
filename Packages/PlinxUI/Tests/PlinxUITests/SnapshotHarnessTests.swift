// ─────────────────────────────────────────────────────────────────────────────
// SnapshotHarnessTests.swift
// ─────────────────────────────────────────────────────────────────────────────
//
// Pixel-diff snapshot tests for PlinxUI components across three device sizes:
//   iphoneSE  — compact width (320pt), catches text/layout truncation
//   iphone    — standard width (375pt)
//   iPadPro13 — regular width (1024pt), catches iPad-specific layout breaks
//
// FIRST RUN: set `isRecording = true` in setUp(), run once on iPhone 15
// simulator, commit __Snapshots__/, then set back to false.
//
// References: docs/development/ui-testing.md — "Component rendering" layer
// ─────────────────────────────────────────────────────────────────────────────

#if canImport(XCTest) && canImport(UIKit)
import XCTest
import SnapshotTesting
import SwiftUI
@testable import PlinxUI

@MainActor
final class SnapshotHarnessTests: XCTestCase {

    override func setUp() {
        super.setUp()
        // Flip to `true` to regenerate baselines, commit __Snapshots__/, flip back.
        // isRecording = true
    }

    // MARK: - Device matrix
    //
    // Three configs cover compact (SE), standard (X), and regular-width (iPad).
    // Every multi-device test runs all three in one pass.

    private static let deviceMatrix: [(name: String, config: ViewImageConfig)] = [
        ("iphoneSE",  .iPhoneSe),
        ("iphone",    .iPhoneX),
        ("iPadPro13", .iPadPro12_9),
    ]

    // MARK: - PlinxErrorView
    //
    // Verifies: message text is visible, retry button present/absent.

    func test_errorView_withRetry_acrossDevices() {
        let view = PlinxErrorView(message: "Could not load content.") { /* retry */ }
        let host = UIHostingController(rootView: view)
        for device in Self.deviceMatrix {
            assertSnapshot(of: host, as: .image(on: device.config), named: device.name)
        }
    }

    func test_errorView_noRetryButton() {
        let view = PlinxErrorView(message: "No connection — check your network.")
        assertSnapshot(
            of: UIHostingController(rootView: view),
            as: .image(on: .iPhoneX),
            named: "no-retry-iphone"
        )
    }

    // MARK: - BabyLockModifier
    //
    // Verifies: badge is visible when locked; no overlay when unlocked.
    // The badge must appear on all three device sizes (including iPad).

    func test_babyLock_enabled_showsBadge_acrossDevices() {
        let content = Text("Kids content")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.blue.opacity(0.15))
            .modifier(BabyLockModifier(isEnabled: .constant(true)))
        let host = UIHostingController(rootView: content)
        for device in Self.deviceMatrix {
            assertSnapshot(of: host, as: .image(on: device.config), named: device.name)
        }
    }

    func test_babyLock_disabled_noOverlay() {
        let content = Text("Visible to user")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.green.opacity(0.15))
            .modifier(BabyLockModifier(isEnabled: .constant(false)))
        assertSnapshot(
            of: UIHostingController(rootView: content),
            as: .image(on: .iPhoneX),
            named: "unlocked-iphone"
        )
    }

    // MARK: - Plinx loading indicator

    func test_loadingIndicator_variants_acrossDevices() {
        let gallery = VStack(spacing: 28) {
            HStack(alignment: .bottom, spacing: 24) {
                PlinxLoadingIndicator(
                    size: .compact,
                    surface: .transparent,
                    label: "Compact"
                )
                PlinxLoadingIndicator(
                    size: .regular,
                    surface: .glass,
                    label: "Regular"
                )
            }

            PlinxLoadingIndicator(
                size: .hero,
                surface: .video,
                label: "Buffering…"
            )
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.045, green: 0.07, blue: 0.055))
        .environment(\.plinxLoadingReduceMotionOverride, true)

        for device in Self.deviceMatrix {
            assertSnapshot(
                of: UIHostingController(rootView: gallery),
                as: .image(on: device.config),
                named: device.name
            )
        }
    }

    func test_loadingIndicator_reduceMotion_staticPerimeter() {
        let view = PlinxLoadingIndicator(
            size: .hero,
            surface: .video,
            label: "Buffering…"
        )
        .padding(32)
        .background(Color.black)
        .environment(\.plinxLoadingReduceMotionOverride, true)

        assertSnapshot(
            of: UIHostingController(rootView: view),
            as: .image(size: CGSize(width: 390, height: 390)),
            named: "reduce-motion"
        )
    }

    func test_progressStyle_determinateRemainsLinear() {
        let view = ProgressView(value: 0.45)
            .progressViewStyle(PlinxProgressViewStyle())
            .frame(width: 260)
            .padding(24)
            .background(Color.black)

        assertSnapshot(
            of: UIHostingController(rootView: view),
            as: .image(size: CGSize(width: 320, height: 80)),
            named: "determinate-linear"
        )
    }
}
#endif
