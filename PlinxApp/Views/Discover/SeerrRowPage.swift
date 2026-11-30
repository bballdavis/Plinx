import PlinxUI
import SwiftUI

/// "See all" for a Seerr row: a paged grid of the row's titles that passed the safety boundary.
struct SeerrRowPage: View {
    let row: SeerrDiscoverRow
    let seerr: DiscoverSeerr

    @Environment(\.dismiss) private var dismiss

    private var rowContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            SeerrRowStateView(seerr: seerr, rows: [row])
            SeerrTitleGrid(seerr: seerr, row: row)
        }
    }

    private var title: Text {
        Text(LocalizedStringKey(SeerrRowCopy.titleKey(for: row)), tableName: "Plinx")
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            PlinxAmbientBackground()
                .accessibilityIdentifier("seerr.row.screen")

            ScrollView {
                #if os(tvOS)
                    VStack(alignment: .leading, spacing: 16) {
                        title
                            .font(.tileTitle)
                            .foregroundStyle(.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                            .padding(.horizontal, LayoutMetrics.pageMargin)
                        rowContent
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
                            .accessibilityIdentifier("seerr.row.back")
                        } title: {
                            PlinxPageTitle(title)
                        }
                        rowContent
                    }
                    .padding(.bottom, 32)
                #endif
            }
            .scrollClipDisabled()
            #if os(tvOS)
            .plinxTVScrollsBelowShell()
            #endif
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .task {
            await seerr.loadRows([row])
        }
    }
}
