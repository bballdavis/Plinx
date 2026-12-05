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

    /// The poster artwork of a card `width` wide, which a rail's See all card matches.
    static func artworkSize(width: CGFloat) -> CGSize {
        PlinxSeeAllCard.artworkSize(shape: .poster, width: width)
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
                spacing: SeerrCardMetrics.railSpacing,
                labels: .seerrTitle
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
                        DiscoverSeeAllCard(
                            seeAll: seeAll,
                            rowTitleKey: SeerrRowCopy.titleKey(for: row, kind: kind),
                            accessibilityIdentifier: seeAllIdentifier,
                            artworkSize: SeerrCardMetrics.artworkSize(width: SeerrCardMetrics.width(sizeClass: sizeClass))
                        )
                    #endif
                }
                .discoverContentInsets()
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

/// A paged grid of one Seerr row: the Movies and Shows chips' popular titles, and a row's See all page
/// (`SeerrRowPage`). Card placeholders hold its place while its first page reads.
///
/// On Apple TV it spans the width between the content edges (`PlinxTVPageGrid`: as many columns of the rail's poster
/// width and gap as fit, widened to fill it), with the rails' room for the focus scale between its rows. It leaves the
/// room above and below to its container: a pushed page's scroll view leaves its own, and the chips' content pads the
/// grid as it pads its rails. Its first title is marked, so the See all page focuses it when it appears
/// (`plinxTVPageFirstItem(_:)`, which does nothing on the Discover page).
struct SeerrTitleGrid: View {
    let seerr: DiscoverSeerr
    let row: SeerrDiscoverRow
    var kind: SeerrTitleRef.Kind?

    @EnvironmentObject private var coordinator: MainCoordinator
    #if !os(tvOS)
        @Environment(\.horizontalSizeClass) private var sizeClass
    #endif

    var body: some View {
        let titles = seerr.titles(in: row, kind: kind)
        #if os(tvOS)
            PlinxTVPageGrid(layout: .portrait) { width in
                cards(titles, width: width)
            }
            .accessibilityIdentifier("discover.seerr.grid.\(row.rawValue)")
            .focusSection()
        #else
            let width = SeerrCardMetrics.width(sizeClass: sizeClass)
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: width, maximum: width), spacing: SeerrCardMetrics.railSpacing)],
                alignment: .leading,
                spacing: SeerrCardMetrics.railSpacing + PlinxCardMetrics.focusHalo
            ) {
                cards(titles, width: width)
            }
            .discoverContentInsets()
            .padding(.vertical, PlinxCardMetrics.focusHalo)
            .accessibilityIdentifier("discover.seerr.grid.\(row.rawValue)")
        #endif
    }

    @ViewBuilder
    private func cards(_ titles: [SeerrTitle], width: CGFloat) -> some View {
        ForEach(titles) { title in
            SeerrTitleCard(model: seerr.cardModel(for: title, width: width), width: width) {
                SeerrTitleOpener(seerr: seerr, coordinator: coordinator).open(title)
            }
            .plinxTVPageFirstItem(title.ref == titles.first?.ref)
            .task {
                // Reaching the last card reads the next page.
                guard title.ref == titles.last?.ref else { return }
                await seerr.loadMore(row)
            }
        }
        if titles.isEmpty, seerr.phase(of: row).isPending {
            ForEach(0 ..< Self.placeholderCount, id: \.self) { _ in
                DiscoverRailPlaceholder.CardLabels.seerrTitle.cardPlaceholder(shape: .poster, width: width)
            }
        }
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
            #if os(tvOS)
                // Room above and below for the focus scale, as the rails above leave inside their scroll views.
                .padding(.vertical, PlinxCardMetrics.focusHalo)
            #endif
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
