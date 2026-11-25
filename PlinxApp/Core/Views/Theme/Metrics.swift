import PlinxUI
import SwiftUI

// Layout metrics that depend on the app's media types. The generic metrics are
// `LayoutMetrics` in PlinxUI (Tokens/Metrics.swift).
extension LayoutMetrics {
    static let cardCornerRadius = MediaArtworkMetrics.cornerRadius

    static func railSpacing(for layout: MediaCarousel.Layout) -> CGFloat {
        switch layout {
        case .portrait:
            #if os(tvOS)
                28
            #else
                12
            #endif
        case .landscape:
            #if os(tvOS)
                32
            #else
                16
            #endif
        }
    }

    /// Card height before the poster size setting is applied.
    static func baseCardHeight(for layout: MediaCarousel.Layout, sizeClass: UserInterfaceSizeClass?) -> CGFloat {
        switch layout {
        case .portrait:
            #if os(tvOS)
                320
            #else
                sizeClass == .compact ? 180 : 240
            #endif
        case .landscape:
            #if os(tvOS)
                180
            #else
                sizeClass == .compact ? 90 : 124
            #endif
        }
    }

    /// Card size in a rail. Plinx cards ignore the upstream poster size setting, so only Live TV passes a scale.
    static func cardSize(
        for layout: MediaCarousel.Layout,
        sizeClass: UserInterfaceSizeClass?,
        posterScale: CGFloat = 1,
    ) -> CGSize {
        let height = baseCardHeight(for: layout, sizeClass: sizeClass) * posterScale
        switch layout {
        case .portrait:
            return CGSize(width: height * 2 / 3, height: height)
        case .landscape:
            return CGSize(width: height * 16 / 9, height: height)
        }
    }
}
