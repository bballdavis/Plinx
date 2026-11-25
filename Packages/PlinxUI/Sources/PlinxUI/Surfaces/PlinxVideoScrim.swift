import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// PlinxVideoScrim — the dark gradients drawn straight on playing video, with no
// glass, so the text and controls laid over it stay legible on bright frames.
//
//   controlsTop / controlsBottom   behind the player header and the transport
//                                  controls (the frozen chrome's values)
//   panel                          behind the info panel rising from the bottom
//   pauseDim + pauseCorner         the pause screen: an even dim of the frame
//                                  and a corner gradient behind its details
//
// A prompt or modal over video dims with the flat `overlayScrim` color instead.
// ─────────────────────────────────────────────────────────────────────────────

/// The opacities of the video scrims, shared by the gradients and their tests.
public enum PlinxVideoScrimMetrics {
    public static let controlsTopOpacity: Double = 0.55
    public static let controlsBottomOpacity: Double = 0.7

    /// The info panel's scrim reaches `panelOpacity` a quarter of the way down and `panelEndOpacity` at the bottom.
    public static let panelOpacity: Double = 0.75
    public static let panelEndOpacity: Double = 0.9

    public static let pauseDimOpacity: Double = 0.35
    /// The pause screen's corner gradient fades from `pauseCornerOpacity` at the bottom leading corner through
    /// `pauseCornerMidOpacity` to clear.
    public static let pauseCornerOpacity: Double = 0.85
    public static let pauseCornerMidOpacity: Double = 0.5
}

public enum PlinxVideoScrim {
    /// The top of the video, behind the player header.
    public static var controlsTop: LinearGradient {
        LinearGradient(
            colors: [.black.opacity(PlinxVideoScrimMetrics.controlsTopOpacity), .clear],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    /// The bottom of the video, behind the transport controls and the timeline.
    public static var controlsBottom: LinearGradient {
        LinearGradient(
            colors: [.clear, .black.opacity(PlinxVideoScrimMetrics.controlsBottomOpacity)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    /// Behind a panel rising from the bottom of the video, such as the player's info panel.
    public static var panel: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0),
                .init(color: .black.opacity(PlinxVideoScrimMetrics.panelOpacity), location: 0.25),
                .init(color: .black.opacity(PlinxVideoScrimMetrics.panelEndOpacity), location: 1),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    /// The even dim of the whole frame while the pause screen shows.
    public static var pauseDim: Color {
        .black.opacity(PlinxVideoScrimMetrics.pauseDimOpacity)
    }

    /// The pause screen's gradient from the bottom leading corner, behind its details.
    public static var pauseCorner: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: .black.opacity(PlinxVideoScrimMetrics.pauseCornerOpacity), location: 0),
                .init(color: .black.opacity(PlinxVideoScrimMetrics.pauseCornerMidOpacity), location: 0.45),
                .init(color: .clear, location: 0.85),
            ],
            startPoint: .bottomLeading,
            endPoint: .topTrailing
        )
    }
}
