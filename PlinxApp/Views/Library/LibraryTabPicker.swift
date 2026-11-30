import PlinxCore
import PlinxUI
import SwiftUI
import UIKit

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
/// The tab buttons match the back button whenever the title still fits in
/// full beside them, allowing it the slight shrink of `titleFitScale`. When it
/// would not, the tab buttons step down a size if a smaller size lets the
/// whole title show. When no size does (a long title on
/// a narrow phone), they keep the largest size that still leaves the title
/// `minimumTitleWidth`, and the title shrinks and then truncates. The large
/// chrome-button preference steps down the same way, so the row never wraps.
enum LibraryHeaderLayoutPolicy {
    static let minimumTitleWidth: CGFloat = 88
    static let titleSpacing: CGFloat = PageHeaderMetrics.itemSpacing
    static let tabSpacing: CGFloat = PageHeaderMetrics.trailingSpacing
    /// How far a title may shrink and still count as shown in full: a title a
    /// few points too wide shrinks slightly rather than costing the tabs a size.
    static let titleFitScale: CGFloat = 0.9

    /// Largest chrome size, no bigger than the back button's, whose tab
    /// buttons leave the whole title (`titleWidth`, its one-line width) room,
    /// else the largest that leaves it `minimumTitleWidth`.
    static func tabButtonSize(
        availableWidth: CGFloat,
        backButtonSize: PlinxChromeButtonSizePreference,
        tabCount: Int,
        titleWidth: CGFloat = 0
    ) -> PlinxChromeButtonSizePreference {
        let candidates = PlinxChromeButtonSizePreference.allCases
            .filter { $0.sideLength <= backButtonSize.sideLength }
            .sorted { $0.sideLength > $1.sideLength }

        func fits(_ candidate: PlinxChromeButtonSizePreference, titleWidth: CGFloat) -> Bool {
            requiredWidth(
                backButtonSize: backButtonSize,
                tabButtonSize: candidate,
                tabCount: tabCount,
                titleWidth: titleWidth
            ) <= availableWidth
        }

        let fittedTitleWidth = (titleWidth * titleFitScale).rounded(.up)
        if fittedTitleWidth > minimumTitleWidth,
           let showsWholeTitle = candidates.first(where: { fits($0, titleWidth: fittedTitleWidth) }) {
            return showsWholeTitle
        }
        return candidates.first { fits($0, titleWidth: minimumTitleWidth) } ?? candidates.last ?? .small
    }

    /// Row width needed to show every control with the title at `titleWidth`
    /// (at least its minimum).
    static func requiredWidth(
        backButtonSize: PlinxChromeButtonSizePreference,
        tabButtonSize: PlinxChromeButtonSizePreference,
        tabCount: Int,
        titleWidth: CGFloat = minimumTitleWidth
    ) -> CGFloat {
        let count = CGFloat(max(tabCount, 0))
        let tabsWidth = count * tabButtonSize.sideLength + max(count - 1, 0) * tabSpacing
        let tabsBlock = tabCount > 0 ? titleSpacing + tabsWidth : 0
        return backButtonSize.sideLength + titleSpacing + max(titleWidth, minimumTitleWidth) + tabsBlock
    }
}

#if !os(tvOS)
// MARK: - Library header row

/// The library page's `PlinxPageHeader`: the back button, the library title,
/// and one icon-only button per library tab. The "see all" page uses it with
/// no tabs.
struct PlinxLibraryHeaderRow: View {
    let title: String
    let tabs: [LibraryDetailTab]
    @Binding var selectedTab: LibraryDetailTab
    let onBack: () -> Void

    @AppStorage(PlinxChromeButtonSizePreference.storageKey)
    private var chromeButtonSizeRaw = PlinxChromeButtonSizePreference.defaultValue.rawValue

    /// The header's width, padding included; zero before the first layout pass.
    @State private var headerWidth: CGFloat = 0
    /// The title's one-line width at the page-title role and the current
    /// Dynamic Type size; zero before the first layout pass.
    @State private var titleWidth: CGFloat = 0

    private var backButtonSize: PlinxChromeButtonSizePreference {
        PlinxChromeButtonSizePreference(rawValue: chromeButtonSizeRaw) ?? .defaultValue
    }

    /// The row's width inside the header's padding. Before the first layout
    /// pass, the screen width, so the first frame already has its final tab size.
    private var rowWidth: CGFloat {
        let width = headerWidth > 0 ? headerWidth : UIScreen.main.bounds.width
        return max(width - PageHeaderMetrics.horizontalPadding * 2, 0)
    }

    var body: some View {
        let tabSize = LibraryHeaderLayoutPolicy.tabButtonSize(
            availableWidth: rowWidth,
            backButtonSize: backButtonSize,
            tabCount: tabs.count,
            titleWidth: titleWidth
        )

        PlinxPageHeader {
            PlinxChromeButton(systemImage: "chevron.left", action: onBack)
                .accessibilityIdentifier("library.detail.back")
        } title: {
            PlinxPageTitle(Text(verbatim: title))
        } trailing: {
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
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { headerWidth = $0 }
        .background(alignment: .topLeading) {
            // Measures the whole title on one line without taking part in the layout.
            Text(verbatim: title)
                .font(.sectionTitle)
                .lineLimit(1)
                .fixedSize()
                .hidden()
                .accessibilityHidden(true)
                .onGeometryChange(for: CGFloat.self, of: { $0.size.width.rounded(.up) }) { titleWidth = $0 }
        }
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
                .foregroundStyle(isSelected ? Color.textPrimary : Color.accentColor)
                .frame(width: size.sideLength, height: size.sideLength)
                .background {
                    // Unselected tabs wear the chrome glass of the Back button beside them.
                    if isSelected {
                        shape.fill(Color.accentColor)
                    } else {
                        Color.clear.plinxGlass(.chrome(), in: shape)
                    }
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
