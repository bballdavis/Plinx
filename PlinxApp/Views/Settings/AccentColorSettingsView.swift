import SwiftUI
import PlinxUI

// ─────────────────────────────────────────────────────────────────────────────
// AccentColorSettingsView
//
// Lets the user pick one of 8 preset accent colors.  The choice is stored in
// AppStorage under "plinx.accentColorName" and propagated as a root .tint()
// in PlinxApp, making the change immediate and app-wide.
// ─────────────────────────────────────────────────────────────────────────────

struct AppearanceSettingsView: View {
    @AppStorage("plinx.chromeButtonSize") private var chromeButtonSizeRaw = PlinxChromeButtonSizePreference.defaultValue.rawValue
    @AppStorage(PlinxAnimationPreference.playfulAnimationsStorageKey)
    private var playfulAnimationsEnabled = PlinxAnimationPreference.defaultPlayfulAnimationsEnabled
    @AppStorage(LibraryCardLayoutPolicy.hotReloadLibraryArtworkStorageKey)
    private var hotReloadLibraryArtwork = false
    @AppStorage(LibraryCardLayoutPolicy.bannerArtworkCountStorageKey)
    private var storedBannerArtworkCount = 0

    private var chromeButtonSize: PlinxChromeButtonSizePreference {
        PlinxChromeButtonSizePreference(rawValue: chromeButtonSizeRaw) ?? .medium
    }

    private var bannerArtworkMaximum: Int {
        LibraryCardLayoutPolicy.maximumBannerArtworkDisplayCount(userInterfaceIdiom: UIDevice.current.userInterfaceIdiom)
    }

    private var bannerArtworkCount: Int {
        LibraryCardLayoutPolicy.resolvedBannerArtworkDisplayCount(
            storedCount: storedBannerArtworkCount,
            userInterfaceIdiom: UIDevice.current.userInterfaceIdiom
        )
    }

    private var sliderBinding: Binding<Double> {
        Binding(
            get: { chromeButtonSize.sliderIndex },
            set: { chromeButtonSizeRaw = PlinxChromeButtonSizePreference.from(sliderIndex: $0).rawValue }
        )
    }

    private var bannerArtworkCountBinding: Binding<Double> {
        Binding(
            get: { Double(bannerArtworkCount) },
            set: {
                storedBannerArtworkCount = LibraryCardLayoutPolicy.resolvedBannerArtworkDisplayCount(
                    storedCount: Int($0.rounded()),
                    userInterfaceIdiom: UIDevice.current.userInterfaceIdiom
                )
            }
        )
    }

    var body: some View {
        PlinxSettingsPage(section: .appearance) {
            Section {
                PlinxSettingsLink(
                    Text("settings.accent.title", tableName: "Plinx"),
                    systemImage: "paintpalette.fill",
                    identifier: "settings.accentColor"
                ) {
                    AccentColorSettingsView()
                }
            } footer: {
                Text("settings.appearance.description", tableName: "Plinx")
            }

            Section {
                stepperRow(
                    title: Text("settings.appearance.buttons.title", tableName: "Plinx"),
                    value: Text(chromeButtonSize.localizedLabel),
                    focusID: "settings.appearance.buttonSize",
                    decrease: {
                        let next = max(chromeButtonSize.sliderIndex - 1, 0)
                        chromeButtonSizeRaw = PlinxChromeButtonSizePreference.from(sliderIndex: next).rawValue
                    },
                    increase: {
                        let next = min(chromeButtonSize.sliderIndex + 1, 2)
                        chromeButtonSizeRaw = PlinxChromeButtonSizePreference.from(sliderIndex: next).rawValue
                    },
                    slider: { steppedSlider(sliderBinding, in: 0 ... 2) },
                    scale: {
                        HStack {
                            Text("settings.appearance.buttons.small", tableName: "Plinx")
                            Spacer()
                            Text("settings.appearance.buttons.medium", tableName: "Plinx")
                            Spacer()
                            Text("settings.appearance.buttons.large", tableName: "Plinx")
                        }
                    }
                )
            } footer: {
                Text("settings.appearance.buttons.description", tableName: "Plinx")
            }

            Section {
                PlinxSettingsToggle(
                    Text("settings.appearance.banners.refresh", tableName: "Plinx"),
                    systemImage: "photo.stack",
                    isOn: $hotReloadLibraryArtwork,
                    identifier: "settings.appearance.refreshBanners"
                )

                stepperRow(
                    title: Text("settings.appearance.banners.thumbnails", tableName: "Plinx"),
                    value: Text(verbatim: "\(bannerArtworkCount)").monospacedDigit(),
                    focusID: "settings.appearance.bannerCount",
                    decrease: { storedBannerArtworkCount = max(bannerArtworkCount - 1, 1) },
                    increase: { storedBannerArtworkCount = min(bannerArtworkCount + 1, bannerArtworkMaximum) },
                    slider: { steppedSlider(bannerArtworkCountBinding, in: 1 ... Double(bannerArtworkMaximum)) },
                    scale: {
                        HStack {
                            Text(verbatim: "1")
                            Spacer()
                            Text(verbatim: "\(bannerArtworkMaximum)")
                        }
                    }
                )
            } header: {
                Text("settings.appearance.banners.section", tableName: "Plinx")
            } footer: {
                Text("settings.appearance.banners.description", tableName: "Plinx")
            }

            Section {
                PlinxSettingsToggle(
                    Text("settings.appearance.animations.title", tableName: "Plinx"),
                    systemImage: "sparkles",
                    isOn: $playfulAnimationsEnabled,
                    identifier: "settings.appearance.animations"
                )
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text("settings.appearance.animations.description", tableName: "Plinx")
                    Text(.everyProfile)
                }
            }
        }
    }

    /// A whole-step slider on iPhone and iPad; Apple TV has no slider.
    @ViewBuilder
    private func steppedSlider(_ value: Binding<Double>, in range: ClosedRange<Double>) -> some View {
        #if !os(tvOS)
        Slider(value: value, in: range, step: 1)
        #endif
    }

    /// A value adjusted in steps: a slider with its scale on iPhone and iPad,
    /// minus and plus on Apple TV.
    @ViewBuilder
    private func stepperRow(
        title: Text,
        value: Text,
        focusID: String,
        decrease: @escaping () -> Void,
        increase: @escaping () -> Void,
        @ViewBuilder slider: () -> some View,
        @ViewBuilder scale: () -> some View
    ) -> some View {
        #if os(tvOS)
        HStack(spacing: PlinxSettingsMetrics.rowSpacing) {
            PlinxSettingsRowLabel(title, value: value)
            Button(action: decrease) {
                Image(systemName: "minus")
            }
            .buttonStyle(PlinxSettingsActionButtonStyle())
            .focusEffectDisabled()
            .accessibilityLabel(Text("settings.actions.decrease", tableName: "Plinx"))
            .accessibilityIdentifier("\(focusID).decrease")
            .plinxSettingsFocus("\(focusID).decrease")

            Button(action: increase) {
                Image(systemName: "plus")
            }
            .buttonStyle(PlinxSettingsActionButtonStyle())
            .focusEffectDisabled()
            .accessibilityLabel(Text("settings.actions.increase", tableName: "Plinx"))
            .accessibilityIdentifier("\(focusID).increase")
            .plinxSettingsFocus("\(focusID).increase", exitsLeft: false)
        }
        .plinxSettingsControlRow()
        #else
        VStack(alignment: .leading, spacing: PlinxSettingsMetrics.rowSpacing) {
            PlinxSettingsRowLabel(title, value: value)
            slider()
                .tint(.accentColor)
                .accessibilityIdentifier(focusID)
            scale()
                .font(.cardMetadata)
                .foregroundStyle(.textSecondary)
        }
        .padding(.vertical, 4)
        #endif
    }
}

