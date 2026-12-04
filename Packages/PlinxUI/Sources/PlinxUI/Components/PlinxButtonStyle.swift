import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// PlinxButtonStyle — the one button style of Plinx, in seven roles.
//
//   .primary              the one main action of a screen: accent glass
//   .secondary            supporting actions: lighter accent glass, accent label
//   .destructive          log out, delete, remove: secondary geometry in red
//   .brand                the parental gate's Unlock only: the brand gradient
//   .chip(isSelected:)    selectable options such as filters and seasons
//   .tile(isProminent:)   large tiles of the tabletop touch remote
//   .action(isActive:)    the equal-width actions under a title's Play button
//                         (Restart, Watched, Download, File Info), laid out by
//                         `PlinxActionRow` with a `PlinxActionLabel`
//
// On iPhone and iPad the glass roles press down with a spring and a haptic. On
// Apple TV they are opaque `surfaceSolid` plates focused by `plinxFocusSurface`;
// the native white focus plate is never shown. `.controlSize(.small)` gives the
// compact geometry for inline and icon buttons.
// ─────────────────────────────────────────────────────────────────────────────

public struct PlinxButtonStyle: ButtonStyle {
    public enum Role: Sendable, Equatable {
        case primary
        case secondary
        case destructive
        /// The parental gate's Unlock only.
        case brand
        case chip(isSelected: Bool)
        /// iPhone and iPad touch-remote tiles; `isProminent` takes the primary fill.
        case tile(isProminent: Bool)
        /// An action under a title's Play button: a rounded glass plate that fills the width `PlinxActionRow` gives
        /// it, with a `PlinxActionLabel`. `isActive` (watched, downloaded, a favorite) takes the primary glass and
        /// reads as selected.
        case action(isActive: Bool)
    }

    /// Whether a glass button stretches across its container or hugs its label.
    public enum Width: Sendable, Equatable {
        /// Stretches on iPhone and iPad; at least 420 points wide on Apple TV.
        case fill
        /// Hugs the label, which can still set its own width.
        case fit
    }

    public let role: Role
    public let width: Width
    public let minHeight: CGFloat?

    public init(_ role: Role = .primary, width: Width = .fill, minHeight: CGFloat? = nil) {
        self.role = role
        self.width = width
        self.minHeight = minHeight
    }

    public func makeBody(configuration: Configuration) -> some View {
        PlinxButtonStyleBody(style: self, configuration: configuration)
    }
}

public extension ButtonStyle where Self == PlinxButtonStyle {
    /// The Plinx button in the given role.
    static func plinx(
        _ role: PlinxButtonStyle.Role,
        width: PlinxButtonStyle.Width = .fill,
        minHeight: CGFloat? = nil
    ) -> PlinxButtonStyle {
        PlinxButtonStyle(role, width: width, minHeight: minHeight)
    }
}

/// Reads the environment and hands the resolved state to `PlinxButtonSurface`.
private struct PlinxButtonStyleBody: View {
    let style: PlinxButtonStyle
    let configuration: ButtonStyleConfiguration

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.controlSize) private var controlSize
    #if os(tvOS)
        @Environment(\.isFocused) private var isFocused
    #else
        private let isFocused = false
    #endif

    var body: some View {
        PlinxButtonSurface(
            role: style.role,
            width: style.width,
            minHeight: style.minHeight,
            isCompact: controlSize == .small || controlSize == .mini,
            isPressed: configuration.isPressed,
            isFocused: isFocused,
            isEnabled: isEnabled
        ) {
            configuration.label
        }
    }
}

