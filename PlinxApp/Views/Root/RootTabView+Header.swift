import SwiftUI
import PlinxCore
import PlinxUI

enum QuickActionFocusDirection {
    case up
    case down
}

enum QuickActionFocusOrder {
    static let cancelID = "cancel"

    static func focusIDs(optionIDs: [String]) -> [String] {
        optionIDs + [cancelID]
    }

    static func nextFocusedID(
        current: String?,
        optionIDs: [String],
        direction: QuickActionFocusDirection
    ) -> String? {
        let ids = focusIDs(optionIDs: optionIDs)
        guard !ids.isEmpty else { return nil }
        guard let current, let currentIndex = ids.firstIndex(of: current) else {
            return ids.first
        }

        switch direction {
        case .up:
            return ids[(currentIndex - 1 + ids.count) % ids.count]
        case .down:
            return ids[(currentIndex + 1) % ids.count]
        }
    }
}

enum HeaderFocusOrder {
    static func returnTarget(
        currentTab: MainCoordinator.Tab,
        visibleTabs: [KidsMainTabPicker.TabItem]
    ) -> MainCoordinator.Tab? {
        let tabs = visibleTabs.compactMap(\.tab)
        if tabs.contains(currentTab) {
            return currentTab
        }
        return tabs.first
    }
}

enum RootTabSelectionPolicy {
    struct Decision: Equatable {
        let destination: MainCoordinator.Tab
        let closesSettings: Bool
        let resetsNavigationStack: Bool
    }

    static func decision(
        isSettingsPresented: Bool,
        currentTab: MainCoordinator.Tab,
        selectedTab: MainCoordinator.Tab
    ) -> Decision {
        Decision(
            destination: selectedTab,
            closesSettings: isSettingsPresented,
            resetsNavigationStack: !isSettingsPresented && currentTab == selectedTab
        )
    }

    /// The tab the shell shows for the coordinator's stored tab.
    ///
    /// Plinx shows Home, Search, Library, Downloads (`more`) and Discover;
    /// other tabs fall back to the nearest Plinx
    /// destination. While the offline Downloads root shows (iPhone and iPad,
    /// never Apple TV), Downloads is the only mounted tab, so it is shown
    /// whatever tab is stored or selected: a stale or newly selected tab can
    /// never hide it and leave a blank screen.
    static func visibleTab(
        stored: MainCoordinator.Tab,
        showsOfflineDownloadsRoot: Bool
    ) -> MainCoordinator.Tab {
        if showsOfflineDownloadsRoot {
            return .more
        }
        switch stored {
        case .search:
            return .search
        case .library, .libraryDetail:
            return .library
        case .more, .downloads:
            return .more
        case .discover:
            return .discover
        case .home, .favorites, .liveTV:
            return .home
        }
    }
}

/// Where the shell returns when the offline Downloads root ends (iPhone and iPad).
///
/// While no server can be reached, Downloads is the whole app. When a server is reachable again, the full app comes
/// back on its own, on the tab the child was on before the connection dropped. A Plinx that opened offline has no
/// earlier tab, so the child stays on Downloads. Downloads gives way to Home when the profile has no downloads left.
struct OfflineRootTabMemory: Equatable {
    /// The Plinx tab on screen when the offline root took over.
    private(set) var tabBeforeOffline: MainCoordinator.Tab?

    /// Records the change of the offline root and returns the tab to select, if the shell should change tabs.
    /// `storedTab` is the coordinator's tab at the moment of the change.
    mutating func offlineRootChanged(
        wasOffline: Bool,
        isOffline: Bool,
        storedTab: MainCoordinator.Tab,
        hasDownloadActivity: Bool
    ) -> MainCoordinator.Tab? {
        if isOffline, !wasOffline {
            // Read before the child can pick Downloads, the only tab while offline.
            tabBeforeOffline = RootTabSelectionPolicy.visibleTab(stored: storedTab, showsOfflineDownloadsRoot: false)
            return nil
        }
        guard wasOffline, !isOffline else { return nil }
        let destination = tabBeforeOffline ?? .more
        tabBeforeOffline = nil
        return destination == .more && !hasDownloadActivity ? .home : destination
    }
}

