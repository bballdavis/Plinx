import SwiftUI
import PlinxUI
import PlinxCore

// ─────────────────────────────────────────────────────────────────────────────
// KidsMainTabPicker.swift — Liquid-Glass bottom navigation bar
// ─────────────────────────────────────────────────────────────────────────────
//
// Replaces the native UITabBar with a floating, kid-friendly Liquid Glass tab
// bar that:
//   • Presents wide tap targets                 (easy for children to hit)
//   • Uses Plinx Liquid Glass surface           (frosted material + specular)
//   • Floats above the safe area                (no background band on iPad)
//   • Triggers the Plinx "Plink" feedback       (haptic + audio from PlinxUI)
//
// Accessibility: each button sets `.accessibilityIdentifier("main.tab.<id>")`
// so UITests can locate them.
// ─────────────────────────────────────────────────────────────────────────────

struct KidsMainTabPicker: View {
    enum Placement {
        case floating
        case header
        case inline
    }

    enum SurfaceAppearance: Equatable {
        case standard
        case onBrightBrandSurface
    }

    let tabs: [TabItem]
    @Binding var selectedTab: MainCoordinator.Tab
    var selectedAction: TabItem.Action? = nil
    #if os(tvOS)
    var focusedTarget: FocusState<PlinxTVShellFocusTarget?>.Binding? = nil
    #endif
    var onSelect: ((MainCoordinator.Tab) -> Void)? = nil
    var onAction: (TabItem.Action) -> Void = { _ in }
    var onMoveDown: () -> Void = {}
    var placement: Placement = .floating
    var surfaceAppearance: SurfaceAppearance = .standard

    @Environment(\.horizontalSizeClass) private var sizeClass
    @Namespace private var selectionAnimation
    @AppStorage(PlinxAnimationPreference.playfulAnimationsStorageKey)
    private var playfulAnimationsEnabled = PlinxAnimationPreference.defaultPlayfulAnimationsEnabled

    private var isRegular: Bool { sizeClass == .regular }
    private var usesCompactDistribution: Bool {
        #if os(tvOS)
        false
        #else
        !isRegular && tabs.count >= 3
        #endif
    }
    private var isInline: Bool { placement == .inline }
    private var isHeader: Bool { placement == .header }

    // Size tokens — compact (iPhone) vs regular (iPad)
    private var buttonMinWidth: CGFloat  {
        #if os(tvOS)
        if isInline { return 82 }
        if isHeader { return PlinxTVShellMetrics.buttonMinWidth }
        return 154
        #else
        isRegular ? 96 : 110
        #endif
    }
    private var buttonHeight: CGFloat    {
        #if os(tvOS)
        if isInline { return 46 }
        if isHeader { return PlinxTVShellMetrics.buttonHeight }
        return 94
        #else
        isRegular ? 64 : 72
        #endif
    }
    private var iconPointSize: CGFloat   {
        #if os(tvOS)
        if isInline { return 18 }
        if isHeader { return PlinxTVShellMetrics.iconPointSize }
        return 30
        #else
        isRegular ? 22 : (usesCompactDistribution ? 22 : 26)
        #endif
    }
    private var labelFont: Font          {
        #if os(tvOS)
        if isInline { return .caption }
        if isHeader { return .footnote }
        return .headline
        #else
        isRegular ? .caption : (usesCompactDistribution ? .caption2 : .subheadline)
        #endif
    }
    private var cornerRadius: CGFloat    {
        #if os(tvOS)
        if isInline { return 12 }
        if isHeader { return PlinxTVShellMetrics.cornerRadius }
        return 20
        #else
        isRegular ? 14 : 16
        #endif
    }
    private var hSpacing: CGFloat        {
        #if os(tvOS)
        if isInline { return 8 }
        if isHeader { return 12 }
        return 18
        #else
        isRegular ? 8 : (usesCompactDistribution ? 6 : 12)
        #endif
    }
    private var contentHorizontalPadding: CGFloat {
        #if os(tvOS)
        if isInline { return 0 }
        if isHeader { return 24 }
        return 28
        #else
        isRegular ? 20 : (usesCompactDistribution ? 10 : 16)
        #endif
    }
    private var containerHorizontalPadding: CGFloat {
        #if os(tvOS)
        if isInline { return 0 }
        if isHeader { return 18 }
        return 56
        #else
        isRegular ? 40 : (usesCompactDistribution ? 12 : 20)
        #endif
    }

    // MARK: - Body

