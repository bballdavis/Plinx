import PlinxUI
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// Shared building blocks of the Settings pages.
//
// iPhone and iPad use native grouped-list controls: a page is a List, a link
// is a NavigationLink and a choice is a menu Picker. Apple TV renders the same
// pages in the split layout (Platform/tvOS/Settings): a page is the eager
// `SettingsList`, a link and a choice push a page with `SettingsNavigation`,
// and every control registers with the settings focus system
// (`plinxSettingsFocus`), so the detail column focuses the first control when a
// page opens and restores the last one when it comes back. Apple TV never shows
// the native picker or toggle plates; rows take the Plinx settings row styles.
// ─────────────────────────────────────────────────────────────────────────────

/// One page of Settings: a section's first page or a page pushed from it.
///
/// Every section and subpage is built from `Section`s inside this container,
/// so the three layouts render the same content.
struct PlinxSettingsPage<Content: View>: View {
    private let title: Text
    private let identifier: String?
    private let content: Content

    init(_ title: Text, identifier: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.identifier = identifier
        self.content = content()
    }

    var body: some View {
        #if os(tvOS)
        // The split layout's header shows the title and the breadcrumb.
        SettingsList(identifier: identifier) {
            content
        }
        #else
        List {
            content
        }
        .plinxSettingsListPage(title: title)
        .modifier(PlinxSettingsOptionalIdentifier(identifier: identifier))
        #endif
    }
}

/// A row that opens another Settings page. The label carries an optional
/// current value on its trailing side, like "4 of 5 shown".
struct PlinxSettingsLink<Destination: View>: View {
    private let title: Text
    private let systemImage: String?
    private let value: Text?
    private let identifier: String?
    private let destination: () -> Destination
    #if os(tvOS)
    @Environment(SettingsNavigation.self) private var navigation: SettingsNavigation?
    @State private var fallbackFocusID = UUID().uuidString
    #endif

    init(
        _ title: Text,
        systemImage: String? = nil,
        value: Text? = nil,
        identifier: String? = nil,
        @ViewBuilder destination: @escaping () -> Destination
    ) {
        self.title = title
        self.systemImage = systemImage
        self.value = value
        self.identifier = identifier
        self.destination = destination
    }

    var body: some View {
        #if os(tvOS)
        Group {
            if let navigation {
                Button {
                    navigation.push(title, content: destination)
                } label: {
                    PlinxSettingsRowLabel(title, systemImage: systemImage, value: value, showsChevron: true)
                }
            } else {
                NavigationLink {
                    destination()
                } label: {
                    PlinxSettingsRowLabel(title, systemImage: systemImage, value: value, showsChevron: true)
                }
            }
        }
        .plinxSettingsListButton()
        .settingsFocus(identifier ?? fallbackFocusID)
        .modifier(PlinxSettingsOptionalIdentifier(identifier: identifier))
        #else
        NavigationLink {
            destination()
        } label: {
            // The list adds its own disclosure indicator.
            PlinxSettingsRowLabel(title, systemImage: systemImage, value: value)
        }
        .modifier(PlinxSettingsOptionalIdentifier(identifier: identifier))
        #endif
    }
}

/// A row with its own label (a poster and two lines, say) that opens another
/// Settings page. `title` names the pushed page in the Apple TV breadcrumb.
struct PlinxSettingsCustomLink<Label: View, Destination: View>: View {
    private let title: Text
    private let identifier: String
    private let label: () -> Label
    private let destination: () -> Destination
    #if os(tvOS)
    @Environment(SettingsNavigation.self) private var navigation: SettingsNavigation?
    #endif

    init(
        _ title: Text,
        identifier: String,
        @ViewBuilder destination: @escaping () -> Destination,
        @ViewBuilder label: @escaping () -> Label
    ) {
        self.title = title
        self.identifier = identifier
        self.destination = destination
        self.label = label
    }