/// The drawn button, with every state passed in so the snapshot tests can render each one.
struct PlinxButtonSurface<Label: View>: View {
    let role: PlinxButtonStyle.Role
    let width: PlinxButtonStyle.Width
    let minHeight: CGFloat?
    let isCompact: Bool
    let isPressed: Bool
    let isFocused: Bool
    let isEnabled: Bool
    @ViewBuilder let label: () -> Label

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        switch role {
        case .primary, .secondary, .destructive:
            glassButton
                .plinxButtonSemantic(semantic)
        case .brand:
            brandButton
                .plinxButtonSemantic("plinxBrand")
        case let .chip(isSelected):
            label()
                .plinxChip(isSelected: isSelected, isFocused: isFocused)
                .opacity(isPressed ? 0.7 : (isEnabled ? 1 : 0.5))
        case let .tile(isProminent):
            tile(isProminent: isProminent)
                .plinxButtonSemantic("plinxTile")
        case let .action(isActive):
            actionButton(isActive: isActive)
                .plinxButtonSemantic(isActive ? "plinxActionActive" : "plinxAction")
                .accessibilityAddTraits(isActive ? .isSelected : [])
        }
    }

    private var semantic: String {
        switch role {
        case .primary: "plinxPrimary"
        case .destructive: "plinxDestructive"
        default: "plinxSecondary"
        }
    }

    private var isPrimary: Bool { role == .primary }

    /// The role's color: the accent, or red for a destructive button.
    private var tint: Color {
        role == .destructive ? .destructive : .accentColor
    }

    private var cornerRadius: CGFloat {
        if isCompact { return Radius.compact }
        return isPrimary ? Radius.controlLarge : Radius.control
    }

    private var font: Font {
        if isCompact { return .subheadline.weight(.semibold) }
        return isPrimary ? .buttonLabel : .secondaryButtonLabel
    }

    // MARK: Glass roles

    @ViewBuilder
    private var glassButton: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        #if os(tvOS)
            label()
                .font(font)
                .foregroundStyle(role == .destructive ? Color.destructive : Color.textPrimary)
                .padding(.horizontal, isCompact ? 20 : 28)
                .frame(
                    minWidth: width == .fill && !isCompact ? 420 : nil,
                    minHeight: minHeight ?? (isCompact ? 56 : 72)
                )
                .background {
                    shape.fill(.surfaceSolid)
                    if isPrimary {
                        shape.fill(Color.accentColor.opacity(0.32))
                    }
                }
                .plinxFocusSurface(
                    isSelected: false,
                    isFocused: isFocused,
                    style: .tvButton(cornerRadius: cornerRadius)
                )
                .focusEffectDisabled()
                .opacity(isEnabled ? (isPressed ? 0.85 : 1) : 0.5)
        #else
            label()
                .font(font)
                .foregroundStyle(isPrimary ? Color.textPrimary : tint)
                .padding(.horizontal, isCompact ? 14 : 20)
                .frame(
                    maxWidth: width == .fill ? .infinity : nil,
                    minHeight: minHeight ?? (isCompact ? 44 : (isPrimary ? 64 : 52))
                )
                .background { PlinxButtonGlass(role: role, shape: shape, isPressed: isPressed) }
                .contentShape(shape)
                .opacity(isEnabled ? 1 : 0.6)
                .scaleEffect(isPressed && !reduceMotion ? 0.96 : 1)
                .animation(Motion.animation(Motion.press, reduceMotion: reduceMotion), value: isPressed)
                .sensoryFeedback(.impact(weight: .medium), trigger: isPressed) { _, pressed in pressed }
        #endif
    }

    // MARK: Action

    @ViewBuilder
    private func actionButton(isActive: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
        #if os(tvOS)
            label()
                .foregroundStyle(Color.textPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .frame(minHeight: minHeight ?? 104)
                .background {
                    shape.fill(.surfaceSolid)
                    if isActive {
                        shape.fill(Color.accentColor.opacity(0.32))
                    }
                }
                .plinxFocusSurface(
                    isSelected: false,
                    isFocused: isFocused,
                    style: .tvButton(cornerRadius: Radius.control)
                )
                .focusEffectDisabled()
                .opacity(isEnabled ? (isPressed ? 0.85 : 1) : 0.5)
        #else
            label()
                .foregroundStyle(Color.textPrimary)
                .padding(.horizontal, 6)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .frame(minHeight: minHeight ?? 64)
                .background {
                    PlinxButtonGlass(role: isActive ? .primary : .secondary, shape: shape, isPressed: isPressed)
                }
                .contentShape(shape)
                .opacity(isEnabled ? 1 : 0.6)
                .scaleEffect(isPressed && !reduceMotion ? 0.96 : 1)
                .animation(Motion.animation(Motion.press, reduceMotion: reduceMotion), value: isPressed)
                .sensoryFeedback(.impact(weight: .medium), trigger: isPressed) { _, pressed in pressed }
        #endif
    }

    // MARK: Brand

    @ViewBuilder
    private var brandButton: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.glass, style: .continuous)
        #if os(tvOS)
            label()
                .font(.buttonLabel)
                .foregroundStyle(Color.textPrimary)
                .padding(.horizontal, 28)
                .frame(minWidth: width == .fill ? 420 : nil, minHeight: minHeight ?? 72)
                .background {
                    shape.fill(PlinxBrand.shell)
                    shape.stroke(PlinxBrand.gradient, lineWidth: 2)
                }
                .plinxFocusSurface(isSelected: false, isFocused: isFocused)
                .focusEffectDisabled()
        #else
            let glass = PlinxGlassVariant.standard
            label()
                .font(.secondaryButtonLabel)
                .foregroundStyle(PlinxBrand.shell)
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .frame(maxWidth: width == .fill ? .infinity : nil, minHeight: minHeight)
                .background {
                    shape
                        .fill(PlinxBrand.gradient)
                        .overlay(shape.fill(Color.white.opacity(0.08)))
                        .overlay(shape.stroke(Color.white.opacity(glass.highlightOpacity), lineWidth: 1))
                        .shadow(
                            color: Color.white.opacity(glass.highlightOpacity),
                            radius: glass.highlightBlur,
                            x: glass.highlightOffset.width,
                            y: glass.highlightOffset.height
                        )
                        .shadow(
                            color: Color.black.opacity(glass.shadowOpacity),
                            radius: glass.shadowBlur,
                            x: glass.shadowOffset.width,
                            y: glass.shadowOffset.height
                        )
                }
                .contentShape(shape)
                .opacity(isEnabled ? 1 : 0.6)
                .scaleEffect(isPressed && !reduceMotion ? 0.92 : 1)
                .opacity(isPressed ? 0.85 : 1)
                .animation(Motion.animation(Motion.interactive, reduceMotion: reduceMotion), value: isPressed)
                .sensoryFeedback(.impact(weight: .heavy), trigger: isPressed) { _, pressed in pressed }
        #endif
    }

    // MARK: Tile

    @ViewBuilder
    private func tile(isProminent: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.row, style: .continuous)
        label()
            .foregroundStyle(isEnabled ? Color.textPrimary : Color.textTertiary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                if isProminent {
                    PlinxButtonGlass(role: .primary, shape: shape, isPressed: isPressed)
                } else {
                    shape.fill(isPressed ? Color.strokeSubtle : Color.surfaceRaised)
                }
            }
            .contentShape(shape)
            .opacity(isEnabled || !isProminent ? 1 : 0.6)
            .scaleEffect(isPressed && !reduceMotion ? 0.96 : 1)
            .animation(Motion.animation(Motion.press, reduceMotion: reduceMotion), value: isPressed)
        #if os(iOS)
            .sensoryFeedback(.selection, trigger: isPressed) { _, pressed in pressed }
        #endif
    }
}

