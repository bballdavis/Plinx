import SwiftUI
import PlinxCore
import PlinxUI

#if !os(tvOS)
/// The `PlinxPageHeader` of the Home, Search and Library tabs: Home's logo or
/// the tab's title, then the Search and Settings buttons the tab shows.
struct PlinxScrollingHeaderRow: View {
    let title: String
    let showsSettingsButton: Bool
    let showsSearchButton: Bool
    let showsLogo: Bool
    let chromeButtonSize: PlinxChromeButtonSizePreference
    let onSearch: () -> Void
    let onSettings: () -> Void

    var body: some View {
        PlinxPageHeader {
            leadingContent
        } trailing: {
            if showsSearchButton {
                PlinxChromeButton(systemImage: "magnifyingglass", action: onSearch)
                    .accessibilityIdentifier("home.header.search")
            }

            if showsSettingsButton {
                PlinxChromeButton(systemImage: "gearshape.fill", action: onSettings)
                    .accessibilityIdentifier("home.header.settings")
            }
        }
    }

    @ViewBuilder
    private var leadingContent: some View {
        if showsLogo {
            let logoHeight = PlinxBrandLayoutMetrics.homeHeaderLogoHeight(
                chromeButtonSideLength: chromeButtonSize.sideLength
            )
            PlinxHomeHeaderLogoView(
                accessibilityIdentifier: "home.header.logo",
                maxWidth: PlinxBrandLayoutMetrics.homeHeaderLogoWidth(
                    chromeButtonSideLength: chromeButtonSize.sideLength
                ),
                logoHeight: logoHeight
            )
        } else {
            PlinxPageTitle(Text(title.plinxLocalized), role: .tab)
        }
    }
}
#endif

extension String {
    var plinxLocalized: String {
        NSLocalizedString(self, tableName: "Plinx", bundle: .main, comment: "")
    }
}