    var body: some View {
        #if os(tvOS)
        Group {
            if let navigation {
                Button {
                    navigation.push(title, content: destination)
                } label: {
                    row
                }
            } else {
                NavigationLink {
                    destination()
                } label: {
                    row
                }
            }
        }
        .plinxSettingsListButton()
        .settingsFocus(identifier)
        .accessibilityIdentifier(identifier)
        #else
        NavigationLink {
            destination()
        } label: {
            label()
        }
        .accessibilityIdentifier(identifier)
        #endif
    }

    #if os(tvOS)
    private var row: some View {
        HStack(spacing: PlinxSettingsMetrics.rowSpacing) {
            label()
            Spacer(minLength: PlinxSettingsMetrics.rowSpacing)
            Image(systemName: "chevron.right")
                .font(.cardMetadata.weight(.bold))
                .foregroundStyle(.textTertiary)
        }
    }
    #endif
}

/// One setting chosen from a short list of values: a menu on iPhone and iPad,
/// a page of options on Apple TV (upstream's `SettingsPicker`).
struct PlinxSettingsChoice<Value: Hashable>: View {
    private let title: Text
    private let systemImage: String?
    private let options: [Value]
    @Binding private var selection: Value
    private let identifier: String?
    private let optionIdentifier: ((Value) -> String)?
    private let pageIdentifier: String?
    private let optionLabel: (Value) -> Text
    #if os(tvOS)
    @Environment(SettingsNavigation.self) private var navigation: SettingsNavigation?
    @State private var fallbackFocusID = UUID().uuidString
    #endif

    init(
        _ title: Text,
        systemImage: String? = nil,
        selection: Binding<Value>,
        options: [Value],
        identifier: String? = nil,
        optionIdentifier: ((Value) -> String)? = nil,
        pageIdentifier: String? = nil,
        optionLabel: @escaping (Value) -> Text
    ) {
        self.title = title
        self.systemImage = systemImage
        _selection = selection
        self.options = options
        self.identifier = identifier
        self.optionIdentifier = optionIdentifier
        self.pageIdentifier = pageIdentifier
        self.optionLabel = optionLabel
    }

    var body: some View {
        #if os(tvOS)
        Button {
            navigation?.push(title) {
                SettingsOptionsView(
                    selection: $selection,
                    options: options,
                    optionIdentifier: optionIdentifier,
                    pageIdentifier: pageIdentifier,
                    optionTitle: optionLabel
                )
            }
        } label: {
            PlinxSettingsRowLabel(title, systemImage: systemImage, value: optionLabel(selection), showsChevron: true)
        }
        .plinxSettingsListButton()
        .settingsFocus(identifier ?? fallbackFocusID)
        .modifier(PlinxSettingsOptionalIdentifier(identifier: identifier))
        #else
        Picker(selection: $selection) {
            ForEach(options, id: \.self) { option in
                optionLabel(option).tag(option)
            }
        } label: {
            if let systemImage {
                Label {
                    title
                } icon: {
                    Image(systemName: systemImage)
                }
            } else {
                title
            }
        }
        .pickerStyle(.menu)
        .modifier(PlinxSettingsOptionalIdentifier(identifier: identifier))
        #endif
    }
}

/// A switch with an optional explanation underneath.
struct PlinxSettingsToggle: View {
    private let title: Text
    private let systemImage: String?
    @Binding private var isOn: Bool
    private let description: Text?
    private let identifier: String?
    #if os(tvOS)
    @State private var fallbackFocusID = UUID().uuidString
    #endif

    init(
        _ title: Text,
        systemImage: String? = nil,
        isOn: Binding<Bool>,
        description: Text? = nil,
        identifier: String? = nil
    ) {
        self.title = title
        self.systemImage = systemImage
        _isOn = isOn
        self.description = description
        self.identifier = identifier
    }

