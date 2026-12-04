import PlinxUI
import SwiftUI

/// "See all" for a Seerr row: a paged grid of the row's titles that passed the safety boundary.
struct SeerrRowPage: View {
    let row: SeerrDiscoverRow
    let seerr: DiscoverSeerr

    var body: some View {
        DiscoverSectionPage(
            title: Text(LocalizedStringKey(SeerrRowCopy.titleKey(for: row)), tableName: "Plinx"),
            screenIdentifier: "seerr.row.screen",
            backIdentifier: "seerr.row.back"
        ) {
            VStack(alignment: .leading, spacing: 16) {
                SeerrRowStateView(seerr: seerr, rows: [row], minimumCount: 1)
                SeerrTitleGrid(seerr: seerr, row: row)
            }
        }
        .task {
            await seerr.loadRows([row])
        }
    }
}
