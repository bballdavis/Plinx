import SwiftUI
import PlinxUI

enum ProfilePickerMetrics {
    #if os(tvOS)
        static let dotSize: CGFloat = 26
        static let keySize: CGFloat = 96
    #elseif os(macOS)
        static let dotSize: CGFloat = 16
    #else
        static let dotSize: CGFloat = 16
        static let keySize: CGFloat = 76
    #endif
}

struct PINDotsView: View {
    let count: Int
    var length = 4

    var body: some View {
        let size = ProfilePickerMetrics.dotSize
        HStack(spacing: size) {
            ForEach(0 ..< length, id: \.self) { index in
                Circle()
                    .fill(index < count ? Color.textPrimary : Color.strokeSubtle)
                    .frame(width: size, height: size)
                    .scaleEffect(index < count ? 1 : 0.75)
            }
        }
        .animation(.spring(duration: 0.2), value: count)
    }
}

/// Horizontal shake; animate `trigger` by one to shake once.
struct ShakeEffect: GeometryEffect {
    var trigger: CGFloat

    var animatableData: CGFloat {
        get { trigger }
        set { trigger = newValue }
    }

    func effectValue(size _: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 12 * sin(trigger * .pi * 4), y: 0))
    }
}

extension View {
    func shake(_ count: Int) -> some View {
        modifier(ShakeEffect(trigger: CGFloat(count)))
            .animation(.linear(duration: 0.4), value: count)
    }
}

#if !os(macOS)
    /// Digit keypad drawn in the picker, so the PIN is typed without leaving the scene.
    struct ProfileKeypad: View {
        let canDelete: Bool
        let onDigit: (String) -> Void
        let onDelete: () -> Void

        #if os(tvOS)
            @FocusState private var focusedKey: String?
        #endif

        private let rows = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["", "0", "delete"]]

        var body: some View {
            let spacing = ProfilePickerMetrics.keySize * 0.3
            // A grid keeps the last row aligned: tvOS buttons are larger than their label, the empty key is not.
            Grid(horizontalSpacing: spacing, verticalSpacing: spacing) {
                ForEach(rows, id: \.self) { row in
                    GridRow {
                        ForEach(row, id: \.self) { key in
                            keyView(key)
                        }
                    }
                }
            }
            #if os(tvOS)
            .onAppear { focusedKey = "1" }
            #endif
        }

        @ViewBuilder
        private func keyView(_ key: String) -> some View {
            switch key {
            case "":
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
            case "delete":
                keyButton(key, action: onDelete) {
                    Image(systemName: "delete.left")
                }
                .disabled(!canDelete)
            default:
                keyButton(key, action: { onDigit(key) }) {
                    Text(key)
                }
            }
        }

        private func keyButton(
            _ key: String,
            action: @escaping () -> Void,
            @ViewBuilder label: () -> some View,
        ) -> some View {
            Button(action: action) {
                label()
                    .font(.system(size: ProfilePickerMetrics.keySize * 0.36, weight: .medium, design: .rounded))
                    .frame(width: ProfilePickerMetrics.keySize, height: ProfilePickerMetrics.keySize)
            }
            #if os(tvOS)
            .buttonBorderShape(.circle)
            .focused($focusedKey, equals: key)
            #else
            .buttonStyle(KeypadButtonStyle())
            #endif
        }
    }

    #if os(iOS)
        private struct KeypadButtonStyle: ButtonStyle {
            func makeBody(configuration: Configuration) -> some View {
                configuration.label
                    .foregroundStyle(.textPrimary)
                    .contentShape(Circle())
                    .plinxGlass(.control(.compact), in: Circle())
                    .scaleEffect(configuration.isPressed ? 0.92 : 1)
                    .animation(.spring(duration: 0.2), value: configuration.isPressed)
            }
        }
    #endif
#endif