/// The accent glass of the touch-screen primary, secondary and destructive buttons, also used for round icon
/// actions: ultra-thin material with a tinted fill, a tinted outline, an inner highlight and a soft glow that
/// tightens while pressed.
public struct PlinxButtonGlass<S: Shape>: View {
    public let role: PlinxButtonStyle.Role
    public let shape: S
    public let isPressed: Bool

    public init(role: PlinxButtonStyle.Role, shape: S, isPressed: Bool = false) {
        self.role = role
        self.shape = shape
        self.isPressed = isPressed
    }

    private var isPrimary: Bool { role == .primary }

    private var tint: Color {
        role == .destructive ? .destructive : .accentColor
    }

    public var body: some View {
        shape
            .fill(.ultraThinMaterial)
            .overlay { shape.fill(tint.opacity(isPrimary ? 0.30 : 0.18)) }
            .overlay {
                shape.stroke(tint.opacity(isPressed ? 0.95 : 0.68), lineWidth: isPressed ? 2 : 1.5)
            }
            .overlay {
                // Inner highlight keeps the glass edge crisp on bright accents.
                shape
                    .plinxInset(by: 1.5)
                    .stroke(Color.white.opacity(0.14), lineWidth: 1)
            }
            .shadow(
                color: tint.opacity(isPressed ? 0.10 : (isPrimary ? 0.26 : 0.18)),
                radius: isPressed ? 3 : (isPrimary ? 14 : 8),
                y: isPressed ? 2 : 5
            )
    }
}

private extension Shape {
    func plinxInset(by amount: CGFloat) -> some Shape {
        PlinxInsetShape(base: self, amount: amount)
    }
}

private struct PlinxInsetShape<Base: Shape>: Shape {
    let base: Base
    let amount: CGFloat

    func path(in rect: CGRect) -> Path {
        base.path(in: rect.insetBy(dx: amount, dy: amount))
    }
}

// MARK: - Chips

public extension View {
    /// The capsule of a selectable option, such as a filter or a season. A selected chip takes the accent fill, an
    /// accent outline and a checkmark, so selection never rests on color alone; Apple TV adds the focus surface.
    func plinxChip(isSelected: Bool, isFocused: Bool = false) -> some View {
        modifier(PlinxChipModifier(isSelected: isSelected, isFocused: isFocused))
    }
}

private struct PlinxChipModifier: ViewModifier {
    let isSelected: Bool
    let isFocused: Bool

