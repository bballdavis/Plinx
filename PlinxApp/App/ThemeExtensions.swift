import SwiftUI
import PlinxUI

// ─────────────────────────────────────────────────────────────────────────────
// ThemeExtensions
//
// The app-side pieces of the Plinx look: the stored accent palette, the chrome
// size and animation preferences, and the chrome buttons. The color, type,
// radius and motion roles are PlinxUI tokens (Packages/PlinxUI/.../Tokens).
//
// The user-selectable accent color is stored in AppStorage under
// "plinx.accentColorName" and applied as a root `.tint()` in PlinxApp.swift.
// This `.tint()` propagates to tab items, toggles, pickers, and buttons
// app-wide, and the `selectionAccent`, `progressFill` and `strokeAccent` tokens
// follow it.
// ─────────────────────────────────────────────────────────────────────────────

// ─────────────────────────────────────────────────────────────────────────────
// PlinxAccentColor — Stored accent color palette
// ─────────────────────────────────────────────────────────────────────────────

enum PlinxAccentColor: String, CaseIterable, Identifiable {
    case orange, red, blue, green, teal, pink, yellow, purple

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .orange: return .orange
        case .red:    return Color(red: 0.93, green: 0.15, blue: 0.15)
        case .blue:   return Color(red: 0.2, green: 0.5, blue: 0.98)
        case .green:  return Color(red: 16.0 / 255.0, green: 185.0 / 255.0, blue: 129.0 / 255.0)
        case .teal:   return Color(red: 0.18, green: 0.72, blue: 0.72)
        case .pink:   return Color(red: 0.95, green: 0.35, blue: 0.6)
        case .yellow: return Color(red: 0.98, green: 0.8, blue: 0.1)
        case .purple: return Color(red: 0.6, green: 0.28, blue: 0.98)
        }
    }

    var label: String {
        rawValue.capitalized
    }
}

enum PlinxChromeButtonSizePreference: String, CaseIterable, Identifiable {
    static let storageKey = "plinx.chromeButtonSize"
    static let defaultValue: Self = .medium

    case small, medium, large

    var id: String { rawValue }

    var sideLength: CGFloat {
        switch self {
        case .small:
            return 39
        case .medium:
            return 52
        case .large:
            return 78
        }
    }

    var iconFontSize: CGFloat {
        switch self {
        case .small:
            return 17
        case .medium:
            return 22
        case .large:
            return 30
        }
    }

    var cornerRadius: CGFloat {
        switch self {
        case .small:
            return 12
        case .medium, .large:
            return 14
        }
    }

    var sliderIndex: Double {
        switch self {
        case .small:
            return 0
        case .medium:
            return 1
        case .large:
            return 2
        }
    }

    var localizationKey: String {
        switch self {
        case .small:
            return "settings.appearance.buttons.small"
        case .medium:
            return "settings.appearance.buttons.medium"
        case .large:
            return "settings.appearance.buttons.large"
        }
    }

    var localizedLabel: String {
        NSLocalizedString(localizationKey, tableName: "Plinx", comment: "")
    }

    static func from(sliderIndex: Double) -> Self {
        switch Int(sliderIndex.rounded()) {
        case 0:
            return .small
        case 2:
            return .large
        default:
            return .medium
        }
    }
}

extension View {
    /// Hands the parent's chrome button size to PlinxUI, whose `PlinxPageHeader` makes its row as tall as a chrome
    /// button. Apply it inside `defaultAppStorage(_:)`, so a demo session reads the demo's own preference.
    func plinxChromeButtonSizeEnvironment() -> some View {
        modifier(PlinxChromeButtonSizeEnvironment())
    }
}

private struct PlinxChromeButtonSizeEnvironment: ViewModifier {
    @AppStorage(PlinxChromeButtonSizePreference.storageKey)
    private var chromeButtonSizeRaw = PlinxChromeButtonSizePreference.defaultValue.rawValue

    func body(content: Content) -> some View {
        let size = PlinxChromeButtonSizePreference(rawValue: chromeButtonSizeRaw) ?? .defaultValue
        content.environment(\.plinxChromeControlSideLength, size.sideLength)
    }
}

