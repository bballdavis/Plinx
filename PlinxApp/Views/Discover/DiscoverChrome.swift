import PlinxUI
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// Discover chrome — the header and filter chips of the Discover page
// (docs/product/seerr-discover.md, layout (b)): one page of rows from every
// source, narrowed by chips. Chips for a missing source are not shown.
//
// Apple TV focus: Down from the shell header lands on the first chip, Down
// again on the first card; Up from the chips returns to the header through
// `onRequestShellNavigationFocus`.
// ─────────────────────────────────────────────────────────────────────────────

/// A filter chip of the Discover page.
enum DiscoverChip: String, CaseIterable, Hashable, Identifiable {
    case all
    case movies
    case shows
    case videos

    var id: Self {
        self
    }

    var titleKey: String {
        "discover.chip.\(rawValue)"
    }

    /// The Seerr kind a chip narrows to; `nil` for All and Videos.
    var seerrKind: SeerrTitleRef.Kind? {
        switch self {
        case .movies: .movie
        case .shows: .tv
        case .all, .videos: nil
        }
    }

    /// The chips for the sources the profile has. Without Seerr there are none: Discover is then the Youtarr page.
    static func available(hasSeerr: Bool, hasYoutarr: Bool) -> [DiscoverChip] {
        guard hasSeerr else { return [] }
        return hasYoutarr ? [.all, .movies, .shows, .videos] : [.all, .movies, .shows]
    }
}

/// Discover's title row: the page title, a search button that switches to the Search tab, and My asks.
struct DiscoverHeader: View {
    let onSearch: () -> Void

    @AppStorage(PlinxChromeButtonSizePreference.storageKey)
    private var chromeButtonSizeRaw = PlinxChromeButtonSizePreference.defaultValue.rawValue

    private var chromeButtonSize: PlinxChromeButtonSizePreference {
        PlinxChromeButtonSizePreference(rawValue: chromeButtonSizeRaw) ?? .defaultValue
    }

    var body: some View {
        HStack(spacing: 12) {
            Text("discover.title", tableName: "Plinx")
                .font(.tileTitle)
                .foregroundStyle(.textPrimary)
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 0)

            #if !os(tvOS)
                // Apple TV keeps Search in the shell header.
                Button(action: onSearch) {
                    PlinxChromeIconLabel(systemImage: "magnifyingglass", sizePreference: chromeButtonSize)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("discover.search", tableName: "Plinx"))
                .accessibilityIdentifier("discover.search")

                NavigationLink(value: DiscoverRoute.asks) {
                    PlinxChromeIconLabel(systemImage: "tray.full", sizePreference: chromeButtonSize)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("requests.myAsks.title", tableName: "Plinx"))
                .accessibilityIdentifier("discover.myAsks")
            #endif
        }
    }
}

/// The filter chips, and on Apple TV the My asks button at their end.
struct DiscoverChipBar: View {
    let chips: [DiscoverChip]
    @Binding var selection: DiscoverChip
    var onRequestShellNavigationFocus: () -> Void = {}
    var contentFocusRequest = 0

    #if os(tvOS)
        @FocusState private var focusedChip: DiscoverChip?
        @State private var focusGeneration = 0
    #endif

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: LayoutMetrics.chipSpacing) {
                ForEach(chips) { chip in
                    Button {
                        selection = chip
                    } label: {
                        Text(LocalizedStringKey(chip.titleKey), tableName: "Plinx")
                    }
                    .buttonStyle(.plinx(.chip(isSelected: selection == chip)))
                    .accessibilityIdentifier("discover.chip.\(chip.rawValue)")
                    #if os(tvOS)
                        .focused($focusedChip, equals: chip)
                    #endif
                }

                #if os(tvOS)
                    Spacer(minLength: 24)
                    NavigationLink(value: DiscoverRoute.asks) {
                        Label {
                            Text("requests.myAsks.title", tableName: "Plinx")
                        } icon: {
                            Image(systemName: "tray.full")
                        }
                    }
                    .buttonStyle(.plinx(.chip(isSelected: false)))
                    .accessibilityIdentifier("discover.myAsks")
                #endif
            }
            .padding(.horizontal, LayoutMetrics.pageMargin)
            .padding(.vertical, PlinxCardMetrics.focusHalo)
        }
        .scrollClipDisabled()
        #if os(tvOS)
            .focusSection()
            .onMoveCommand { direction in
                guard direction == .up else { return }
                focusGeneration &+= 1
                onRequestShellNavigationFocus()
            }
            .onChange(of: contentFocusRequest) { _, _ in
                // Down from the shell header lands on the selected chip.
                focusGeneration &+= 1
                let generation = focusGeneration
                Task { @MainActor in
                    await Task.yield()
                    guard generation == focusGeneration else { return }
                    focusedChip = selection
                }
            }
        #endif
    }
}

/// A section title on the Discover page, with an optional See all.
struct DiscoverSectionHeader<Trailing: View>: View {
    let titleKey: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(LocalizedStringKey(titleKey), tableName: "Plinx")
                .font(.sectionTitle)
                .foregroundStyle(.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.horizontal, LayoutMetrics.pageMargin)
    }
}

extension DiscoverSectionHeader where Trailing == EmptyView {
    init(titleKey: String) {
        self.titleKey = titleKey
        trailing = { EmptyView() }
    }
}
