import SwiftUI
import PlinxUI

// Page header geometry shared by the Plinx shell screens. Buttons use
// `PlinxButtonStyle` from PlinxUI.

enum PlinxPageHeaderMetrics {
    #if os(tvOS)
    static let horizontalPadding: CGFloat = 42
    static let topPadding: CGFloat = 26
    static let bottomPadding: CGFloat = 20
    #else
    static let horizontalPadding: CGFloat = 20
    static let topPadding: CGFloat = 8
    static let bottomPadding: CGFloat = 10
    #endif
}
