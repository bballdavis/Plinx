import PlinxUI
import SwiftUI

// Restored from upstream Strimr (`32d0881:PlinxApp/Platform/tvOS/Settings/SettingsList.swift`)
// and drawn with the PlinxUI tokens and the Plinx settings row styles.

/// Eager, non-recycling rows give every control exactly one place in the focus tree.
/// In particular, no List cell wraps a separately focused Button or Toggle.
struct SettingsList<Content: View>: View {
    private let identifier: String?
    private let content: Content

    init(identifier: String? = nil, @ViewBuilder content: () -> Content) {
        self.identifier = identifier
        self.content = content()
    }

    var body: some View {
        SettingsScrollView {
            VStack(alignment: .leading, spacing: 32) {
                ForEach(sections: content) { section in
                    VStack(alignment: .leading, spacing: 16) {
                        if !section.header.isEmpty {
                            section.header
                                .font(.sectionTitle)
                                .foregroundStyle(.textSecondary)
                        }
                        VStack(alignment: .leading, spacing: 16) {
                            ForEach(subviews: section.content) { row in
                                row.frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        if !section.footer.isEmpty {
                            section.footer
                                .font(.facts)
                                .foregroundStyle(.textSecondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(SettingsListMetrics.contentInset)
        }
        .tint(.accentColor)
        .buttonStyle(PlinxSettingsListButtonStyle())
        .toggleStyle(PlinxSettingsToggleStyle())
        .modifier(PlinxSettingsOptionalIdentifier(identifier: identifier))
    }
}

enum SettingsListMetrics {
    /// Room around a page's rows inside its clipping scroll view for a focused row's ring and glow. The split's
    /// detail column lets the page reach past its edges by this much, so the rows line up with the column.
    static let contentInset: CGFloat = 24
}

/// Persist geometry rather than keeping hidden scroll/focus containers alive.
struct SettingsScrollView<Content: View>: View {
    @Environment(SettingsNavigation.self) private var navigation: SettingsNavigation?
    @Environment(\.settingsFocusContext) private var context
    @State private var position = ScrollPosition(edge: .top)
    @State private var requestedOffset: CGFloat?
    @State private var restoredPosition = false
    @State private var geometry: SettingsScrollGeometry?
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView {
            content()
        }
        .scrollPosition($position)
        .preference(
            key: SettingsScrollReadyKey.self,
            value: restoredPosition ? Set([context?.pageID].compactMap(\.self)) : []
        )
        .onAppear {
            guard requestedOffset == nil, let pageID = context?.pageID else { return }
            let offset = navigation?.scrollOffsets[pageID] ?? 0
            requestedOffset = offset
            position.scrollTo(y: offset)
            if let geometry {
                recordGeometry(geometry)
            }
        }
        .onScrollGeometryChange(for: SettingsScrollGeometry.self) { geometry in
            SettingsScrollGeometry(
                offset: max(0, geometry.contentOffset.y + geometry.contentInsets.top),
                maximumOffset: max(
                    0,
                    geometry.contentSize.height + geometry.contentInsets.top + geometry.contentInsets.bottom
                        - geometry.containerSize.height
                )
            )
        } action: { _, geometry in
            self.geometry = geometry
            recordGeometry(geometry)
        }
    }

    private func recordGeometry(_ geometry: SettingsScrollGeometry) {
        guard let navigation, let pageID = context?.pageID, pageID == navigation.pageID,
              let requestedOffset else { return }
        if !restoredPosition {
            let destination = min(requestedOffset, geometry.maximumOffset)
            guard abs(geometry.offset - destination) < 1 else { return }
            restoredPosition = true
        }
        // Ignore teardown geometry and the initial zero offset while restoring an old page.
        navigation.scrollOffsets[pageID] = geometry.offset
    }
}

private struct SettingsScrollGeometry: Equatable {
    let offset: CGFloat
    let maximumOffset: CGFloat
}
