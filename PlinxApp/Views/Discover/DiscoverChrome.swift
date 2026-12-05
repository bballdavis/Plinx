import PlinxUI
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// Discover chrome — the header, filter chips and section titles of the
// Discover page (docs/product/seerr-discover.md, layout (b)): one page of rows
// from every source, narrowed by chips. Chips for a missing source are not
// shown. A section title with a chevron opens the section's own page.
//
// Apple TV focus: Down from the shell header lands on the first chip, Down
// again on the first card; Up from the chips returns to the header through
// `onRequestShellNavigationFocus`.
//
// Apple TV layout: the chips, section titles, the first card of every rail,
// grids and fields start on the content edge (`LayoutMetrics.tvContentEdgeInset`,
// the safe area's edge), and full-width fields end on it
// (`DiscoverContentInsets`).
// ─────────────────────────────────────────────────────────────────────────────

/// The side inset of Discover's chips, section titles, rails, grids and fields, which Search's field and sections
/// share. On iPhone and iPad it is the page margin. On Apple TV it is zero: these views sit inside the safe area, whose
/// edges are the content edge (`LayoutMetrics.tvContentEdgeInset`), so a title, a chip, a field or a rail's first card
/// starts on it and a full-width field ends on it. Rails still run on past the trailing edge, and focus rings and
/// focus-scaled cards reach past both. Another page that shows `DiscoverSectionHeader` or `SeerrTitleGrid` (a See all
/// page, the Seerr title page) lays them on the same edge: inside the safe area with no inset of its own, or padded by
/// `tvContentEdgeInset` where it ignores the safe area.
enum DiscoverContentInsets {
    static var horizontal: CGFloat {
        #if os(tvOS)
            0
        #else
            LayoutMetrics.pageMargin
        #endif
    }
}

extension View {
    /// Pads a Discover title, chip row, rail, grid or field to the content edges (`DiscoverContentInsets`).
    func discoverContentInsets() -> some View {
        padding(.horizontal, DiscoverContentInsets.horizontal)
    }
}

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

    /// The Seerr kind a chip narrows to; `nil` for All and Youtarr (`videos`, the Youtarr chip).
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

#if !os(tvOS)
/// Discover's title row: the page title, a search button that switches to the Search tab, and My asks. iPhone and
/// iPad only: Apple TV names the page in its shell header.
struct DiscoverHeader: View {
    let onSearch: () -> Void

    var body: some View {
        PlinxPageHeader {
            PlinxPageTitle(Text("discover.title", tableName: "Plinx"), role: .tab)
        } trailing: {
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
        }
    }

    @AppStorage(PlinxChromeButtonSizePreference.storageKey)
    private var chromeButtonSizeRaw = PlinxChromeButtonSizePreference.defaultValue.rawValue

    private var chromeButtonSize: PlinxChromeButtonSizePreference {
        PlinxChromeButtonSizePreference(rawValue: chromeButtonSizeRaw) ?? .defaultValue
    }
}
#endif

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
            .discoverContentInsets()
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

/// Where a Discover section's See all goes: the page of everything in the section.
enum DiscoverSeeAll {
    /// Runs an action, such as `MainCoordinator.showDiscover(_:)`, which refuses Seerr pages while Seerr's kid flow is
    /// off.
    case action(() -> Void)
    /// Pushes a Discover page on the stack the section is in.
    case route(DiscoverRoute)
}

/// A section title on the Discover page. With a See all, on iPhone and iPad the title and a chevron are one button
/// that opens the section's page; Apple TV keeps the title plain and ends the rail with a `DiscoverSeeAllCard`, since a
/// title there takes no focus.
struct DiscoverSectionHeader: View {
    let titleKey: String
    var seeAll: DiscoverSeeAll?
    /// The identifier of the See all button.
    var seeAllIdentifier: String?

    init(titleKey: String, seeAll: DiscoverSeeAll? = nil, seeAllIdentifier: String? = nil) {
        self.titleKey = titleKey
        self.seeAll = seeAll
        self.seeAllIdentifier = seeAllIdentifier
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .discoverContentInsets()
    }

    @ViewBuilder
    private var content: some View {
        #if os(tvOS)
            title
        #else
            if let seeAll {
                DiscoverSeeAllControl(seeAll: seeAll) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        title
                        Image(systemName: "chevron.right")
                            .font(.rowTitle.weight(.bold))
                            .foregroundStyle(.textPrimary)
                    }
                    // A larger target than the text alone, without moving the title.
                    .contentShape(Rectangle().inset(by: -10))
                }
                .buttonStyle(.plain)
                // VoiceOver reads the section's name as a heading; See all is the hint.
                .accessibilityLabel(Text(LocalizedStringKey(titleKey), tableName: "Plinx"))
                .accessibilityHint(Text("discover.seeAll", tableName: "Plinx"))
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(seeAllIdentifier ?? "")
            } else {
                title
            }
        #endif
    }

    private var title: some View {
        Text(LocalizedStringKey(titleKey), tableName: "Plinx")
            .font(.sectionTitle)
            .foregroundStyle(.textPrimary)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A See all as a button or a navigation link, styled by its caller.
struct DiscoverSeeAllControl<Label: View>: View {
    let seeAll: DiscoverSeeAll
    @ViewBuilder let label: () -> Label

    var body: some View {
        switch seeAll {
        case let .action(action):
            Button(action: action, label: label)
        case let .route(route):
            NavigationLink(value: route, label: label)
        }
    }
}

#if os(tvOS)
    /// Apple TV's See all: the last stop of a rail, since a section title there takes no focus. It is PlinxUI's
    /// `PlinxSeeAllCard`, as large as the rail's card artwork, standing where the next card would.
    struct DiscoverSeeAllCard: View {
        let seeAll: DiscoverSeeAll
        /// The row's title, which VoiceOver reads for the card; See all is the hint, as on Library's rails.
        let rowTitleKey: String
        let accessibilityIdentifier: String
        /// The artwork size of the rail's cards (`PlinxSeeAllCard.artworkSize(shape:width:artworkHeight:)`).
        let artworkSize: CGSize

        var body: some View {
            switch seeAll {
            case let .action(action):
                PlinxSeeAllCard(
                    artworkSize: artworkSize,
                    title: title,
                    accessibilityIdentifier: accessibilityIdentifier,
                    action: action
                )
                .accessibilityLabel(rowTitle)
                .accessibilityHint(title)
            case let .route(route):
                NavigationLink(value: route) {
                    PlinxSeeAllCardFace(artworkSize: artworkSize, title: title)
                }
                .plinxSeeAllCardStyle()
                .accessibilityLabel(rowTitle)
                .accessibilityHint(title)
                .accessibilityIdentifier(accessibilityIdentifier)
            }
        }

        private var rowTitle: Text {
            Text(LocalizedStringKey(rowTitleKey), tableName: "Plinx")
        }

        private var title: Text {
            Text("discover.seeAll", tableName: "Plinx")
        }
    }
#endif
