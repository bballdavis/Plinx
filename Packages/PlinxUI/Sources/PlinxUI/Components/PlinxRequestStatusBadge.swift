import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// PlinxRequestStatusBadge — where a child's ask stands
// (docs/product/design-system-consolidation.md, "Request status").
//
//   ( ◷  Waiting for a grown-up )     badgeBackground capsule, textPrimary
//   ( ▶  Ready to watch )             the only prominent status, in the accent
//
// The status model belongs to the app (`KidRequestStatus`, shared by Seerr and
// Youtarr); PlinxUI draws it, so both sources show one visual. A hidden ask
// has no badge, because it is not shown.
// ─────────────────────────────────────────────────────────────────────────────

public struct PlinxRequestStatusBadge: View {
    public let title: LocalizedStringResource
    public let systemImage: String
    /// Draws the label in the accent; only "Ready to watch" is prominent.
    public let isProminent: Bool

    public init(_ title: LocalizedStringResource, systemImage: String, isProminent: Bool = false) {
        self.title = title
        self.systemImage = systemImage
        self.isProminent = isProminent
    }

    /// The label's color role.
    public var foreground: Color {
        isProminent ? .selectionAccent : .textPrimary
    }

    public var body: some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: systemImage)
        }
        .font(.badge)
        .foregroundStyle(foreground)
        .lineLimit(2)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, Metrics.horizontalPadding)
        .padding(.vertical, Metrics.verticalPadding)
        .background(.badgeBackground, in: Capsule(style: .continuous))
        .accessibilityIdentifier("request.status")
    }

    enum Metrics {
        static var horizontalPadding: CGFloat {
            #if os(tvOS)
                14
            #else
                8
            #endif
        }

        static var verticalPadding: CGFloat {
            #if os(tvOS)
                6
            #else
                4
            #endif
        }
    }
}
