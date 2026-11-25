import SwiftUI
import PlinxCore

// ─────────────────────────────────────────────────────────────────────────────
// LiquidGlassButton — The Plinx "Plink" Button
// ─────────────────────────────────────────────────────────────────────────────
//
// Every LiquidGlassButton triggers tactile and visual feedback:
//   1. Heavy haptic impact (UIImpactFeedbackGenerator)
//   2. Spring scale animation (press → shrink 0.92, release → bounce back)
//
// The button uses Liquid Glass styling: frosted material background,
// specular highlight, depth shadow, continuous-curve corners.
//
// ─────────────────────────────────────────────────────────────────────────────

/// A button styled with Liquid Glass that triggers haptic feedback.
///
/// Usage:
/// ```swift
/// LiquidGlassButton("Play") { startPlayback() }
/// LiquidGlassButton("Settings", style: .compact) { openSettings() }
/// LiquidGlassButton(
///     LocalizedStringResource("Unlock", table: "Plinx"),
///     treatment: .brand
/// ) { ... }
/// ```
public enum LiquidGlassButtonTreatment: Sendable {
    case glass
    case brand
}

public struct LiquidGlassButton: View {
    private let title: LocalizedStringResource
    private let icon: String?
    private let glassStyle: PlinxGlassVariant
    private let treatment: LiquidGlassButtonTreatment
    private let action: () -> Void
    private let haptics: HapticManaging

    @State private var isPressed = false

    public init(
        _ title: LocalizedStringResource,
        icon: String? = nil,
        style: PlinxGlassVariant = .standard,
        treatment: LiquidGlassButtonTreatment = .glass,
        haptics: HapticManaging = HapticManager(),
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.glassStyle = style
        self.treatment = treatment
        self.haptics = haptics
        self.action = action
    }

    public var body: some View {
        Button(action: {
            haptics.plink()
            action()
        }) {
            styledLabel
        }
        .buttonStyle(PlinkButtonStyle())
    }

    private var label: some View {
        HStack(spacing: 8) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .medium))
            }
            // The retired PlinxTheme button type (16 medium, rounded), kept until the parental gate moves to
            // PlinxButtonStyle(.brand).
            Text(title)
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .tracking(0.32)
                .lineSpacing(3.2)
        }
    }

    @ViewBuilder
    private var styledLabel: some View {
        switch treatment {
        case .glass:
            // White on dark glass: the shell-colored label of the retired theme was nearly unreadable here.
            label
                .foregroundStyle(.textPrimary)
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .plinxGlass(glassStyle)
        case .brand:
            label
                .foregroundStyle(PlinxBrand.shell)
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .background(brandSurface)
        }
    }

    private var brandSurface: some View {
        let shape = RoundedRectangle(
            cornerRadius: glassStyle.cornerRadius,
            style: .continuous
        )

        return shape
            .fill(PlinxBrand.gradient)
            .overlay(shape.fill(Color.white.opacity(0.08)))
            .overlay(
                shape.stroke(
                    Color.white.opacity(glassStyle.highlightOpacity),
                    lineWidth: 1
                )
            )
            .shadow(
                color: Color.white.opacity(glassStyle.highlightOpacity),
                radius: glassStyle.highlightBlur,
                x: glassStyle.highlightOffset.width,
                y: glassStyle.highlightOffset.height
            )
            .shadow(
                color: Color.black.opacity(glassStyle.shadowOpacity),
                radius: glassStyle.shadowBlur,
                x: glassStyle.shadowOffset.width,
                y: glassStyle.shadowOffset.height
            )
    }
}

// MARK: - PlinkButtonStyle

/// Custom button style that adds the spring-scale animation on press.
/// Separated from LiquidGlassButton so it can be reused on other elements.
public struct PlinkButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1.0)
            .opacity(configuration.isPressed ? 0.85 : 1.0)
            .animation(Motion.interactive, value: configuration.isPressed)
    }
}
