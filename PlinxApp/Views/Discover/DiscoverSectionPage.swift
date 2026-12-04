import PlinxUI
import SwiftUI

/// The page a Discover section's title opens (its See all): the section's title, under a back button on iPhone and
/// iPad, then everything in the section, scrolling. Seerr rows (`SeerrRowPage`) and Youtarr's videos and channels
/// (`YoutarrVideosPage`, `YoutarrChannelsPage`) use it.
struct DiscoverSectionPage<Content: View>: View {
    let title: Text
    let screenIdentifier: String
    let backIdentifier: String
    var refresh: (@Sendable () async -> Void)?
    @ViewBuilder let content: () -> Content

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .topLeading) {
            PlinxAmbientBackground()
                .accessibilityIdentifier(screenIdentifier)

            if let refresh {
                scroller.plinxRefreshable(action: refresh)
            } else {
                scroller
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
    }

    private var scroller: some View {
        ScrollView {
            #if os(tvOS)
                VStack(alignment: .leading, spacing: 16) {
                    title
                        .font(.tileTitle)
                        .foregroundStyle(.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.horizontal, LayoutMetrics.pageMargin)
                    content()
                }
                // Below the shell header, whose page title (Discover) stands above this one.
                .padding(.top, PlinxTVShellMetrics.contentClearance + 8)
                .padding(.bottom, 32)
            #else
                VStack(alignment: .leading, spacing: 0) {
                    PlinxPageHeader {
                        PlinxChromeButton(systemImage: "chevron.left") {
                            dismiss()
                        }
                        .accessibilityIdentifier(backIdentifier)
                    } title: {
                        PlinxPageTitle(title)
                    }
                    content()
                }
                .padding(.bottom, 32)
            #endif
        }
        .scrollClipDisabled()
        #if os(tvOS)
        .plinxTVScrollsBelowShell()
        #endif
    }
}
