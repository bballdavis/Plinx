import PlinxUI
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// Settings shells (iPhone and iPad)
//
// The three Settings layouts render the same section pages
// (`SettingsSectionPage`); only the shell differs:
//   • iPhone, and iPad in compact width: a section menu under the header, then
//     the section's page. Drill-downs push inside one NavigationStack, and the
//     system Back button replaces the header and menu on a subpage, so the menu
//     never jumps sections from a subpage.
//   • iPad in regular width: a NavigationSplitView with the sections as the
//     sidebar and one NavigationStack per section in the detail column.
//     Choosing another section resets that column.
//   • Apple TV: the split layout in Platform/tvOS/Settings.
// The gate, the access lease and the demo rules sit above every shell in
// `PlinxSettingsView`, so switching sections never drops or re-asks the gate.
// ─────────────────────────────────────────────────────────────────────────────

/// How Settings is presented and laid out on iPhone and iPad.
enum PlinxSettingsLayoutPolicy {
    /// iPad in regular width gets the sidebar layout and a full-screen cover
    /// (decision 2A). iPhone, even a large one in landscape, and iPad in Split
    /// View or Slide Over keep the section menu in a sheet.
    static func usesSidebar(isPad: Bool, horizontalSizeClass: UserInterfaceSizeClass?) -> Bool {
        isPad && horizontalSizeClass == .regular
    }
}

#if !os(tvOS)
/// The title row above every iPhone and iPad layout. The one way out is a
/// Back button before the title, as on every other Plinx page; it closes
/// Settings, which relocks the gate. It keeps the `settings.close` identifier.
struct PlinxSettingsHeader: View {
    let onClose: (() -> Void)?

    var body: some View {
        HStack(spacing: PlinxSettingsMetrics.rowSpacing) {
            if let onClose {
                PlinxChromeButton(systemImage: "chevron.left", action: onClose)
                    .accessibilityIdentifier("settings.close")
            }
            Text("tabs.settings".plinxLocalized)
                .font(.sectionTitle)
                .foregroundStyle(.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("settings.header.title")
            Spacer()
        }
        .padding(.horizontal, LayoutMetrics.pageMargin)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }
}

/// The full-width section menu of the iPhone layout. VoiceOver reads it as a
/// pop-up button whose value is the current section.
struct SettingsSectionMenu: View {
    @Binding var selection: SettingsSection
    let sections: [SettingsSection]

    var body: some View {
        Menu {
            Picker(selection: $selection) {
                ForEach(sections) { section in
                    Label(section.title, systemImage: section.symbol)
                        .tag(section)
                }
            } label: {
                Text("settings.sectionMenu.label", tableName: "Plinx")
            }
            .pickerStyle(.inline)
        } label: {
            HStack(spacing: PlinxSettingsMetrics.rowSpacing) {
                Image(systemName: selection.symbol)
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 24)
                Text(selection.title)
                    .font(.rowTitle)
                    .foregroundStyle(.textPrimary)
                Spacer(minLength: 8)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.cardMetadata.weight(.semibold))
                    .foregroundStyle(.textSecondary)
            }
            .padding(.horizontal, LayoutMetrics.pageMargin)
            .frame(minHeight: 48)
            .background(.surfaceSubtle, in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                    .strokeBorder(.strokeSubtle)
            }
            .contentShape(RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
        }
        .accessibilityLabel(Text("settings.sectionMenu.label", tableName: "Plinx"))
        .accessibilityValue(Text(selection.title))
        .accessibilityIdentifier("settings.sectionMenu")
        .padding(.horizontal, LayoutMetrics.pageMargin)
        .padding(.bottom, 8)
    }
}

/// iPhone, and iPad in compact width: the header and section menu, then the
/// current section's page.
struct PlinxSettingsPhoneShell: View {
    @Binding var selection: SettingsSection
    let sections: [SettingsSection]
    let onClose: (() -> Void)?

    var body: some View {
        NavigationStack {
            SettingsSectionPage(section: selection)
                .toolbar(.hidden, for: .navigationBar)
                .safeAreaInset(edge: .top, spacing: 0) {
                    VStack(spacing: 0) {
                        PlinxSettingsHeader(onClose: onClose)
                        SettingsSectionMenu(selection: $selection, sections: sections)
                    }
                    .background {
                        Color.appBackground.ignoresSafeArea(edges: .top)
                    }
                }
        }
    }
}

/// iPad in regular width: the sections as a sidebar and the selected section
/// in the detail column.
struct PlinxSettingsSplitShell: View {
    @Binding var selection: SettingsSection
    let sections: [SettingsSection]
    let onClose: (() -> Void)?

    @State private var columnVisibility: NavigationSplitViewVisibility = .all

    private var sidebarSelection: Binding<SettingsSection?> {
        Binding(
            get: { selection },
            set: { newValue in
                if let newValue {
                    selection = newValue
                }
            }
        )
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            List(selection: sidebarSelection) {
                ForEach(sections) { section in
                    Label(section.title, systemImage: section.symbol)
                        .font(.rowTitle)
                        .tag(section)
                        .accessibilityIdentifier(section.identifier)
                }
            }
            // On the list itself: applied around the header inset, it would
            // replace the Back button's identifier.
            .accessibilityIdentifier("settings.sidebar")
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)
            .background(Color.appBackground.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 0) {
                PlinxSettingsHeader(onClose: onClose)
            }
            .navigationSplitViewColumnWidth(min: 260, ideal: 300, max: 360)
        } detail: {
            NavigationStack {
                SettingsSectionPage(section: selection)
            }
            // A new section starts at its first page.
            .id(selection)
        }
        .navigationSplitViewStyle(.balanced)
        .onChange(of: columnVisibility) { _, visibility in
            // The sidebar is the only way between sections; keep it on screen.
            if visibility != .all {
                columnVisibility = .all
            }
        }
    }
}
#endif
