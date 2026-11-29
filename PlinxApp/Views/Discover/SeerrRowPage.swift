import PlinxUI
import SwiftUI

/// "See all" for a Seerr row: a paged grid of the row's titles that passed the safety boundary.
struct SeerrRowPage: View {
    let row: SeerrDiscoverRow
    let seerr: DiscoverSeerr

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .topLeading) {
            PlinxAmbientBackground()
                .accessibilityIdentifier("seerr.row.screen")

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 12) {
                        #if !os(tvOS)
                            PlinxChromeButton(systemImage: "chevron.left") {
                                dismiss()
                            }
                            .accessibilityIdentifier("seerr.row.back")
                        #endif
                        Text(LocalizedStringKey(SeerrRowCopy.titleKey(for: row)), tableName: "Plinx")
                            .font(.tileTitle)
                            .foregroundStyle(.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                    }
                    .padding(.horizontal, LayoutMetrics.pageMargin)

                    SeerrRowStateView(seerr: seerr, rows: [row])
                    SeerrTitleGrid(seerr: seerr, row: row)
                }
                #if os(tvOS)
                // Below the shell header, whose page title (Discover) stands above this one.
                .padding(.top, PlinxTVShellMetrics.contentClearance + 8)
                #else
                .padding(.top, 8)
                #endif
                .padding(.bottom, 32)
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
