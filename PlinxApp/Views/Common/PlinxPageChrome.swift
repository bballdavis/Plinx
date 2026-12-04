import SwiftUI
import PlinxUI

// Apple TV page bands, and the onboarding chrome row on iPhone and iPad. Every
// other iPhone and iPad page header is PlinxUI's `PlinxPageHeader`, whose
// `PageHeaderMetrics` the onboarding row follows for its top and bottom insets.

enum PlinxPageHeaderMetrics {
    #if os(tvOS)
    static let horizontalPadding: CGFloat = 42
    static let topPadding: CGFloat = 26
    static let bottomPadding: CGFloat = 20
    #else
    /// Onboarding keeps its wider brand-layout inset (sign-in, server and profile choice).
    static let horizontalPadding: CGFloat = 20
    static let topPadding: CGFloat = PageHeaderMetrics.topPadding
    static let bottomPadding: CGFloat = PageHeaderMetrics.bottomPadding
    #endif
}

/// Side margin of the Home, Library and Search tabs' content: on iPhone and
/// iPad the page header's own inset, so the header and the content below it
/// line up; Apple TV keeps its 20 points.
enum PlinxRootContentMetrics {
    static var horizontalMargin: CGFloat {
        #if os(tvOS)
        20
        #else
        PageHeaderMetrics.horizontalPadding
        #endif
    }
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

#if os(tvOS)
extension EnvironmentValues {
    /// The global y where Apple TV page content may start: the bottom of the persistent shell header's band
    /// (`PlinxTVShellMetrics.contentClearance` below the shell's top). Zero outside the shell, such as in harnesses.
    @Entry var plinxTVShellContentTop: CGFloat = 0
}

extension View {
    /// Hides scrolling content in the band of the persistent shell header, so a page scrolled up never prints under
    /// the shell's page title or tab bar. Apply it to the scroll view only: a backdrop behind it may still reach the
    /// top edge. Focused content is scrolled into view below the band, so nothing focusable is hidden.
    func plinxTVScrollsBelowShell() -> some View {
        modifier(PlinxTVScrollsBelowShellModifier())
    }
}

private struct PlinxTVScrollsBelowShellModifier: ViewModifier {
    @Environment(\.plinxTVShellContentTop) private var shellContentTop

    /// The soft edge below the band, so content fades out rather than being cut.
    private static let fade: CGFloat = 20

    func body(content: Content) -> some View {
        content.mask {
            GeometryReader { proxy in
                let band = max(0, shellContentTop - proxy.frame(in: .global).minY)
                VStack(spacing: 0) {
                    Color.clear.frame(height: band)
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                        .frame(height: band > 0 ? Self.fade : 0)
                    Color.black
                }
            }
            .ignoresSafeArea()
        }
    }
}
#endif
