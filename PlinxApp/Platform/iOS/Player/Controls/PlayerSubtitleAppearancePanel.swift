import SwiftUI
import PlinxUI

/// Compares the availability only, so that the playback position refreshing the player does not rebuild open pickers.
struct PlayerSubtitleAppearancePanel: View, Equatable {
    static let sideWidth: CGFloat = 340
    static let bottomHeight: CGFloat = 340

    let availability: SubtitleAppearanceAvailability
    let onClose: () -> Void

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.availability == rhs.availability
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("player.settings.subtitles.appearance")
                    .font(.rowTitle)
                    .foregroundStyle(.textPrimary)
                Spacer()
                Button("common.actions.done", action: onClose)
                    .buttonStyle(.plinx(.primary, width: .fit))
                    .controlSize(.small)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)

            List {
                SubtitleAppearanceSections(availability: availability, showsDescriptions: false)
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
        }
        .plinxGlass(.video, in: RoundedRectangle(cornerRadius: Radius.overlay, style: .continuous))
        .environment(\.colorScheme, .dark)
    }
}
