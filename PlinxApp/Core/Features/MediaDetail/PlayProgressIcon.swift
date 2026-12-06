import PlinxUI
import SwiftUI

/// Play glyph of the title page's primary Play button, ringed by the resume progress when there is some. The ring
/// follows the button's label, so it reads on the accent glass.
struct PlayProgressIcon: View {
    let progress: Double?
    private let lineWidth: CGFloat = 4
    #if os(tvOS)
        /// Apple TV: a ring that clears the glyph, beside the 28-point label.
        private let size: CGFloat = 40
        /// The triangle's weight sits left of its box; this centres it in the ring.
        private let glyphOpticalOffset: CGFloat = 2
    #else
        private let size: CGFloat = 30
    #endif

    var body: some View {
        ZStack {
            if let progress {
                Circle()
                    .stroke(.progressTrack, lineWidth: lineWidth)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        .textPrimary,
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round),
                    )
                    .rotationEffect(.degrees(-90))
            }

            #if os(tvOS)
                Image(systemName: "play.fill")
                    .font(.system(size: IconSize.control, weight: .bold))
                    .offset(x: glyphOpticalOffset)
            #else
                Image(systemName: "play.fill")
                    .font(.title3.weight(.semibold))
            #endif
        }
        .frame(width: size, height: size)
    }
}
