import PlinxUI
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// Seerr sections of the Discover page: rails under All, and the Movies and
// Shows chips. Every title comes from `DiscoverSeerr`, which reads only the
// profile's safe Seerr catalog; a title opens its Seerr title page, or, when
// it is already in the profile's library, that library page (Watch).
// ─────────────────────────────────────────────────────────────────────────────

/// Card geometry of Seerr posters: the same portrait rail cards as Home.
enum SeerrCardMetrics {
    static func width(sizeClass: UserInterfaceSizeClass?) -> CGFloat {
        LayoutMetrics.cardSize(for: .portrait, sizeClass: sizeClass).width
    }

    static var railSpacing: CGFloat {
        LayoutMetrics.railSpacing(for: .portrait)
    }
}

/// Opens a Seerr title: its library page when the profile can watch it, otherwise its Seerr title page.
@MainActor
struct SeerrTitleOpener {
    let seerr: DiscoverSeerr
    let coordinator: MainCoordinator

    func open(_ title: SeerrTitle) {
        if seerr.state(for: title) == .watch, let item = seerr.libraryItem(for: title.ref) {
            coordinator.showMediaDetail(item)
        } else {
            coordinator.showDiscover(.seerrTitle(title.ref))
        }
    }
}

/// One Seerr row as a rail, shown once it has enough titles (`DiscoverSeerr.minimumRowCount`).
struct SeerrRowSection: View {
    let seerr: DiscoverSeerr
    let row: SeerrDiscoverRow
    var kind: SeerrTitleRef.Kind?

    @EnvironmentObject private var coordinator: MainCoordinator
    #if !os(tvOS)
        @Environment(\.horizontalSizeClass) private var sizeClass
    #else
        private let sizeClass: UserInterfaceSizeClass? = nil
    #endif

    var body: some View {
        let titles = seerr.titles(in: row, kind: kind)
        if titles.count >= DiscoverSeerr.minimumRowCount {
            VStack(alignment: .leading, spacing: 12) {
                DiscoverSectionHeader(titleKey: SeerrRowCopy.titleKey(for: row, kind: kind)) {
                    #if !os(tvOS)
                        Button {
                            coordinator.showDiscover(.seerrRow(row))
                        } label: {
                            Text("discover.seeAll", tableName: "Plinx")
                        }
                        .buttonStyle(.plinx(.secondary, width: .fit))
                        .controlSize(.small)
                        .accessibilityIdentifier("discover.seerr.row.\(row.rawValue).seeAll")
                    #endif
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: SeerrCardMetrics.railSpacing) {
                        ForEach(titles) { title in
                            card(title)
                        }
                        #if os(tvOS)
                            seeAllCard
                        #endif
                    }
                    .padding(.horizontal, LayoutMetrics.pageMargin)
                    .padding(.vertical, PlinxCardMetrics.focusHalo)
                }
                .scrollClipDisabled()
                #if os(tvOS)
                    .focusSection()
                #endif
            }
            .accessibilityIdentifier("discover.seerr.row.\(row.rawValue)")
        }
    }

    private func card(_ title: SeerrTitle) -> some View {
        let width = SeerrCardMetrics.width(sizeClass: sizeClass)
        return SeerrTitleCard(model: seerr.cardModel(for: title, width: width), width: width) {
            SeerrTitleOpener(seerr: seerr, coordinator: coordinator).open(title)
        }
    }

    #if os(tvOS)
        /// Apple TV has no button in the section header: See all is the rail's last stop.
        private var seeAllCard: some View {
            Button {
                coordinator.showDiscover(.seerrRow(row))
            } label: {
                Label {
                    Text("discover.seeAll", tableName: "Plinx")
                } icon: {
                    Image(systemName: "chevron.right")
                }
            }
            .buttonStyle(.plinx(.secondary, width: .fit))
            .frame(maxHeight: .infinity, alignment: .center)
            .accessibilityIdentifier("discover.seerr.row.\(row.rawValue).seeAll")
        }
    #endif
}

/// A paged grid of one Seerr row: Movies, Shows and See all.
struct SeerrTitleGrid: View {
    let seerr: DiscoverSeerr
    let row: SeerrDiscoverRow
    var kind: SeerrTitleRef.Kind?

    @EnvironmentObject private var coordinator: MainCoordinator
    #if !os(tvOS)
        @Environment(\.horizontalSizeClass) private var sizeClass
    #else
        private let sizeClass: UserInterfaceSizeClass? = nil
    #endif

