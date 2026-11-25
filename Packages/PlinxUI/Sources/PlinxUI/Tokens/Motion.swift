import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// Motion — the animation roles of the Plinx app. Durations are unchanged from
// the former Core/Views/Theme/Motion.swift.
// ─────────────────────────────────────────────────────────────────────────────

public enum Motion {
    public static let focus: Animation = .easeOut(duration: 0.12)
    public static let focusScale: Animation = .spring(response: 0.35, dampingFraction: 0.85)
    /// Outgoing content fades rather than slides.
    public static let crossfade: Animation = .easeInOut(duration: 0.2)
    public static let hero: Animation = .easeInOut(duration: 0.24)
    /// Slow enough that a backdrop changing on its own does not catch the eye like a transition would.
    public static let ambient: Animation = .easeInOut(duration: 1.2)
    /// Player controls fading in and out over the video.
    public static let controls: Animation = .easeInOut(duration: 0.35)
    /// Panels and bars sliding over the video, such as the player info panel or the tvOS player settings.
    public static let panel: Animation = .smooth(duration: 0.3)
    public static let heroFocusDelay: Duration = .milliseconds(150)
    /// The home hero moving between its showcase and the rows below it: a larger move than `hero`.
    public static let showcase: Animation = .smooth(duration: 0.45)

    private static let fades: [Animation] = [crossfade, hero, ambient, controls]

    /// Fades survive Reduce Motion; every other movement is dropped.
    public static func animation(_ animation: Animation, reduceMotion: Bool) -> Animation? {
        guard reduceMotion else { return animation }
        return fades.contains(animation) ? animation : nil
    }
}
