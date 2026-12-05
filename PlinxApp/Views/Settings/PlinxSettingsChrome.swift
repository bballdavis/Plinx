import SwiftUI
import PlinxUI

/// Shared visual surface of parent-only Settings pages.
///
/// iPhone and iPad keep their navigation bars and grouped lists. On Apple TV
/// the split layout (Platform/tvOS/Settings) owns navigation, the breadcrumb
/// and Menu; this modifier only supplies the ambient surface and the Plinx row
/// styles, for pages and modals shown outside the split.
struct PlinxSettingsChrome: ViewModifier {
    func body(content: Content) -> some View {
        #if os(tvOS)
        content
            .background(PlinxAmbientBackground(intensity: .restrained))
            .tint(.accentColor)
            .buttonStyle(PlinxSettingsListButtonStyle())
            .toggleStyle(PlinxSettingsToggleStyle())
        #else
        content
            .scrollContentBackground(.hidden)
            .background(PlinxAmbientBackground(intensity: .restrained))
        #endif
    }
}

extension View {
    /// Applies parent-only Settings chrome.
    func plinxSettingsChrome() -> some View {
        modifier(PlinxSettingsChrome())
    }
}

#if os(tvOS)
struct PlinxSettingsActionButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PlinxSettingsActionButtonBody(configuration: configuration)
    }
}

/// Default row treatment for tvOS Settings destinations. Native tvOS List and
/// Form controls otherwise introduce a bright white focus plate that conflicts
/// with the accent ring used by the Settings root and rating chooser.
struct PlinxSettingsListButtonStyle: ButtonStyle {
    var isSelected = false
    var cornerRadius: CGFloat = Radius.row

    /// The label of a disabled row, over the same plate.
    static let disabledLabelOpacity = 0.5

    func makeBody(configuration: Configuration) -> some View {
        PlinxSettingsListButtonBody(
            configuration: configuration,
            isSelected: isSelected,
            cornerRadius: cornerRadius
        )
    }
}

private struct PlinxSettingsListButtonBody: View {
    let configuration: PlinxSettingsListButtonStyle.Configuration
    let isSelected: Bool
    let cornerRadius: CGFloat

    @Environment(\.isFocused) private var isFocused
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            // A disabled row (an action with nothing to act on, Empty Trash without a PIN) reads as unavailable.
            .opacity(isEnabled ? 1 : PlinxSettingsListButtonStyle.disabledLabelOpacity)
            .modifier(PlinxSettingsRowPlate(cornerRadius: cornerRadius))
            .plinxFocusSurface(
                isSelected: isSelected,
                isFocused: isFocused,
                style: .tvSettings(cornerRadius: cornerRadius)
            )
            .focusEffectDisabled()
            .listRowBackground(Color.clear)
            .opacity(configuration.isPressed ? 0.82 : 1)
    }
}

/// The plate every Apple TV Settings row stands on: `surfaceSubtle` in a rounded rectangle, at least `minHeight`
/// tall, with its content `horizontalPadding` in from the plate's edges. A button row draws it in
/// `PlinxSettingsListButtonStyle`; a row whose own controls take focus, such as a stepper's minus and plus, draws it
/// with `plinxSettingsControlRow()`, so both kinds share one surface, height and edge.
struct PlinxSettingsRowPlate: ViewModifier {
    static let minHeight: CGFloat = 76
    static let horizontalPadding: CGFloat = 22

    var cornerRadius: CGFloat = Radius.row

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, Self.horizontalPadding)
            .frame(maxWidth: .infinity, minHeight: Self.minHeight, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Color.surfaceSubtle)
            )
    }
}

struct PlinxSettingsToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: 18) {
                configuration.label
                Spacer(minLength: 18)
                Image(systemName: configuration.isOn ? "checkmark.circle.fill" : "circle")
                    // The glyph matches the primary button label: 28 bold.
                    .font(.buttonLabel)
                    .foregroundStyle(configuration.isOn ? Color.accentColor : Color.textTertiary)
            }
        }
        .buttonStyle(PlinxSettingsListButtonStyle(isSelected: configuration.isOn))
        .focusEffectDisabled()
        .accessibilityValue(
            Text(configuration.isOn ? "common.status.on" : "common.status.off", tableName: "Plinx")
        )
    }
}

extension View {
    func plinxSettingsListButton(isSelected: Bool = false, cornerRadius: CGFloat = Radius.row) -> some View {
        buttonStyle(
            PlinxSettingsListButtonStyle(
                isSelected: isSelected,
                cornerRadius: cornerRadius
            )
        )
        .focusEffectDisabled()
    }

    /// Keeps a tvOS Settings control to one Plinx-owned rounded surface rather
    /// than layering it over the native Form row plate.
    func plinxSettingsSingleSurfaceRow() -> some View {
        listRowBackground(Color.clear)
    }

    /// Supplies the one visible surface for the transparent native keyboard
    /// host used by tvOS Settings text entry.
    func plinxSettingsTextEntry() -> some View {
        focusEffectDisabled()
            .listRowBackground(Color.clear)
    }
}

private struct PlinxSettingsActionButtonBody: View {
    let configuration: PlinxSettingsActionButtonStyle.Configuration
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        configuration.label
            .font(.secondaryButtonLabel)
            .foregroundStyle(.textPrimary)
            .padding(.horizontal, 16)
            .frame(minHeight: 58)
            .background(
                RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                    .fill(Color.surfaceSubtle)
            )
            .plinxFocusSurface(
                isSelected: false,
                isFocused: isFocused,
                style: .tvSettings(cornerRadius: Radius.control)
            )
            .opacity(configuration.isPressed ? 0.82 : 1)
    }
}
#endif