    var body: some View {
        VStack(alignment: .leading, spacing: descriptionSpacing) {
            Toggle(isOn: $isOn) {
                if let systemImage {
                    Label {
                        title
                    } icon: {
                        Image(systemName: systemImage)
                    }
                } else {
                    title
                }
            }
            #if os(tvOS)
            .toggleStyle(PlinxSettingsToggleStyle())
            .settingsFocus(identifier ?? fallbackFocusID)
            #endif
            .modifier(PlinxSettingsOptionalIdentifier(identifier: identifier))

            if let description {
                description
                    .font(descriptionFont)
                    .foregroundStyle(.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    #if os(tvOS)
                    .padding(.horizontal, PlinxSettingsRowPlate.horizontalPadding)
                    #endif
            }
        }
    }

    private var descriptionSpacing: CGFloat {
        #if os(tvOS)
        10
        #else
        6
        #endif
    }

    private var descriptionFont: Font {
        #if os(tvOS)
        .cardMetadata
        #else
        .footnote
        #endif
    }
}

/// Title, optional symbol and optional trailing value of a Settings row.
struct PlinxSettingsRowLabel: View {
    private let title: Text
    private let systemImage: String?
    private let value: Text?
    private let showsChevron: Bool

    init(_ title: Text, systemImage: String? = nil, value: Text? = nil, showsChevron: Bool = false) {
        self.title = title
        self.systemImage = systemImage
        self.value = value
        self.showsChevron = showsChevron
    }

    var body: some View {
        HStack(spacing: PlinxSettingsMetrics.rowSpacing) {
            if let systemImage {
                Label {
                    title
                } icon: {
                    Image(systemName: systemImage)
                }
            } else {
                title
            }
            Spacer(minLength: PlinxSettingsMetrics.rowSpacing)
            if let value {
                value
                    .foregroundStyle(.textSecondary)
                    .lineLimit(1)
            }
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.cardMetadata.weight(.bold))
                    .foregroundStyle(.textTertiary)
            }
        }
    }
}

extension View {
    /// A button row of a Settings page: the Settings focus surface on Apple
    /// TV, registered with the settings focus system under `focusID`; the
    /// list's own row on iPhone and iPad.
    @ViewBuilder
    func plinxSettingsRowButton(focusID: String? = nil) -> some View {
        #if os(tvOS)
        if let focusID {
            plinxSettingsListButton()
                .settingsFocus(focusID)
        } else {
            plinxSettingsListButton()
        }
        #else
        self
        #endif
    }

    /// A Settings row whose own controls take focus, such as a stepper's minus
    /// and plus: on Apple TV it stands on the same plate, at the same height and
    /// inset, as a button row (`PlinxSettingsRowPlate`), and the plate itself
    /// never takes focus. Does nothing on iPhone and iPad.
    @ViewBuilder
    func plinxSettingsControlRow() -> some View {
        #if os(tvOS)
        modifier(PlinxSettingsRowPlate())
        #else
        self
        #endif
    }

    /// Registers a control with the Apple TV settings focus system, so the
    /// detail column can focus it when a page opens and restore it when the
    /// page comes back. Does nothing on iPhone and iPad.
    @ViewBuilder
    func plinxSettingsFocus(_ id: String, isDefault: Bool = false, exitsLeft: Bool = true) -> some View {
        #if os(tvOS)
        settingsFocus(id, isDefault: isDefault, exitsLeft: exitsLeft)
        #else
        self
        #endif
    }
}

/// Spacing shared by Settings rows on every platform.
enum PlinxSettingsMetrics {
    static var rowSpacing: CGFloat {
        #if os(tvOS)
        18
        #else
        12
        #endif
    }
}

/// Applies an accessibility identifier only when one is given.
struct PlinxSettingsOptionalIdentifier: ViewModifier {
    let identifier: String?

    func body(content: Content) -> some View {
        if let identifier {
            content.accessibilityIdentifier(identifier)
        } else {
            content
        }
    }
}

extension View {
    /// Grouped-list treatment of a Settings page on iPhone and iPad, and of a
    /// screen pushed or presented outside the Apple TV split.
    func plinxSettingsListPage(title: Text) -> some View {
        navigationTitle(title)
            #if os(tvOS)
            .listStyle(.plain)
            #else
            .navigationBarTitleDisplayMode(.large)
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            #endif
            .background(Color.appBackground.ignoresSafeArea())
            .plinxSettingsChrome()
            .plinxNavigationBarNeverMinimizes()
    }
}
