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

/// One Seerr row as a rail: a placeholder while the row reads, the rail once it has enough titles
/// (`DiscoverSeerr.minimumRowCount`), and nothing once it finished with fewer.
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
        DiscoverExpectedSection(
            presence: seerr.presence(of: row, kind: kind),
            placeholder: DiscoverRailPlaceholder(
                titleKey: SeerrRowCopy.titleKey(for: row, kind: kind),
                shape: .poster,
                cardWidth: SeerrCardMetrics.width(sizeClass: sizeClass),
                spacing: SeerrCardMetrics.railSpacing
            ),
            placeholderIdentifier: "discover.seerr.row.\(row.rawValue).loading"
        ) {
            rail(seerr.titles(in: row, kind: kind))
        }
    }

    private func rail(_ titles: [SeerrTitle]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            DiscoverSectionHeader(
                titleKey: SeerrRowCopy.titleKey(for: row, kind: kind),
                seeAll: seeAll,
                seeAllIdentifier: seeAllIdentifier
            )
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: SeerrCardMetrics.railSpacing) {
                    ForEach(titles) { title in
                        card(title)
                    }
                    #if os(tvOS)
                        DiscoverSeeAllCard(seeAll: seeAll, accessibilityIdentifier: seeAllIdentifier)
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
        // A container, so the row's identifier names the section without replacing its title button's.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("discover.seerr.row.\(row.rawValue)")
    }

    private func card(_ title: SeerrTitle) -> some View {
        let width = SeerrCardMetrics.width(sizeClass: sizeClass)
        return SeerrTitleCard(model: seerr.cardModel(for: title, width: width), width: width) {
            SeerrTitleOpener(seerr: seerr, coordinator: coordinator).open(title)
        }
    }

    /// The row's page, through the coordinator, which refuses Seerr pages while Seerr's kid flow is off.
    private var seeAll: DiscoverSeeAll {
        .action { coordinator.showDiscover(.seerrRow(row)) }
    }

    private var seeAllIdentifier: String {
        "discover.seerr.row.\(row.rawValue).seeAll"
    }
}

/// A paged grid of one Seerr row: Movies, Shows and See all. Card placeholders hold its place while its first page
/// reads.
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
            if titles.isEmpty, seerr.phase(of: row).isPending {
                ForEach(0 ..< Self.placeholderCount, id: \.self) { _ in
                    PlinxMediaCard.placeholder(shape: .poster, width: width)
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

    private static let placeholderCount = 12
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
            SeerrRowStateView(seerr: seerr, rows: [gridRow], kind: kind, minimumCount: 1)
            SeerrTitleGrid(seerr: seerr, row: gridRow, kind: kind)
        }
        .discoverSectionsSettle([.trending, upcomingRow].map { seerr.presence(of: $0, kind: kind) })
        .task(id: kind) {
            await seerr.loadRows([gridRow, .trending, upcomingRow])
        }
    }
}

/// Failure and nothing-to-show for Seerr rows, drawn once and only when every row has finished reading and none shows.
/// While a row reads, its placeholder rail or grid stands in for it.
struct SeerrRowStateView: View {
    let seerr: DiscoverSeerr
    let rows: [SeerrDiscoverRow]
    var kind: SeerrTitleRef.Kind?
    /// Titles a row needs to show: four for a rail under All (`DiscoverSeerr.minimumRowCount`), one for a grid.
    let minimumCount: Int

    var body: some View {
        switch seerr.shortfall(of: rows, kind: kind, minimumCount: minimumCount) {
        case .failed:
            PlinxStateView(
                .error,
                title: LocalizedStringResource("discover.seerr.error", table: "Plinx"),
                message: LocalizedStringResource("discover.seerr.error.help", table: "Plinx"),
                titleIdentifier: "discover.seerr.error"
            )
        case .empty:
            PlinxStateView(
                .empty,
                title: LocalizedStringResource("discover.seerr.empty", table: "Plinx"),
                message: LocalizedStringResource("discover.seerr.empty.help", table: "Plinx"),
                titleIdentifier: "discover.seerr.empty"
            )
        case nil:
            EmptyView()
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
