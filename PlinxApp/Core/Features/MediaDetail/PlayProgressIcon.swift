import PlinxUI
import SwiftUI

/// Play glyph of the title page's primary Play button, ringed by the resume progress when there is some. The ring
/// follows the button's label, so it reads on the accent glass.
struct PlayProgressIcon: View {
    let progress: Double?
    private let lineWidth: CGFloat = 4
    private let size: CGFloat = 30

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

            Image(systemName: "play.fill")
                .font(.title3.weight(.semibold))
        }
        .frame(width: size, height: size)
    }
}
