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

#if os(tvOS)
/// The band at the top of an Apple TV page opened from a card, such as a collection or a playlist: its Back button,
/// then its title, under the persistent shell header. The page owns the Back button, so it keeps its own focus
/// handling; `PlinxTVBackButtonLabel` with `PlinxButtonStyle(.secondary)` draws it.
struct PlinxTVPageContextRow<BackButton: View>: View {
    let title: String
    @ViewBuilder let backButton: () -> BackButton

    var body: some View {
        HStack(spacing: 24) {
            backButton()

            Text(verbatim: title)
                .font(.tileTitle)
                .foregroundStyle(.textPrimary)
                .lineLimit(1)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, PlinxPageHeaderMetrics.horizontalPadding)
        .padding(.top, PlinxTVShellMetrics.contentClearance + 16)
        .padding(.bottom, 16)
        .background(Color.heroShade)
    }
}

/// The label of an Apple TV page's Back button.
struct PlinxTVBackButtonLabel: View {
    var body: some View {
        Label {
            Text("common.actions.back", tableName: "Plinx")
        } icon: {
            Image(systemName: "chevron.left")
        }
    }
}
#endif