struct AccentColorSettingsView: View {
    @AppStorage("plinx.accentColorName") private var accentColorName = PlinxAccentColor.green.rawValue

    private var columns: [GridItem] {
        #if os(tvOS)
        [GridItem(.adaptive(minimum: 120), spacing: 24)]
        #else
        [GridItem(.adaptive(minimum: 72), spacing: 16)]
        #endif
    }

    var body: some View {
        PlinxSettingsPage(
            Text("settings.accent.title", tableName: "Plinx"),
            identifier: "settings.accentColor.screen"
        ) {
            Section {
                LazyVGrid(columns: columns, spacing: PlinxSettingsMetrics.rowSpacing) {
                    ForEach(PlinxAccentColor.allCases) { option in
                        colorSwatch(option)
                    }
                }
                .padding(.vertical, 8)
            } footer: {
                Text("settings.accent.description", tableName: "Plinx")
            }
        }
    }

    private func colorSwatch(_ option: PlinxAccentColor) -> some View {
        let isSelected = accentColorName == option.rawValue
        return Button {
            accentColorName = option.rawValue
        } label: {
            TvAccentColorSwatch(option: option, isSelected: isSelected)
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .accessibilityLabel(Text(option.label))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("settings.accentColor.\(option.rawValue)")
        .plinxSettingsFocus("settings.accentColor.\(option.rawValue)", isDefault: isSelected, exitsLeft: false)
    }
}

#if os(tvOS)
private struct TvAccentColorSwatch: View {
    let option: PlinxAccentColor
    let isSelected: Bool

    @Environment(\.isFocused) private var isFocused

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(option.color)
                    .frame(width: 48, height: 48)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.badge)
                        .foregroundStyle(.textPrimary)
                }
            }

            Text(option.label)
                .font(.cardMetadata)
                .foregroundStyle(isSelected ? option.color : Color.textSecondary)
        }
        .padding(12)
        .plinxFocusSurface(
            isSelected: isSelected,
            isFocused: isFocused,
            style: .tvSettings(cornerRadius: Radius.row)
        )
    }
}
#else
private struct TvAccentColorSwatch: View {
    let option: PlinxAccentColor
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(option.color)
                    .frame(width: 48, height: 48)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.badge)
                        .foregroundStyle(.textPrimary)
                }
            }
            .overlay(
                Circle()
                    .stroke(
                        isSelected ? option.color : Color.strokeSubtle,
                        lineWidth: isSelected ? 3 : 1
                    )
                    .padding(-4)
            )

            Text(option.label)
                .font(.cardMetadata)
                .foregroundStyle(isSelected ? option.color : Color.textSecondary)
        }
    }
}
#endif