enum PlinxNavigationPreference {
    static let showSearchInMainNavigationStorageKey = "plinx.showSearchInMainNavigation"
    static let defaultShowSearchInMainNavigation = false
}

enum PlinxAnimationPreference {
    static let playfulAnimationsStorageKey = "plinx.playfulAnimationsEnabled"
    static let defaultPlayfulAnimationsEnabled = false
}

struct PlinxChromeButton: View {
    let systemImage: String
    let action: () -> Void

    @AppStorage(PlinxChromeButtonSizePreference.storageKey)
    private var chromeButtonSizeRaw = PlinxChromeButtonSizePreference.defaultValue.rawValue
    @AppStorage(PlinxAnimationPreference.playfulAnimationsStorageKey)
    private var playfulAnimationsEnabled = PlinxAnimationPreference.defaultPlayfulAnimationsEnabled

    @State private var isAnimatingTap = false

    private var sizePreference: PlinxChromeButtonSizePreference {
        PlinxChromeButtonSizePreference(rawValue: chromeButtonSizeRaw) ?? .medium
    }

    private var isBackButton: Bool {
        systemImage == "chevron.left"
    }

    private var usesPlayfulTapAnimation: Bool {
        playfulAnimationsEnabled && isBackButton
    }

    var body: some View {
        Button(action: handleTap) {
            PlinxChromeIconLabel(
                systemImage: systemImage,
                sizePreference: sizePreference,
                rotation: usesPlayfulTapAnimation && isAnimatingTap ? -16 : 0,
                offset: CGSize(
                    width: usesPlayfulTapAnimation && isAnimatingTap ? -7 : 0,
                    height: usesPlayfulTapAnimation && isAnimatingTap ? -2 : 0
                )
            )
        }
        .scaleEffect(usesPlayfulTapAnimation && isAnimatingTap ? 0.9 : 1.0)
        .offset(y: usesPlayfulTapAnimation && isAnimatingTap ? -3 : 0)
        .shadow(
            color: usesPlayfulTapAnimation && isAnimatingTap ? Color.accentColor.opacity(0.22) : .clear,
            radius: usesPlayfulTapAnimation && isAnimatingTap ? 16 : 0,
            y: usesPlayfulTapAnimation && isAnimatingTap ? 8 : 0
        )
        .animation(.easeOut(duration: 0.2), value: isAnimatingTap)
        #if os(tvOS)
        // The Plinx focus ring and fill, never the native white plate of `.plain` on Apple TV.
        .plinxTVFocusButton(style: .tvButton(cornerRadius: sizePreference.cornerRadius))
        #else
        .buttonStyle(.plain)
        #endif
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint(Text("accessibility.chromeButton.hint", tableName: "Plinx"))
    }

    private var accessibilityLabel: Text {
        let key: String
        switch systemImage {
        case "chevron.left":
            key = "common.actions.back"
        case "xmark":
            key = "common.actions.close"
        case "gearshape.fill":
            key = "tabs.settings"
        case "magnifyingglass":
            key = "tabs.search"
        case "tray.full":
            key = "youtarr.requests.title"
        case "rectangle.portrait.and.arrow.right":
            key = "common.actions.logOut"
        default:
            key = "accessibility.chromeButton.action"
        }
        return Text(LocalizedStringKey(key), tableName: "Plinx")
    }

    private func handleTap() {
        guard usesPlayfulTapAnimation else {
            action()
            return
        }

        guard !isAnimatingTap else { return }

        isAnimatingTap = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 180_000_000)
            action()
            isAnimatingTap = false
        }
    }
}

struct PlinxChromeIconLabel: View {
    let systemImage: String
    let sizePreference: PlinxChromeButtonSizePreference
    var rotation: Double = 0
    var offset: CGSize = .zero

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: sizePreference.iconFontSize, weight: .semibold))
            .foregroundStyle(Color.accentColor)
            .rotationEffect(.degrees(rotation))
            .offset(x: offset.width, y: offset.height)
            .frame(width: sizePreference.sideLength, height: sizePreference.sideLength)
            .plinxGlass(
                .chrome(),
                in: RoundedRectangle(cornerRadius: sizePreference.cornerRadius, style: .continuous)
            )
    }
}
