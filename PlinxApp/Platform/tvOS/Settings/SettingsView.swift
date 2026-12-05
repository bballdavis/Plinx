import PlinxUI
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// Apple TV Settings: upstream's split layout
//
// Restored from upstream Strimr (`32d0881:PlinxApp/Platform/tvOS/Settings/SettingsView.swift`)
// and adapted to Plinx (settings structure, "Apple TV: upstream's split
// layout"):
//   • the sidebar lists `SettingsSection.visible()`, with the debounced
//     preview (150 ms) and the focus gates on the divider that keep focus from
//     landing on the geometrically nearest row;
//   • the detail column shows the section pages (`SettingsSectionPage`) and
//     pushes pages with `SettingsNavigation`, with a breadcrumb;
//   • the Plinx look: the sidebar draws the Plinx focus surface
//     (`PlinxFocusSurfaceStyle.tvSettings`) and rows the Plinx settings row
//     styles, on the ambient background below the persistent shell header;
//   • remote rules: Up from the first sidebar row reaches the selected
//     Settings header action, and Down from the header returns to the selected
//     sidebar row (`contentFocusRequest`). Menu on a subpage pops one page,
//     Menu on a section's first page moves focus to the sidebar, and Menu in
//     the sidebar closes Settings through the shell (`onClose`), which relocks
//     the gate. There is no X control on Apple TV.
// ─────────────────────────────────────────────────────────────────────────────

@MainActor
struct PlinxTVSettingsSplitView: View {
    let contentFocusRequest: Int
    let onRequestShellNavigationFocus: () -> Void
    let onClose: () -> Void

    @State private var navigation = SettingsNavigation()
    @State private var focusCandidates: [SettingsFocusCandidate] = []
    @State private var scrollReadyPages: Set<String> = []
    @State private var previewedSection: SettingsSection?
    @State private var sectionPreviewTask: Task<Void, Never>?
    @State private var requestedDetailTarget: SettingsFocusTarget?
    @State private var emptyPageFallbackTask: Task<Void, Never>?
    @FocusedValue(\.settingsActualFocus) private var actualDetailFocus
    @FocusState private var focusedTarget: SettingsFocusTarget?

    private var sections: [SettingsSection] {
        SettingsSection.visible(on: .tv)
    }