    func body(content: Content) -> some View {
        HStack(spacing: 6) {
            if isSelected {
                Image(systemName: "checkmark")
                    .font(.badge)
            }
            content
        }
        .font(.facts.weight(.semibold))
        .lineLimit(1)
        .foregroundStyle(Color.textPrimary)
        .padding(.horizontal, horizontalPadding)
        .padding(.vertical, verticalPadding)
        .background(
            Capsule().fill(isSelected ? Color.accentColor.opacity(0.30) : Color.surfaceRaised)
        )
        .overlay(
            Capsule().strokeBorder(Color.accentColor.opacity(isSelected ? 0.68 : 0), lineWidth: 1.5)
        )
        .contentShape(Capsule())
        #if os(tvOS)
            .plinxFocusSurface(
                isSelected: false,
                isFocused: isFocused,
                style: .tvButton(cornerRadius: 100)
            )
            .focusEffectDisabled()
        #endif
            .animation(Motion.crossfade, value: isSelected)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .plinxButtonSemantic(isSelected ? "plinxChipSelected" : "plinxChip")
    }

    private var horizontalPadding: CGFloat {
        #if os(tvOS)
            22
        #else
            14
        #endif
    }

    private var verticalPadding: CGFloat {
        #if os(tvOS)
            10
        #else
            8
        #endif
    }
}

// MARK: - Press

/// The Plinx press for buttons that draw their own label, such as media cards: a squeeze with the interactive
/// spring, and a dim. Under Reduce Motion it only dims: like the `PlinxButtonStyle` roles, it never moves then.
public struct PlinkButtonStyle: ButtonStyle {
    public init() {}

    /// The scale of a button in this style: squeezed while pressed, unless Reduce Motion is on.
    public nonisolated static func scale(isPressed: Bool, reduceMotion: Bool) -> CGFloat {
        isPressed && !reduceMotion ? 0.92 : 1
    }

    public func makeBody(configuration: Configuration) -> some View {
        PlinkButtonBody(configuration: configuration)
    }

    private struct PlinkButtonBody: View {
        let configuration: Configuration

        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            configuration.label
                .scaleEffect(PlinkButtonStyle.scale(isPressed: configuration.isPressed, reduceMotion: reduceMotion))
                .opacity(configuration.isPressed ? 0.85 : 1.0)
                .animation(
                    Motion.animation(Motion.interactive, reduceMotion: reduceMotion),
                    value: configuration.isPressed
                )
        }
    }
}

// MARK: - Focus surface

/// The Plinx press plus the Plinx focus surface, for buttons that draw their own body (profile cards, PIN keys,
/// player controls, title actions). Focus is read inside the style body, where tvOS sets `isFocused` for the
/// button; a modifier outside the button never sees it. The surface only adds a fill, ring, glow and scale, so the
/// label keeps its layout size and position. Pair with `.focusEffectDisabled()` so the native plate stays off.
public struct PlinxFocusSurfaceButtonStyle: ButtonStyle {
    public let isSelected: Bool
    public let style: PlinxFocusSurfaceStyle

    public init(isSelected: Bool = false, style: PlinxFocusSurfaceStyle = .calmPremium) {
        self.isSelected = isSelected
        self.style = style
    }

    public func makeBody(configuration: Configuration) -> some View {
        PlinxFocusSurfaceButtonBody(configuration: configuration, isSelected: isSelected, style: style)
    }

    private struct PlinxFocusSurfaceButtonBody: View {
        let configuration: Configuration
        let isSelected: Bool
        let style: PlinxFocusSurfaceStyle

        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        #if os(tvOS)
            @Environment(\.isFocused) private var isFocused
        #else
            private let isFocused = false
        #endif

        var body: some View {
            configuration.label
                .scaleEffect(PlinkButtonStyle.scale(isPressed: configuration.isPressed, reduceMotion: reduceMotion))
                .opacity(configuration.isPressed ? 0.85 : 1.0)
                .animation(
                    Motion.animation(Motion.interactive, reduceMotion: reduceMotion),
                    value: configuration.isPressed
                )
                .plinxFocusSurface(isSelected: isSelected, isFocused: isFocused, style: style)
        }
    }
}

// MARK: - Design semantics

public extension View {
    /// Exposes a design role to UI tests as this element's accessibility value. Debug builds only, so VoiceOver
    /// never reads it in a shipped app; UI tests run in Debug. Apply it where an accessibility value would go: on a
    /// button, text, image or a view already made one element.
    func plinxDesignSemantic(_ value: String) -> some View {
        #if DEBUG
            accessibilityValue(Text(verbatim: value))
        #else
            self
        #endif
    }
}

private extension View {
    /// A button style's semantic: the label becomes one element first, so a label of several views carries the
    /// value once. Debug builds only, like `plinxDesignSemantic(_:)`.
    func plinxButtonSemantic(_ value: String) -> some View {
        #if DEBUG
            accessibilityElement(children: .combine)
                .plinxDesignSemantic(value)
        #else
            self
        #endif
    }
}
