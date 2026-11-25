import SwiftUI
import PlinxUI

/// Darkens the top and bottom of the video behind the player controls so they stay readable.
struct PlayerControlsBackground: View {
    var body: some View {
        VStack(spacing: 0) {
            PlinxVideoScrim.controlsTop
                .frame(height: Self.topHeight)

            Spacer()

            PlinxVideoScrim.controlsBottom
                .frame(height: Self.bottomHeight)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private static var topHeight: CGFloat {
        #if os(tvOS)
            200
        #elseif os(macOS)
            160
        #else
            180
        #endif
    }

    private static var bottomHeight: CGFloat {
        #if os(tvOS)
            280
        #elseif os(macOS)
            240
        #else
            260
        #endif
    }
}
