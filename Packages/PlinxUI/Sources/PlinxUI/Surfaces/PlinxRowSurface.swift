import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// PlinxRowSurface — the plate of a selectable row in an Apple TV list, such as
// the player's Settings, track and subtitle panels: an opaque `surfaceSolid`
// row with a `strokeSubtle` hairline. A selected row takes a light accent fill
// and an accent outline, so the choice shows without focus. Focus is drawn on
// top by `plinxFocusSurface` with `PlinxFocusSurfaceStyle.tvSettings`; the
// native white focus plate is never shown.
// ─────────────────────────────────────────────────────────────────────────────

/// The values of the row surface, shared by the modifier and its tests.
public enum PlinxRowSurfaceMetrics {
    public static let selectedFillOpacity: Double = 0.14
    public static let selectedStrokeOpacity: Double = 0.5
    public static let selectedStrokeWidth: CGFloat = 1.5
    public static let strokeWidth: CGFloat = 1
}

public extension View {
    /// Draws the row plate behind the view, in a continuous rounded rectangle of `cornerRadius`.
    func plinxRowSurface(isSelected: Bool, cornerRadius: CGFloat = Radius.row) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return background {
            if isSelected {
                shape.fill(Color.accentColor.opacity(PlinxRowSurfaceMetrics.selectedFillOpacity))
            } else {
                shape.fill(.surfaceSolid)
            }
        }
        .overlay {
            if isSelected {
                shape.stroke(
                    Color.accentColor.opacity(PlinxRowSurfaceMetrics.selectedStrokeOpacity),
                    lineWidth: PlinxRowSurfaceMetrics.selectedStrokeWidth
                )
            } else {
                shape.stroke(.strokeSubtle, lineWidth: PlinxRowSurfaceMetrics.strokeWidth)
            }
        }
    }
}