    var body: some View {
        GeometryReader { geometry in
            HStack(alignment: .top, spacing: SettingsSplitMetrics.columnSpacing) {
                SettingsSidebar(
                    sections: sections,
                    selectedSection: previewedSection ?? navigation.section,
                    focusedTarget: $focusedTarget,
                    onMoveUpFromFirstRow: onRequestShellNavigationFocus
                )
                .frame(width: SettingsSplitMetrics.sidebarWidth(splitWidth: geometry.size.width))

                Rectangle()
                    .fill(.strokeSubtle)
                    .frame(width: SettingsSplitMetrics.dividerWidth)
                    .overlay {
                        switch focusedTarget {
                        case .section, .detailEntry:
                            focusGate(.detailEntry)
                        case .control, .back, .sidebarEntry:
                            focusGate(.sidebarEntry)
                        case nil:
                            EmptyView()
                        }
                    }

                detail
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        // The presenter insets the layout below the persistent shell header. The split stands on the Apple TV content
        // edge: the sidebar's rows start on it under the shell's page title, and the detail rows end on its trailing
        // side. The split pads by the token instead of standing inside the safe area, so the columns' scroll views,
        // which reach past them for the focus glow, reach into plain padding and the safe area never insets their
        // rows again.
        .padding(.horizontal, LayoutMetrics.tvContentEdgeInset)
        .ignoresSafeArea(.container, edges: .horizontal)
        .padding(.bottom, 32)
        .background(PlinxAmbientBackground(intensity: .restrained).ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .environment(navigation)
        .environment(\.settingsFocusBinding, $focusedTarget)
        .defaultFocus($focusedTarget, .section(navigation.section))
        // `.contain` first: it makes the split one container element, so the identifier names the container.
        // Without it, SwiftUI applies the identifier to each child and overrides every row's, page's and Back's own.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("settings.split")
        .onChange(of: focusedTarget) { previous, target in
            switch target {
            case let .section(section):
                // Ignore a transient native fallback while the new detail page mounts.
                guard navigation.pendingDetailFocus == nil else { return }
                // Entering from the shell header lands on the geometrically closest row; restore the selection.
                if previous == nil, section != navigation.section {
                    focusedTarget = .section(navigation.section)
                    return
                }
                navigation.sidebarFocused = true
                previewSection(section)
            case .control:
                // FocusState also changes when a request is issued; it is not an acknowledgement.
                break
            case .detailEntry:
                commitPreviewedSection()
                navigation.enterDetailFromSidebar()
            case .sidebarEntry:
                navigation.enterSidebar()
            case .back:
                navigation.sidebarFocused = false
            case nil:
                break
            }
        }
        .onChange(of: actualDetailFocus) { _, target in
            guard case let .control(pageID, id) = target, pageID == navigation.pageID else { return }
            if navigation.pendingDetailFocus != nil {
                guard target == requestedDetailTarget else { return }
                navigation.pendingDetailFocus = nil
            }
            navigation.focusedControls[pageID] = id
            navigation.sidebarFocused = false
        }
        .onPreferenceChange(SettingsScrollReadyKey.self) { pages in
            scrollReadyPages = pages
            fulfillDetailFocusRequest()
        }
        .onPreferenceChange(SettingsFocusCandidatesKey.self) { candidates in
            focusCandidates = candidates
            fulfillDetailFocusRequest()
        }
        .onChange(of: navigation.detailRequest) { _, _ in
            requestedDetailTarget = nil
            fulfillDetailFocusRequest()
        }
        .onChange(of: navigation.sidebarRequest) { _, _ in
            focusedTarget = .section(navigation.section)
        }
        .onChange(of: contentFocusRequest) { _, _ in
            // Down from the shell header returns to the selected sidebar row.
            navigation.enterSidebar()
        }
        .onAppear {
            focusedTarget = .section(navigation.section)
        }
        .onExitCommand {
            switch navigation.menuAction {
            case .close:
                onClose()
            case .pop:
                navigation.pop()
            case .focusSidebar:
                navigation.enterSidebar()
            }
        }
    }

    /// Building a detail page is expensive; skip the pages the focus only passes through.
    private func previewSection(_ section: SettingsSection) {
        sectionPreviewTask?.cancel()
        guard section != navigation.section else {
            previewedSection = nil
            return
        }
        previewedSection = section
        sectionPreviewTask = Task {
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            commitPreviewedSection()
        }
    }

    private func commitPreviewedSection() {
        sectionPreviewTask?.cancel()
        sectionPreviewTask = nil
        guard let previewedSection else { return }
        self.previewedSection = nil
        navigation.section = previewedSection
    }

    /// One focus binding owns both columns. Wait for the destination's enabled controls
    /// to enter the view tree instead of racing per-row bindings against resetFocus.
    private func fulfillDetailFocusRequest() {
        guard let pageID = navigation.pendingDetailFocus, scrollReadyPages.contains(pageID) else { return }
        let candidates = focusCandidates.filter { $0.pageID == pageID }
        guard !candidates.isEmpty else {
            scheduleEmptyPageFallback(pageID: pageID)
            return
        }
        emptyPageFallbackTask?.cancel()
        guard let candidate = candidates.first(where: { $0.id == navigation.focusedControls[pageID] })
            ?? candidates.first(where: \.isDefault)
            ?? candidates.first, requestedDetailTarget != candidate.target else { return }
        requestedDetailTarget = candidate.target
        focusedTarget = candidate.target
        if actualDetailFocus == candidate.target {
            navigation.pendingDetailFocus = nil
            navigation.sidebarFocused = false
        }
    }

    /// A page with nothing to focus (still loading, or empty) would otherwise hold the request open and block the
    /// sidebar. Give its controls a moment to arrive, then focus Back on a subpage or the sidebar on a first page.
    private func scheduleEmptyPageFallback(pageID: String) {
        emptyPageFallbackTask?.cancel()
        emptyPageFallbackTask = Task {
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled, navigation.pendingDetailFocus == pageID,
                  !focusCandidates.contains(where: { $0.pageID == pageID }) else { return }
            navigation.pendingDetailFocus = nil
            if navigation.currentPages.isEmpty {
                navigation.enterSidebar()
            } else {
                navigation.sidebarFocused = false
                focusedTarget = .back
            }
        }
    }

    /// Crossing the divider would otherwise land on the geometrically closest row or control,
    /// visibly, and in the sidebar that would also change the selected section.
    private func focusGate(_ target: SettingsFocusTarget) -> some View {
        Color.clear
            .frame(width: 2)
            .frame(maxHeight: .infinity)
            .focusable()
            .focusEffectDisabled()
            .focused($focusedTarget, equals: target)
            .accessibilityHidden(true)
    }

    private var detail: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 20) {
                if !navigation.currentPages.isEmpty {
                    Button {
                        navigation.pop()
                    } label: {
                        Image(systemName: "chevron.left")
                    }
                    .buttonStyle(PlinxSettingsActionButtonStyle())
                    .focusEffectDisabled()
                    .accessibilityLabel(Text("common.actions.back", tableName: "Plinx"))
                    .accessibilityIdentifier("settings.back")
                    .focused($focusedTarget, equals: .back)
                    .onMoveCommand { direction in
                        if direction == .left {
                            navigation.enterSidebar()
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    if !navigation.currentPages.isEmpty {
                        HStack(spacing: 10) {
                            Text(navigation.section.title)
                            ForEach(navigation.currentPages.dropLast()) { page in
                                Image(systemName: "chevron.right")
                                    .font(.cardMetadata)
                                page.title
                            }
                        }
                        .font(.facts)
                        .foregroundStyle(.textSecondary)
                        .lineLimit(1)
                        .accessibilityIdentifier("settings.breadcrumb")
                    }
                    (navigation.currentPages.last?.title ?? Text(navigation.section.title))
                        .font(.tileTitle)
                        .foregroundStyle(.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                }
                Spacer(minLength: 0)
            }
            // The title, breadcrumb and Back stand on the column's edge, over the rows' plates.
            .frame(minHeight: 80, alignment: .leading)

            SettingsDetailPage(pageID: navigation.pageID) {
                if let page = navigation.currentPages.last {
                    page.content
                } else {
                    SettingsSectionPage(section: navigation.section)
                }
            }
            .id(navigation.pageID)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // The page's scroll view keeps room around its rows for the focus ring and glow; it reaches past the
            // column so the rows' plates themselves line up with the column's edges.
            .padding(.horizontal, -SettingsListMetrics.contentInset)
        }
        .focusSection()
    }
}

/// The split's columns. The sidebar takes a third of the width left after the divider and its gaps.
private enum SettingsSplitMetrics {
    static let columnSpacing: CGFloat = 36
    static let dividerWidth: CGFloat = 1
    /// Room inside the sidebar's clipping scroll view for a focused row's ring and glow.
    static let sidebarFocusRoom: CGFloat = 12

    static func sidebarWidth(splitWidth: CGFloat) -> CGFloat {
        (splitWidth - 2 * columnSpacing - dividerWidth) * 0.32
    }
}

/// A separate view so preference and focus-request updates of the detail column do not rebuild it.
private struct SettingsSidebar: View {
    @Environment(SettingsNavigation.self) private var navigation
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let sections: [SettingsSection]
    /// Leads the debounced detail page so the previous selection does not linger behind the focus.
    let selectedSection: SettingsSection
    let focusedTarget: FocusState<SettingsFocusTarget?>.Binding
    let onMoveUpFromFirstRow: () -> Void

    var body: some View {
        // The shell header names the page (Settings); the sidebar is its rows alone. The list clips to its own
        // frame, so a scrolled row never prints over the header, and its padding leaves room for the focus glow.
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(spacing: 16) {
                    ForEach(sections) { section in
                        Button {
                            navigation.section = section
                            navigation.enterDetailFromSidebar()
                        } label: {
                            HStack(spacing: 18) {
                                Image(systemName: section.symbol)
                                    .frame(width: 32)
                                Text(section.title)
                                    .font(.rowTitle)
                                Spacer(minLength: 0)
                            }
                        }
                        .buttonStyle(SettingsSectionButtonStyle(isSelected: selectedSection == section))
                        .focusEffectDisabled()
                        .focused(focusedTarget, equals: .section(section))
                        .accessibilityIdentifier(section.identifier)
                        .accessibilityAddTraits(selectedSection == section ? .isSelected : [])
                        .onMoveCommand { direction in
                            if direction == .up, section == sections.first {
                                onMoveUpFromFirstRow()
                            }
                        }
                    }
                }
                .padding(.vertical, 16)
                .padding(.horizontal, SettingsSplitMetrics.sidebarFocusRoom)
            }
            .scrollIndicators(.hidden)
            // The room for the focus glow reaches past the column, so the rows' plates fill it and the first
            // stands on the content edge.
            .padding(.horizontal, -SettingsSplitMetrics.sidebarFocusRoom)
        }
        .focusSection()
        .animation(Motion.animation(Motion.focus, reduceMotion: reduceMotion), value: selectedSection)
    }
}

/// The sidebar draws the Plinx settings focus surface; no native button background or scale.
private struct SettingsSectionButtonStyle: ButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        SettingsSectionRow(label: configuration.label, isSelected: isSelected)
            .opacity(configuration.isPressed ? 0.82 : 1)
    }
}

/// Follows the native focus directly: FocusState only updates after the move and made the highlight trail behind.
private struct SettingsSectionRow<Label: View>: View {
    @Environment(\.isFocused) private var isFocused
    let label: Label
    let isSelected: Bool

    var body: some View {
        label
            .foregroundStyle(.textPrimary)
            .padding(.horizontal, 20)
            .padding(.vertical, 22)
            .background {
                RoundedRectangle(cornerRadius: Radius.row, style: .continuous)
                    .fill(isSelected ? Color.surfaceRaised : Color.clear)
            }
            .overlay(alignment: .leading) {
                if isSelected {
                    Capsule()
                        .fill(Color.selectionAccent)
                        .frame(width: 4, height: 28)
                }
            }
            .plinxFocusSurface(
                isSelected: false,
                isFocused: isFocused,
                style: .tvSettings(cornerRadius: Radius.row)
            )
    }
}