    var body: some View {
        let row = HStack(spacing: hSpacing) {
            ForEach(tabs) { tab in
                tabButton(tab)
                    .frame(maxWidth: usesCompactDistribution ? .infinity : nil)
            }
        }
        // Flexible tabs may shrink on a narrow phone, but must not stretch
        // the capsule merely because the display has extra horizontal room.
        .frame(maxWidth: usesCompactDistribution
               ? CGFloat(tabs.count) * buttonMinWidth + CGFloat(max(0, tabs.count - 1)) * hSpacing
               : nil)
        .padding(.horizontal, contentHorizontalPadding)
        .padding(.vertical, isInline ? 0 : (isHeader ? 5 : (playfulAnimationsEnabled ? (isRegular ? 12 : 10) : 10)))

        if isInline {
            row
        } else {
            pickerSurface(row)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("main.navigation.surface")
                .frame(maxWidth: isHeader ? .infinity : nil, alignment: .center)
                .padding(.horizontal, containerHorizontalPadding)
                .padding(.bottom, isHeader ? 0 : 1)
        }
    }

    @ViewBuilder
    private func pickerSurface<Content: View>(_ content: Content) -> some View {
        switch surfaceAppearance {
        case .standard:
            content
                .plinxGlass(.standard)
                .clipShape(PlinxGlassVariant.standard.shape)
        case .onBrightBrandSurface:
            let shape = RoundedRectangle(
                cornerRadius: Radius.glass,
                style: .continuous
            )
            content
                .background(
                    shape
                        .fill(PlinxBrand.shell.opacity(0.96))
                        .overlay(shape.stroke(.strokeSubtle, lineWidth: 1))
                        .shadow(color: Color.black.opacity(0.30), radius: 12, y: 7)
                )
                .clipShape(shape)
        }
    }

    // MARK: - Tab Button

    @ViewBuilder
    private func tabButton(_ item: TabItem) -> some View {
        let button = Button {
            if let action = item.action {
                onAction(action)
            } else if let tab = item.tab {
                if let onSelect {
                    onSelect(tab)
                } else {
                    selectedTab = tab
                }
            }
        } label: {
            TabButtonContent(
                item: item,
                selectedTab: selectedTab,
                selectedAction: selectedAction,
                usesCompactDistribution: usesCompactDistribution,
                buttonMinWidth: buttonMinWidth,
                buttonHeight: buttonHeight,
                iconPointSize: iconPointSize,
                labelFont: labelFont,
                cornerRadius: cornerRadius,
                selectionAnimation: selectionAnimation,
                placement: placement,
                surfaceAppearance: surfaceAppearance
            )
        }
        .buttonStyle(PlinkButtonStyle())
        .animation(
            .easeOut(duration: 0.2),
            value: selectedTab
        )
        .accessibilityIdentifier("main.tab.\(item.id)")

        #if os(tvOS)
        let focusableButton = button
            .focusEffectDisabled()
            .onMoveCommand { direction in
                guard isHeader, direction == .down else { return }
                onMoveDown()
            }

        if let focusedTarget {
            let restrictsEntryToSelectedDestination = isHeader
                && focusedTarget.wrappedValue == nil
                && !item.isSelected(
                    selectedTab: selectedTab,
                    selectedAction: selectedAction
                )

            if restrictsEntryToSelectedDestination {
                focusableButton
                    .focusable(false)
                    .focused(focusedTarget, equals: item.shellFocusTarget)
            } else {
                focusableButton.focused(focusedTarget, equals: item.shellFocusTarget)
            }
        } else {
            focusableButton
        }
        #else
        button
        #endif
    }
}

// MARK: - TabItem

extension KidsMainTabPicker {
    struct TabItem: Identifiable {
        enum Action: Equatable {
            case settings
        }

        let id: String
        let tab: MainCoordinator.Tab?
        let action: Action?
        let iconName: String
        let title: LocalizedStringResource

        #if os(tvOS)
        var shellFocusTarget: PlinxTVShellFocusTarget {
            if let tab { return .tab(tab) }
            return .settings
        }

        func isSelected(
            selectedTab: MainCoordinator.Tab,
            selectedAction: Action?
        ) -> Bool {
            if let action {
                return selectedAction == action
            }
            guard selectedAction == nil, let tab else { return false }
            return selectedTab == tab
        }
        #endif

        /// The default main tabs for the Plinx app.
        static func mainTabs(
            includeDownloads: Bool = false,
            showSearchInMainNavigation: Bool = PlinxNavigationPreference.defaultShowSearchInMainNavigation,
            includeDiscover: Bool = false,
            includeSettings: Bool = false
        ) -> [TabItem] {
            var tabs: [TabItem] = [
                TabItem(
                    id: "home",
                    tab: .home,
                    action: nil,
                    iconName: "house.fill",
                    title: LocalizedStringResource("tabs.home", table: "Plinx")
                ),
                TabItem(
                    id: "library",
                    tab: .library,
                    action: nil,
                    iconName: "books.vertical.fill",
                    title: LocalizedStringResource("tabs.library", table: "Plinx")
                ),
            ]

            if includeDiscover {
                tabs.append(
                    TabItem(
                        id: "discover",
                        tab: .discover,
                        action: nil,
                        iconName: "sparkles",
                        title: LocalizedStringResource("discover.title", table: "Plinx")
                    )
                )
            }

            if showSearchInMainNavigation {
                tabs.append(
                    TabItem(
                        id: "search",
                        tab: .search,
                        action: nil,
                        iconName: "magnifyingglass",
                        title: LocalizedStringResource("tabs.search", table: "Plinx")
                    )
                )
            }

            if includeDownloads {
                tabs.append(
                    TabItem(
                        id: "downloads",
                        tab: .more,
                        action: nil,
                        iconName: "arrow.down.circle.fill",
                        title: LocalizedStringResource("tabs.downloads", table: "Plinx")
                    )
                )
            }

            if includeSettings {
                tabs.append(
                    TabItem(
                        id: "settings",
                        tab: nil,
                        action: .settings,
                        iconName: "gearshape.fill",
                        title: LocalizedStringResource("tabs.settings", table: "Plinx")
                    )
                )
            }

            return tabs
        }
    }
}

