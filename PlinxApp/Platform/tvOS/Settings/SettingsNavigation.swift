import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// Apple TV Settings navigation
//
// Restored from upstream Strimr's tvOS settings (`32d0881:PlinxApp/Platform/
// tvOS/Settings/SettingsNavigation.swift`) and adapted to Plinx:
//   • the sidebar lists `SettingsSection`, not upstream's `SettingsCategory`;
//   • page titles are `Text`, so Plinx-table strings work;
//   • upstream's Seerr setup and account-preference view models are gone;
//   • the settings focus modifier tolerates a missing navigation, so a page
//     shown outside the split (a modal, a test harness) still works.
// Pages push inside the detail column; each section keeps its own page stack,
// remembered control focus and scroll offset. See settings structure, "Apple
// TV: upstream's split layout".
// ─────────────────────────────────────────────────────────────────────────────

/// Navigation stays inside the detail column; each section retains its own pages.
@MainActor
@Observable
final class SettingsNavigation {
    struct Page: Identifiable {
        let id = UUID()
        let title: Text
        let content: AnyView
    }

    var section: SettingsSection
    var pages: [SettingsSection: [Page]] = [:]
    var sidebarFocused = true
    var sidebarRequest = 0
    var detailRequest = 0
    var pendingDetailFocus: String?
    var focusedControls: [String: String] = [:]
    var scrollOffsets: [String: CGFloat] = [:]

    init(section: SettingsSection = .first) {
        self.section = section
    }

    var currentPages: [Page] {
        pages[section, default: []]
    }

    var pageID: String {
        currentPages.last?.id.uuidString ?? section.rawValue
    }

    func push(_ title: Text, @ViewBuilder content: () -> some View) {
        pages[section, default: []].append(Page(title: title, content: AnyView(content())))
        enterDetail()
    }

    func pop() {
        guard !currentPages.isEmpty else { return }
        if let page = pages[section]?.removeLast() {
            focusedControls[page.id.uuidString] = nil
            scrollOffsets[page.id.uuidString] = nil
        }
        enterDetail()
    }

    func enterDetail() {
        sidebarFocused = false
        pendingDetailFocus = pageID
        detailRequest += 1
    }

    /// Coming from the sidebar starts at the top of the page rather than the last focused control.
    func enterDetailFromSidebar() {
        focusedControls[pageID] = nil
        enterDetail()
    }

    func enterSidebar() {
        pendingDetailFocus = nil
        sidebarFocused = true
        sidebarRequest += 1
    }

    /// What one Menu press does (settings structure, "Remote rules").
    enum MenuAction: Equatable {
        /// Close Settings, which relocks the gate.
        case close
        /// Pop the top page of the section.
        case pop
        /// Move focus from a section's first page to the sidebar.
        case focusSidebar
    }

    var menuAction: MenuAction {
        if sidebarFocused {
            .close
        } else if !currentPages.isEmpty {
            .pop
        } else {
            .focusSidebar
        }
    }
}

enum SettingsFocusTarget: Hashable {
    case section(SettingsSection)
    case control(pageID: String, id: String)
    case back
    case detailEntry
    case sidebarEntry
}

struct SettingsFocusCandidate: Equatable {
    let pageID: String
    let id: String
    let isDefault: Bool

    var target: SettingsFocusTarget {
        .control(pageID: pageID, id: id)
    }
}

struct SettingsFocusCandidatesKey: PreferenceKey {
    static let defaultValue: [SettingsFocusCandidate] = []

    static func reduce(value: inout [SettingsFocusCandidate], nextValue: () -> [SettingsFocusCandidate]) {
        value.append(contentsOf: nextValue())
    }
}

private struct SettingsActualFocusKey: FocusedValueKey {
    typealias Value = SettingsFocusTarget
}

extension FocusedValues {
    var settingsActualFocus: SettingsFocusTarget? {
        get { self[SettingsActualFocusKey.self] }
        set { self[SettingsActualFocusKey.self] = newValue }
    }
}

struct SettingsScrollReadyKey: PreferenceKey {
    static let defaultValue: Set<String> = []

    static func reduce(value: inout Set<String>, nextValue: () -> Set<String>) {
        value.formUnion(nextValue())
    }
}

struct SettingsFocusContext {
    let pageID: String
    let active: Bool
}

extension EnvironmentValues {
    @Entry var settingsFocusContext: SettingsFocusContext?
    @Entry var settingsFocusBinding: FocusState<SettingsFocusTarget?>.Binding?
}

/// Only the current page participates in the focus tree.
struct SettingsDetailPage<Content: View>: View {
    let pageID: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .environment(\.settingsFocusContext, SettingsFocusContext(pageID: pageID, active: true))
    }
}

private struct SettingsControlFocus: ViewModifier {
    @Environment(SettingsNavigation.self) private var navigation: SettingsNavigation?
    @Environment(\.settingsFocusContext) private var context
    @Environment(\.settingsFocusBinding) private var focusBinding
    @Environment(\.isEnabled) private var isEnabled
    let id: String
    let isDefault: Bool
    let exitsLeft: Bool

    func body(content: Content) -> some View {
        if let navigation, let context, let focusBinding {
            content
                .focused(focusBinding, equals: .control(pageID: context.pageID, id: id))
                .focusedValue(\.settingsActualFocus, .control(pageID: context.pageID, id: id))
                .preference(
                    key: SettingsFocusCandidatesKey.self,
                    value: context.active && isEnabled
                        ? [SettingsFocusCandidate(pageID: context.pageID, id: id, isDefault: isDefault)] : []
                )
                .onMoveCommand { direction in
                    if direction == .left, exitsLeft {
                        navigation.enterSidebar()
                    }
                }
        } else {
            content
        }
    }
}

extension View {
    /// Registers a control with the settings focus system, so the detail
    /// column can focus it when its page opens and restore it when the page
    /// comes back. `exitsLeft: false` for a control with another control on
    /// its left, so Left moves to that control instead of the sidebar.
    func settingsFocus(_ id: String, isDefault: Bool = false, exitsLeft: Bool = true) -> some View {
        modifier(SettingsControlFocus(id: id, isDefault: isDefault, exitsLeft: exitsLeft))
    }
}

/// The options of a `PlinxSettingsChoice`, pushed as a page. Choosing one
/// selects it and goes back, as upstream's `SettingsPicker` does.
struct SettingsOptionsView<Value: Hashable>: View {
    @Environment(SettingsNavigation.self) private var navigation: SettingsNavigation?
    @Binding var selection: Value
    let options: [Value]
    let optionIdentifier: ((Value) -> String)?
    let pageIdentifier: String?
    let optionTitle: (Value) -> Text

    var body: some View {
        SettingsList(identifier: pageIdentifier) {
            Section {
                ForEach(Array(options.enumerated()), id: \.offset) { index, value in
                    let isSelected = selection == value
                    Button {
                        selection = value
                        navigation?.pop()
                    } label: {
                        HStack(spacing: PlinxSettingsMetrics.rowSpacing) {
                            optionTitle(value)
                            Spacer(minLength: PlinxSettingsMetrics.rowSpacing)
                            if isSelected {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.rowTitle)
                                    .foregroundStyle(Color.accentColor)
                            }
                        }
                    }
                    .plinxSettingsListButton(isSelected: isSelected)
                    .settingsFocus("option-\(index)", isDefault: isSelected)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                    .modifier(PlinxSettingsOptionalIdentifier(identifier: optionIdentifier?(value)))
                }
            }
        }
    }
}
