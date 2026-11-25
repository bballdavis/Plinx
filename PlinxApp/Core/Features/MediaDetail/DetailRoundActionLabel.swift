import SwiftUI
import PlinxUI

/// A secondary icon button: a 48 pt round of the Plinx secondary glass with the glyph in the accent, and a short
/// caption. The glyph fills and the caption turns full white when the state is on.
struct DetailRoundActionLabel: View {
    @Environment(\.isEnabled) private var isEnabled
    let title: LocalizedStringKey
    let systemImage: String
    let isActive: Bool
    let isLoading: Bool

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                PlinxButtonGlass(role: .secondary, shape: Circle())
                if isLoading {
                    ProgressView()
                } else {
                    Image(systemName: systemImage)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                }
            }
            .frame(width: 48, height: 48)

            Text(title)
                .font(.cardMetadata)
                .foregroundStyle(isActive ? .textPrimary : .textSecondary)
                .lineLimit(1)
        }
        .frame(minWidth: 56)
        .opacity(isEnabled ? 1 : 0.5)
        .contentShape(Rectangle())
    }
}
