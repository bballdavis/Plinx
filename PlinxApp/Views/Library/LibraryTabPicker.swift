import PlinxCore
import PlinxUI
import SwiftUI

extension LibraryDetailTab {
    /// SF Symbol name used by the library header tabs and the tvOS filter row.
    var plinxIconName: String {
        switch self {
        case .recommended: return "star.fill"
        case .browse:      return "square.grid.2x2.fill"
        case .collections: return "rectangle.stack.fill"
        case .playlists:   return "music.note.list"
        }
    }
}

// MARK: - Header layout policy

/// Sizing rules for the single-row library header: back button, library
/// title, then one icon-only button per library tab.
///
/// The tab buttons match the back button whenever the row can still give the
/// title a readable width. On narrow phones, or with the large chrome-button
/// preference, the tab buttons step down a size instead of wrapping to a
/// second row or squeezing the title out.
enum LibraryHeaderLayoutPolicy {
    static let minimumTitleWidth: CGFloat = 88
    static let titleSpacing: CGFloat = 10
    static let tabSpacing: CGFloat = 8

    /// Largest chrome size, no bigger than the back button's, whose tab
    /// buttons still leave the title its minimum width.
    static func tabButtonSize(
        availableWidth: CGFloat,
        backButtonSize: PlinxChromeButtonSizePreference,
        tabCount: Int
    ) -> PlinxChromeButtonSizePreference {
        let candidates = PlinxChromeButtonSizePreference.allCases
            .filter { $0.sideLength <= backButtonSize.sideLength }
            .sorted { $0.sideLength > $1.sideLength }

        let fitting = candidates.first { candidate in
            requiredWidth(
                backButtonSize: backButtonSize,
                tabButtonSize: candidate,
                tabCount: tabCount
            ) <= availableWidth
        }
        return fitting ?? candidates.last ?? .small
    }

    /// Row width needed to show every control with the title at its minimum.
    static func requiredWidth(
        backButtonSize: PlinxChromeButtonSizePreference,
        tabButtonSize: PlinxChromeButtonSizePreference,
        tabCount: Int
    ) -> CGFloat {
        let count = CGFloat(max(tabCount, 0))
        let tabsWidth = count * tabButtonSize.sideLength + max(count - 1, 0) * tabSpacing
        let tabsBlock = tabCount > 0 ? titleSpacing + tabsWidth : 0
        return backButtonSize.sideLength + titleSpacing + minimumTitleWidth + tabsBlock
    }
}

#if !os(tvOS)
// MARK: - Library header row

/// One row holding the back button, the library title, and icon-only tab
/// buttons. Replaces the earlier second row of large labeled tab buttons.
struct PlinxLibraryHeaderRow: View {
    let title: String
    let tabs: [LibraryDetailTab]
    @Binding var selectedTab: LibraryDetailTab
    let onBack: () -> Void

    @AppStorage(PlinxChromeButtonSizePreference.storageKey)
    private var chromeButtonSizeRaw = PlinxChromeButtonSizePreference.defaultValue.rawValue

    private var backButtonSize: PlinxChromeButtonSizePreference {
        PlinxChromeButtonSizePreference(rawValue: chromeButtonSizeRaw) ?? .defaultValue
    }

    var body: some View {
        GeometryReader { proxy in
            let tabSize = LibraryHeaderLayoutPolicy.tabButtonSize(
                availableWidth: proxy.size.width,
                backButtonSize: backButtonSize,
                tabCount: tabs.count
            )

            HStack(spacing: LibraryHeaderLayoutPolicy.titleSpacing) {
                PlinxChromeButton(systemImage: "chevron.left", action: onBack)
                    .accessibilityIdentifier("library.detail.back")

                Text(title)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)

                if tabs.count > 1 {
                    HStack(spacing: LibraryHeaderLayoutPolicy.tabSpacing) {
                        ForEach(tabs) { tab in
                            tabButton(tab, size: tabSize)
                        }
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("library.detail.tabPicker")
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .frame(height: backButtonSize.sideLength)
    }

    private func tabButton(
        _ tab: LibraryDetailTab,
        size: PlinxChromeButtonSizePreference
    ) -> some View {
        let isSelected = selectedTab == tab
        let shape = RoundedRectangle(cornerRadius: size.cornerRadius, style: .continuous)

        return Button {
            selectedTab = tab
        } label: {
            Image(systemName: tab.plinxIconName)
                .font(.system(size: size.iconFontSize, weight: .semibold))
                .foregroundStyle(isSelected ? Color.white : Color.accentColor)
                .frame(width: size.sideLength, height: size.sideLength)
                .background {
                    if isSelected {
                        shape.fill(Color.accentColor)
                    } else {
                        shape.fill(.ultraThinMaterial)
                    }
                }
                .overlay {
                    shape.stroke(
                        Color.accentColor.opacity(isSelected ? 0 : 0.35),
                        lineWidth: 1
                    )
                }
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.25, dampingFraction: 0.75), value: isSelected)
        .accessibilityLabel(Text(tab.title))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("library.detail.tab.\(tab.rawValue)")
    }
}
#endif