    var body: some View {
        let width = SeerrCardMetrics.width(sizeClass: sizeClass)
        let titles = seerr.titles(in: row, kind: kind)
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: width, maximum: width), spacing: SeerrCardMetrics.railSpacing)],
            alignment: .leading,
            spacing: SeerrCardMetrics.railSpacing + PlinxCardMetrics.focusHalo
        ) {
            ForEach(titles) { title in
                SeerrTitleCard(model: seerr.cardModel(for: title, width: width), width: width) {
                    SeerrTitleOpener(seerr: seerr, coordinator: coordinator).open(title)
                }
                .task {
                    // Reaching the last card reads the next page.
                    guard title.ref == titles.last?.ref else { return }
                    await seerr.loadMore(row)
                }
            }
        }
        .padding(.horizontal, LayoutMetrics.pageMargin)
        .padding(.vertical, PlinxCardMetrics.focusHalo)
        .accessibilityIdentifier("discover.seerr.grid.\(row.rawValue)")
        #if os(tvOS)
            .focusSection()
        #endif
    }
}

/// What the Movies or Shows chip shows: Trending and Coming soon of that kind, then a paged grid of the popular ones.
struct SeerrKindContent: View {
    let seerr: DiscoverSeerr
    let kind: SeerrTitleRef.Kind

    private var gridRow: SeerrDiscoverRow {
        kind == .movie ? .popularMovies : .popularShows
    }

    private var upcomingRow: SeerrDiscoverRow {
        kind == .movie ? .upcomingMovies : .upcomingShows
    }

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 28) {
            SeerrRowSection(seerr: seerr, row: .trending, kind: kind)
            SeerrRowSection(seerr: seerr, row: upcomingRow, kind: kind)
            DiscoverSectionHeader(titleKey: SeerrRowCopy.titleKey(for: gridRow, kind: kind))
            SeerrRowStateView(seerr: seerr, rows: [gridRow], kind: kind)
            SeerrTitleGrid(seerr: seerr, row: gridRow, kind: kind)
        }
        .task(id: kind) {
            await seerr.loadRows([gridRow, .trending, upcomingRow])
        }
    }
}

/// Loading, failure and nothing-to-show for Seerr rows, drawn once and only while none of them shows a title.
struct SeerrRowStateView: View {
    let seerr: DiscoverSeerr
    let rows: [SeerrDiscoverRow]
    var kind: SeerrTitleRef.Kind?

    var body: some View {
        let phases = rows.map(seerr.phase(of:))
        let hasTitles = rows.contains { !seerr.titles(in: $0, kind: kind).isEmpty }
        if !hasTitles {
            if phases.contains(where: { $0 == .loading || $0 == .idle }) {
                PlinxLoadingStateView(
                    role: .content,
                    label: LocalizedStringResource("discover.seerr.loading", table: "Plinx"),
                    accessibilityIdentifier: "discover.seerr.loading"
                )
                .frame(maxWidth: .infinity, minHeight: 200)
            } else if phases.allSatisfy({ $0 == .failed }) {
                PlinxStateView(
                    .error,
                    title: LocalizedStringResource("discover.seerr.error", table: "Plinx"),
                    message: LocalizedStringResource("discover.seerr.error.help", table: "Plinx"),
                    titleIdentifier: "discover.seerr.error"
                )
            } else {
                PlinxStateView(
                    .empty,
                    title: LocalizedStringResource("discover.seerr.empty", table: "Plinx"),
                    message: LocalizedStringResource("discover.seerr.empty.help", table: "Plinx"),
                    titleIdentifier: "discover.seerr.empty"
                )
            }
        }
    }
}

/// The titles of Seerr rows.
enum SeerrRowCopy {
    static func titleKey(for row: SeerrDiscoverRow, kind: SeerrTitleRef.Kind? = nil) -> String {
        switch row {
        case .trending:
            switch kind {
            case .movie: "discover.row.trendingMovies"
            case .tv: "discover.row.trendingShows"
            case nil: "discover.row.trending"
            }
        case .popularMovies: "discover.row.popularMovies"
        case .popularShows: "discover.row.popularShows"
        case .upcomingMovies: "discover.row.comingSoonMovies"
        case .upcomingShows: "discover.row.comingSoonShows"
        }
    }
}
