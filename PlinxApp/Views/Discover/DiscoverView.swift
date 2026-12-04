import PlinxUI
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// The Discover page (docs/product/seerr-discover.md, layout (b))
// ─────────────────────────────────────────────────────────────────────────────
//
// One scrolling page of rows from every source, narrowed by chips:
//
//   All      New Videos (Youtarr), Popular Movies, Popular Shows, Browse
//            Channels (Youtarr), Trending, Coming Soon, All Videos (Youtarr)
//   Movies   Trending and Coming Soon movies, then a paged grid
//   Shows    Trending and Coming Soon shows, then a paged grid
//   Youtarr  the Youtarr videos; the Search tab searches them with the
//            library and Seerr (unified search, step 6)
//
// Every rail is a row that scrolls sideways; its title, with a chevron, opens
// the page of everything in it (`DiscoverSectionPage`).
//
// With Youtarr, `YoutarrExploreView` hosts the page and supplies its sections;
// with Seerr alone, `SeerrDiscoverPage` does. Without Seerr (the kid flow off,
// or no working Seerr link) Discover is the Youtarr page as before and shows
// nothing from Seerr.
//
// ─────────────────────────────────────────────────────────────────────────────

/// The All chip: Seerr rails between the Youtarr sections. Each holds its place with a placeholder rail while it reads,
/// shows once it has four titles, and is dropped when it finishes with fewer (`DiscoverExpectedSection`).
struct DiscoverAllContent<NewVideos: View, Channels: View, AllVideos: View>: View {
    let seerr: DiscoverSeerr
    @ViewBuilder let newVideos: () -> NewVideos
    @ViewBuilder let channels: () -> Channels
    @ViewBuilder let allVideos: () -> AllVideos

    static var rows: [SeerrDiscoverRow] {
        [.popularMovies, .popularShows, .trending, .upcomingMovies]
    }

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 28) {
            newVideos()
            SeerrRowSection(seerr: seerr, row: .popularMovies)
            SeerrRowSection(seerr: seerr, row: .popularShows)
            channels()
            SeerrRowSection(seerr: seerr, row: .trending)
            SeerrRowSection(seerr: seerr, row: .upcomingMovies)
            allVideos()
        }
        .discoverSectionsSettle(Self.rows.map { seerr.presence(of: $0) })
        .task {
            await seerr.loadRows(Self.rows)
        }
    }
}

/// Discover with Seerr and no Youtarr.
struct SeerrDiscoverPage: View {
    let seerr: DiscoverSeerr
    var onSearch: () -> Void = {}
    var onRequestShellNavigationFocus: () -> Void = {}
    var contentFocusRequest = 0

    @State private var chip: DiscoverChip = .all

    var body: some View {
        ZStack {
            PlinxAmbientBackground()
                .accessibilityIdentifier("discover.screen")

            VStack(alignment: .leading, spacing: 0) {
                DiscoverPageTop(
                    chips: DiscoverChip.available(hasSeerr: true, hasYoutarr: false),
                    chip: $chip,
                    onSearch: onSearch,
                    onRequestShellNavigationFocus: onRequestShellNavigationFocus,
                    contentFocusRequest: contentFocusRequest
                )

                ScrollView {
                    switch chip {
                    case .movies, .shows:
                        SeerrKindContent(seerr: seerr, kind: chip.seerrKind ?? .movie)
                            .padding(.vertical, 16)
                    case .all, .videos:
                        VStack(alignment: .leading, spacing: 28) {
                            DiscoverAllContent(
                                seerr: seerr,
                                newVideos: { EmptyView() },
                                channels: { EmptyView() },
                                allVideos: { EmptyView() }
                            )
                            SeerrRowStateView(
                                seerr: seerr,
                                rows: DiscoverAllContent<EmptyView, EmptyView, EmptyView>.rows,
                                minimumCount: DiscoverSeerr.minimumRowCount
                            )
                        }
                        .padding(.vertical, 16)
                    }
                }
                .plinxRefreshable {
                    await seerr.reload()
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// The header and chips at the top of the Discover page.
struct DiscoverPageTop: View {
    let chips: [DiscoverChip]
    @Binding var chip: DiscoverChip
    var onSearch: () -> Void
    var onRequestShellNavigationFocus: () -> Void
    var contentFocusRequest: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            #if !os(tvOS)
                DiscoverHeader(onSearch: onSearch)
            #endif
            DiscoverChipBar(
                chips: chips,
                selection: $chip,
                onRequestShellNavigationFocus: onRequestShellNavigationFocus,
                contentFocusRequest: contentFocusRequest
            )
        }
        #if os(tvOS)
        .padding(.top, PlinxTVShellMetrics.contentClearance + 8)
        #endif
    }
}
