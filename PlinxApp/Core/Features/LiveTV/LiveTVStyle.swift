import PlinxUI
import SwiftUI

// Colors and metrics of Live TV. They moved here from the shared theme in design-system consolidation step 2, so the
// shared PlinxUI tokens carry no Live TV values (docs/product/design-system-consolidation.md).

extension ShapeStyle where Self == Color {
    /// Marks what is on air right now: the guide's current time line and the live badge.
    static var liveIndicator: Color {
        Color(red: 1, green: 0.27, blue: 0.23)
    }

    /// Marks a program that records or will record.
    static var recordingIndicator: Color {
        Color(red: 1, green: 0.27, blue: 0.23)
    }
}

extension LiveTVCategory {
    /// Faint wash behind guide cells, so a category reads at a glance without competing with the titles.
    var guideTint: Color {
        switch self {
        case .sports: Color(red: 0.2, green: 0.75, blue: 0.4)
        case .movie: Color(red: 0.6, green: 0.4, blue: 0.95)
        case .series: Color(red: 0.3, green: 0.55, blue: 1)
        case .news: Color(red: 1, green: 0.6, blue: 0.2)
        case .kids: Color(red: 1, green: 0.85, blue: 0.3)
        }
    }
}

/// Sizes of the Live TV guide grid.
enum LiveTVGuideMetrics {
    static var pointsPerMinute: CGFloat {
        #if os(tvOS)
            8
        #else
            4
        #endif
    }

    static var channelColumnWidth: CGFloat {
        #if os(tvOS)
            220
        #else
            150
        #endif
    }

    static var rowHeight: CGFloat {
        #if os(tvOS)
            96
        #else
            64
        #endif
    }

    static var rowSpacing: CGFloat {
        #if os(tvOS)
            8
        #else
            4
        #endif
    }

    /// Space between the channel column and the programs, kept opaque so scrolled programs do not fill it.
    static var channelColumnGap: CGFloat {
        #if os(tvOS)
            16
        #else
            8
        #endif
    }

    static var rulerHeight: CGFloat {
        #if os(tvOS)
            40
        #else
            28
        #endif
    }

    static var cellCornerRadius: CGFloat {
        MediaArtworkMetrics.compactCornerRadius
    }

    static func width(of interval: TimeInterval) -> CGFloat {
        CGFloat(interval / 60) * pointsPerMinute
    }
}
