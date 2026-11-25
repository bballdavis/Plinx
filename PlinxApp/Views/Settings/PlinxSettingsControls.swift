import PlinxUI
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// Shared controls for parent-only Settings subpages.
//
// iPhone and iPad use native grouped-list controls. Apple TV never shows the
// native picker or toggle plates: a choice pushes a Plinx-styled list, and
// toggles take `PlinxSettingsToggleStyle` from `plinxSettingsChrome()`, so
// every focusable row keeps the Settings focus treatment.
// ─────────────────────────────────────────────────────────────────────────────

/// One setting chosen from a short list of values.
struct PlinxSettingsChoice<Value: Hashable>: View {
    private let title: Text
    private let systemImage: String?
    private let options: [Value]
    @Binding private var selection: Value
    private let optionLabel: (Value) -> Text

    init(
        _ title: Text,
        systemImage: String? = nil,
        selection: Binding<Value>,
        options: [Value],
        optionLabel: @escaping (Value) -> Text
    ) {
        self.title = title
        self.systemImage = systemImage
        _selection = selection
        self.options = options
        self.optionLabel = optionLabel
    }

    var body: some View {
        #if os(tvOS)
        NavigationLink {
            PlinxSettingsChoiceList(
                title: title,
                options: options,
                selection: $selection,
                optionLabel: optionLabel
            )
        } label: {
            HStack(spacing: 18) {
                label
                Spacer(minLength: 18)
                optionLabel(selection)
                    .foregroundStyle(.white.opacity(0.78))
                    .lineLimit(1)
                Image(systemName: "chevron.right")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
        .plinxSettingsListButton()
        #else
        Picker(selection: $selection) {
            ForEach(options, id: \.self) { option in
                optionLabel(option).tag(option)
            }
        } label: {
            label
        }
        .pickerStyle(.menu)
        #endif
    }

    @ViewBuilder
    private var label: some View {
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
}

#if os(tvOS)
/// The values of a `PlinxSettingsChoice`, one focusable row each. Choosing a
/// value keeps the page open, like the rating chooser; Menu goes back.
private struct PlinxSettingsChoiceList<Value: Hashable>: View {
    let title: Text
    let options: [Value]
    @Binding var selection: Value
    let optionLabel: (Value) -> Text

    @FocusState private var focusedIndex: Int?

    var body: some View {
        List {
            Section {
                ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                    let isSelected = option == selection
                    Button {
                        selection = option
                    } label: {
                        HStack(spacing: 18) {
                            optionLabel(option)
                            Spacer(minLength: 18)
                            if isSelected {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 28, weight: .bold))
                                    .foregroundStyle(Color.accentColor)
                            }
                        }
                    }
                    .plinxSettingsListButton(isSelected: isSelected)
                    .focused($focusedIndex, equals: index)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            } header: {
                title
            }
        }
        .plinxSettingsListPage(title: title)
        .onAppear {
            focusedIndex = options.firstIndex(of: selection) ?? 0
        }
    }
}
#endif

/// A switch with an optional explanation underneath.
struct PlinxSettingsToggle: View {
    private let title: Text
    private let systemImage: String?
    @Binding private var isOn: Bool
    private let description: Text?

    init(_ title: Text, systemImage: String? = nil, isOn: Binding<Bool>, description: Text? = nil) {
        self.title = title
        self.systemImage = systemImage
        _isOn = isOn
        self.description = description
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
            .plinxSettingsSingleSurfaceRow()
            #endif

            if let description {
                description
                    .font(descriptionFont)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    #if os(tvOS)
                    .padding(.horizontal, 22)
                    #endif
            }
        }
        #if os(tvOS)
        .listRowBackground(Color.clear)
        #endif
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
        .system(size: 22)
        #else
        .footnote
        #endif
    }
}

/// One page of Settings: a section's first page or a page pushed from it.
///
/// iPhone and iPad draw it as a grouped list with the page title in the
/// navigation bar. Every section and subpage is built from `Section`s inside
/// this container, so the three layouts render the same content.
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
        List {
            content
        }
        .plinxSettingsListPage(title: title)
        .modifier(PlinxSettingsOptionalIdentifier(identifier: identifier))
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
        NavigationLink {
            destination()
        } label: {
            PlinxSettingsRowLabel(title, systemImage: systemImage, value: value, showsChevron: Self.drawsChevron)
        }
        #if os(tvOS)
        .plinxSettingsListButton()
        #endif
        .modifier(PlinxSettingsOptionalIdentifier(identifier: identifier))
    }

    /// iPhone and iPad lists add their own disclosure indicator.
    private static var drawsChevron: Bool {
        #if os(tvOS)
        true
        #else
        false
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
    /// Grouped-list page treatment shared by Plinx Settings subpages.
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
    }
}