#if os(tvOS)
enum PlinxTVShellLeadingIdentity: Equatable {
    case brand
    case title(String)

    static func resolve(
        showsSettings: Bool,
        activeTab: MainCoordinator.Tab,
        libraryTitle: String?
    ) -> Self {
        if showsSettings {
            return .title("tabs.settings".plinxLocalized)
        }

        switch activeTab {
        case .home, .favorites, .liveTV:
            return .brand
        case .library, .libraryDetail:
            return .title(libraryTitle ?? "tabs.library".plinxLocalized)
        case .search:
            return .title("tabs.search".plinxLocalized)
        case .more, .downloads:
            return .title("tabs.downloads".plinxLocalized)
        case .discover:
            return .title("discover.title".plinxLocalized)
        }
    }
}

struct PlinxTVShellHeader: View {
    let tabs: [KidsMainTabPicker.TabItem]
    let selectedTab: Binding<MainCoordinator.Tab>
    let selectedAction: KidsMainTabPicker.TabItem.Action?
    let leadingIdentity: PlinxTVShellLeadingIdentity
    let focusedTarget: FocusState<PlinxTVShellFocusTarget?>.Binding
    let onSelect: (MainCoordinator.Tab) -> Void
    let onAction: (KidsMainTabPicker.TabItem.Action) -> Void
    let onMoveDown: () -> Void
    var appearance: KidsMainTabPicker.SurfaceAppearance = .standard

    /// The header's leading edge, in points from the screen's. It stands on the safe area, the content edge, until
    /// measured otherwise.
    @State private var headerLeadingEdge = LayoutMetrics.tvContentEdgeInset

    var body: some View {
        KidsMainTabPicker(
            tabs: tabs,
            selectedTab: selectedTab,
            selectedAction: selectedAction,
            focusedTarget: focusedTarget,
            onSelect: onSelect,
            onAction: onAction,
            onMoveDown: onMoveDown,
            placement: .header,
            surfaceAppearance: appearance
        )
        .padding(.horizontal, 4)
        // The identity lines up on the content edge every page starts on, whatever the header's own padding.
        .overlay(alignment: .leading) {
            leadingIdentityView
                .padding(
                    .leading,
                    PlinxTVShellMetrics.identityLeadingPadding(
                        for: leadingIdentity,
                        headerLeadingEdge: headerLeadingEdge
                    )
                )
                .allowsHitTesting(false)
        }
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.frame(in: .global).minX
        } action: { headerLeadingEdge = $0 }
        .padding(.top, 1)
        .padding(.bottom, 4)
        .focusSection()
    }

    @ViewBuilder
    private var leadingIdentityView: some View {
        switch leadingIdentity {
        case .brand:
            PlinxHomeHeaderLogoView(
                accessibilityIdentifier: "tv.shell.logo",
                maxWidth: PlinxTVShellMetrics.logoMaxWidth,
                logoHeight: PlinxTVShellMetrics.logoHeight
            )
            .frame(maxWidth: 320, alignment: .leading)
            .accessibilityHidden(true)

        case let .title(title):
            Text(title)
                .font(.system(size: PlinxTVShellMetrics.contextTitleSize, weight: .bold))
                .foregroundStyle(
                    appearance == .onBrightBrandSurface
                        ? PlinxBrand.shell
                        : Color.textPrimary
                )
                .lineLimit(1)
                .minimumScaleFactor(0.68)
                .frame(width: 520, alignment: .leading)
                .accessibilityIdentifier("tv.shell.context.title")
                .plinxDesignSemantic(
                    appearance == .onBrightBrandSurface
                        ? "darkOnBrandGradient"
                        : "lightOnDarkShell"
                )
                .accessibilityAddTraits(.isHeader)
        }
    }
}
#endif
