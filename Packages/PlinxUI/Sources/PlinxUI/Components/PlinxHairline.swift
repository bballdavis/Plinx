import SwiftUI

/// The one-pixel rule between rows and under a search bar, drawn in `strokeSubtle` alone (docs/product/branding.md,
/// "Design tokens"). Unlike `Divider().overlay(...)`, nothing of the system separator shows under the token.
public struct PlinxHairline: View {
    @Environment(\.displayScale) private var displayScale

    public init() {}

    public var body: some View {
        Rectangle()
            .fill(.strokeSubtle)
            .frame(height: 1 / max(displayScale, 1))
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }
}