private struct TabButtonContent: View {
    let item: KidsMainTabPicker.TabItem
    let selectedTab: MainCoordinator.Tab
    let selectedAction: KidsMainTabPicker.TabItem.Action?
    let usesCompactDistribution: Bool
    let buttonMinWidth: CGFloat
    let buttonHeight: CGFloat
    let iconPointSize: CGFloat
    let labelFont: Font
    let cornerRadius: CGFloat
    let selectionAnimation: Namespace.ID
    let placement: KidsMainTabPicker.Placement
    let surfaceAppearance: KidsMainTabPicker.SurfaceAppearance

    @Environment(\.isFocused) private var isFocused

    private var isInline: Bool { placement == .inline }
    private var isHeader: Bool { placement == .header }

    private var isSelected: Bool {
        #if os(tvOS)
        item.isSelected(selectedTab: selectedTab, selectedAction: selectedAction)
        #else
        item.tab.map { selectedTab == $0 } ?? false
        #endif
    }

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: item.iconName)
                .font(.system(size: iconPointSize, weight: .semibold))
                .scaleEffect(isFocused ? 1.06 : 1)

            Text(item.title)
                .font(labelFont.bold())
                .lineLimit(1)
                .minimumScaleFactor(usesCompactDistribution ? 0.68 : 0.85)
        }
        .foregroundStyle(foregroundColor)
        #if os(tvOS)
        // Room between a long label (Discover, Settings) and the selected pill's edge and ring.
        .padding(.horizontal, isHeader ? PlinxTVShellMetrics.labelHorizontalPadding : 0)
        #endif
        .frame(
            minWidth: usesCompactDistribution ? nil : buttonMinWidth,
            maxWidth: usesCompactDistribution ? .infinity : nil,
            minHeight: buttonHeight
        )
        .background(background)
        .plinxFocusSurface(
            isSelected: isSelected,
            isFocused: isFocused,
            style: PlinxFocusSurfaceStyle(cornerRadius: cornerRadius)
        )
        .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private var background: some View {
        ZStack {
            if isSelected {
                if !isInline {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(Color.accentColor.opacity(isHeader ? 0.20 : 0.16))
                        .matchedGeometryEffect(id: "selectedTabBackground", in: selectionAnimation)
                }
            }
        }
    }

    private var foregroundColor: Color {
        if isFocused {
            return .textPrimary
        }
        if isSelected {
            return .accentColor
        }
        return surfaceAppearance == .onBrightBrandSurface ? .textPrimary : .textSecondary
    }
}

#if os(tvOS)
enum PlinxTVShellMetrics {
    static let buttonMinWidth: CGFloat = 108
    /// The inset of a header button's label from its selected pill.
    static let labelHorizontalPadding: CGFloat = 16
    static let buttonHeight: CGFloat = 52
    static let iconPointSize: CGFloat = 22
    static let cornerRadius = Radius.control
    /// The page title that stands in the header where Home shows the logo.
    static let contextTitleSize: CGFloat = 44
    static let logoMaxWidth: CGFloat = 220
    static let logoHeight: CGFloat = 52
    static let contentClearance: CGFloat = 76

    /// The inset of the Plinx mark inside Home's lockup. The lockup gives it back, so the mark's left edge, not the
    /// lockup's box, stands on the content edge.
    static var brandMarkInset: CGFloat {
        PageHeaderMetrics.tabIdentityLeadingInset(identityHeight: logoHeight)
    }

    /// The leading padding that puts the header's leading identity on the content edge
    /// (`LayoutMetrics.tvContentEdgeInset` from the screen's leading edge), for a header whose own leading edge stands
    /// `headerLeadingEdge` points from it. A page title starts on the content edge; Home's lockup puts its mark there.
    /// The shell's header stands on the safe area, which is the content edge, so in the app the title needs no padding.
    static func identityLeadingPadding(
        for identity: PlinxTVShellLeadingIdentity,
        headerLeadingEdge: CGFloat
    ) -> CGFloat {
        let toContentEdge = LayoutMetrics.tvContentEdgeInset - headerLeadingEdge
        switch identity {
        case .brand:
            return toContentEdge - brandMarkInset
        case .title:
            return toContentEdge
        }
    }
}
#endif
