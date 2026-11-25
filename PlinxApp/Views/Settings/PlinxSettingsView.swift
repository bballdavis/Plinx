import PlinxCore
import PlinxUI
import SwiftUI

/// The Plinx settings screen, protected by a parental gate.
///
/// Everything here is parent-only. One gated container and one access lease
/// hold the whole tree, and the layouts (`PlinxSettingsShells.swift`, the
/// Apple TV split) only arrange the same section pages
/// (`SettingsSectionPage`), listed by `SettingsSection`. Upstream's Settings
/// shells were not kept, so playback speed, external players, trackers and
/// Seerr integrations never appear.
struct PlinxSettingsView: View {
    @Environment(ParentalAccessCoordinator.self) private var parentalAccessCoordinator
    private let bypassGateForTesting: Bool
    private let contentFocusRequest: Int
    private let onRequestShellNavigationFocus: () -> Void
    private let onClose: (() -> Void)?

    /// - Parameters:
    ///   - isUnlocked: Debug UI-test routes only; skips the gate.
    ///   - onClose: closes Settings through the presenting shell, which
    ///     relocks the gate. `nil` shows no close button.
    init(
        isUnlocked: Bool = false,
        contentFocusRequest: Int = 0,
        onRequestShellNavigationFocus: @escaping () -> Void = {},
        onClose: (() -> Void)? = nil
    ) {
        bypassGateForTesting = isUnlocked
        self.contentFocusRequest = contentFocusRequest
        self.onRequestShellNavigationFocus = onRequestShellNavigationFocus
        self.onClose = onClose
    }

    var body: some View {
        if bypassGateForTesting || parentalAccessCoordinator.isUnlocked {
            SettingsBody(
                contentFocusRequest: contentFocusRequest,
                onRequestShellNavigationFocus: onRequestShellNavigationFocus,
                onClose: onClose
            )
        } else {
            ParentalGateView(onAllowed: {})
        }
    }
}

// MARK: - Settings body

private struct SettingsBody: View {
    let contentFocusRequest: Int
    let onRequestShellNavigationFocus: () -> Void
    let onClose: (() -> Void)?

    @Environment(LibraryStore.self) private var libraryStore
    @Environment(ParentalAccessCoordinator.self) private var parentalAccessCoordinator

    @State private var accessLease = PlinxSettingsAccessLease()
    #if !os(tvOS)
    /// Kids and content every time Settings opens (decision 3A).
    @State private var section = SettingsSection.first
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    var body: some View {
        platformContent
            .task {
                if libraryStore.libraries.isEmpty {
                    try? await libraryStore.loadLibraries()
                }
            }
            .onAppear {
                accessLease.hold(parentalAccessCoordinator)
            }
    }

    @ViewBuilder
    private var platformContent: some View {
        #if os(tvOS)
        // Opens on Kids and content too: the split's navigation starts there.
        PlinxTVSettingsSplitView(
            contentFocusRequest: contentFocusRequest,
            onRequestShellNavigationFocus: onRequestShellNavigationFocus,
            onClose: onClose ?? {}
        )
        #else
        if PlinxSettingsLayoutPolicy.usesSidebar(
            isPad: UIDevice.current.userInterfaceIdiom == .pad,
            horizontalSizeClass: horizontalSizeClass
        ) {
            PlinxSettingsSplitShell(
                selection: $section,
                sections: SettingsSection.visible(),
                onClose: onClose
            )
        } else {
            PlinxSettingsPhoneShell(
                selection: $section,
                sections: SettingsSection.visible(),
                onClose: onClose
            )
        }
        #endif
    }
}

// MARK: - Copy and links

/// Settings copy added with the multi-account port (Plinx strings table).
enum PlinxSettingsCopy {
    static var accountsFooter: String {
        String(
            localized: "settings.accounts.plinx.footer",
            defaultValue: "Add a Plex account or a Jellyfin server and choose which servers this profile uses. Every server follows the same content ratings.",
            table: "Plinx"
        )
    }

    static var playerFooter: String {
        String(
            localized: "settings.player.plinx.footer",
            defaultValue: "Videos always play in Plinx, at normal speed.",
            table: "Plinx"
        )
    }

    static var bedtimeFooter: String {
        String(
            localized: "settings.playback.plinx.bedtime.footer",
            defaultValue: "The bedtime timer starts with every video and pauses playback when it runs out. Set Play next episode to Off to stop after each episode.",
            table: "Plinx"
        )
    }
}

/// Legal and support destinations, shown only inside parent-gated Settings.
enum PlinxSettingsLinks {
    static let plinxSource = URL(string: "https://github.com/bballdavis/Plinx")!
    static let privacyPolicy = URL(string: "https://bballdavis.github.io/Plinx/docs/user/privacy-policy")!
    static let support = URL(string: "https://github.com/bballdavis/Plinx/issues")!
}
