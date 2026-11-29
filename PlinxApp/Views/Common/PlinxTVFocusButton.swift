#if os(tvOS)
import SwiftUI
import PlinxUI

extension View {
    /// One app-owned focus treatment for tvOS buttons that draw their own body. The platform focus plate is
    /// disabled so labels keep their dark Plinx surface and readable foreground; the focus ring, fill and scale
    /// come from `PlinxFocusSurfaceButtonStyle`, which reads focus inside the button where tvOS sets it.
    func plinxTVFocusButton(
        isSelected: Bool = false,
        style: PlinxFocusSurfaceStyle = .calmPremium
    ) -> some View {
        buttonStyle(PlinxFocusSurfaceButtonStyle(isSelected: isSelected, style: style))
            .focusEffectDisabled()
    }
}
#endif
