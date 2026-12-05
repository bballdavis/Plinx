import SwiftUI
import PlinxUI
import PlinxCore

#if os(tvOS)

struct TvBrowseHeroMetrics {
    static let backdropHeightRatio: CGFloat = 0.68

    // The placement and leading fade of a title's backdrop artwork (`PlinxTVTitleArtworkFrame`), the same on Home's
    // and a library's hero and on both title pages.

    /// The share of the page's width the backdrop's artwork covers, from the trailing edge.
    static let backdropWidthRatio: CGFloat = 0.62
    /// How far the artwork runs on past the trailing edge, so the shell background never shows there.
    static let backdropTrailingOverscan: CGFloat = 48

    /// The hero's leading column, as a share of the page's width inside the content edge.
    static let columnWidthRatio: CGFloat = 0.54
    /// The slot of the title's identity, its clear logo or its name: the box a hero logo may fill.
    static let identityHeight: CGFloat = LayoutMetrics.heroLogoMaxSize.height
    static let identityFactsSpacing: CGFloat = 8
    /// The facts line, with its content rating badge and rating badges.
    static let factsRowHeight: CGFloat = 34
    /// Between facts and rating badges, as `MediaFactsLine` spaces its own.
    static let factsItemSpacing: CGFloat = 14
    static let ratingIconHeight: CGFloat = 22
    static let factsSummarySpacing: CGFloat = 6
    /// Three lines of `bodyText`.
    static let summaryHeight: CGFloat = 100
    static let summaryLineLimit = 3
    /// The column's fixed height: it keeps its place whether a title has a logo or a summary.
    static var columnHeight: CGFloat {
        identityHeight + identityFactsSpacing + factsRowHeight + factsSummarySpacing + summaryHeight
    }

    /// How long the hero column keeps the previous title while the next one's logo and ratings resolve. Past it, the
    /// next title shows with what its listing has, and its logo and ratings fill in as they arrive, so a slow server
    /// never leaves the column on a title focus has left.
    static let titleHoldLimit: Duration = .milliseconds(400)

    /// The artwork's leading fade, as shares of its width: faint, half and fully drawn.
    static let horizontalFadeSoftStart: CGFloat = 0.14
    static let horizontalFadeMidpoint: CGFloat = 0.38
    static let horizontalFadeEnd: CGFloat = 0.58

    /// The width of the backdrop's artwork: its share of the page, and its overscan on both sides, so it still reaches
    /// past the trailing edge once shifted by the overscan.
    static func backdropArtworkWidth(pageWidth: CGFloat) -> CGFloat {
        pageWidth * backdropWidthRatio + backdropTrailingOverscan * 2
    }

    /// Where the backdrop's artwork begins, from the page's leading edge. Its leading fade starts here.
    static func backdropLeadingEdge(pageWidth: CGFloat) -> CGFloat {
        pageWidth + backdropTrailingOverscan - backdropArtworkWidth(pageWidth: pageWidth)
    }

    /// The width of the hero column, from the content edge.
    static func columnWidth(pageWidth: CGFloat) -> CGFloat {
        max(0, (pageWidth - LayoutMetrics.tvContentEdgeInset) * columnWidthRatio)
    }

    /// The width of the title's identity: the box a hero logo may fill, and never past where the artwork begins, so a
    /// white logo or name always stands on the dark side of the backdrop's leading fade and a two-line name stays clear
    /// of the shell's tab capsule above it.
    static func identityWidth(pageWidth: CGFloat) -> CGFloat {
        let toArtwork = backdropLeadingEdge(pageWidth: pageWidth) - LayoutMetrics.tvContentEdgeInset
        return max(0, min(toArtwork, LayoutMetrics.heroLogoMaxSize.width))
    }

    let heightRatio: CGFloat
    let contentTopPadding: CGFloat
    let metadataBottomPadding: CGFloat
    /// Home dissolves shelf content into the actual pinned backdrop at the
    /// viewport edge. Library keeps this at zero so filters are unaffected.
    let shelfTransitionHeight: CGFloat

    var backdropFadeStartLocation: CGFloat {
        min(heightRatio / Self.backdropHeightRatio, 1)
    }

    static let `default` = TvBrowseHeroMetrics(
        heightRatio: 0.408,
        contentTopPadding: 1,
        metadataBottomPadding: 8,
        shelfTransitionHeight: 0
    )

    static let home = TvBrowseHeroMetrics(
        heightRatio: 0.408,
        contentTopPadding: 0,
        metadataBottomPadding: 8,
        shelfTransitionHeight: 20
    )
}

/// The Apple TV browse page of Home and a library's tabs: a hero band (the title's identity, facts and summary over
/// its pinned backdrop), then the filter row and the rows. The page runs under the horizontal safe area, so the
/// backdrop and the rows reach the screen's edges, while the hero column, the filter row and the rows start on the
/// content edge (`LayoutMetrics.tvContentEdgeInset`). Only the first card's focus ring and scale reach past it.
struct SharedTvBrowsePageLayout<NavigationContent: View, FilterContent: View, RowsContent: View>: View {
    let heroMedia: MediaItem?
    let showsFilters: Bool
    var heroMetrics: TvBrowseHeroMetrics = .default
    /// Whether the page keeps its hero band while it has no title to show, as a page whose rows are still loading
    /// does, so its filter row and rows stay put. A page that never has one (a library's Collections) passes `false`:
    /// with no title, its band gives its room to the rows at once.
    var reservesHeroBand = true
    @ViewBuilder let navigationContent: () -> NavigationContent
    @ViewBuilder let filterContent: () -> FilterContent
    @ViewBuilder let rowsContent: (ScrollViewProxy) -> RowsContent

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Whether the hero band has given its room to the rows, which then start right under the shell's band. It
    /// follows `collapsesHeroBand` a moment later, so the change animates apart from the rows a new tab brings.
    @State private var isHeroCollapsed = false

    private var collapsesHeroBand: Bool {
        !reservesHeroBand && heroMedia == nil
    }

    var body: some View {
        ScrollViewReader { scrollProxy in
            GeometryReader { proxy in
                let heroHeight = isHeroCollapsed
                    ? proxy.safeAreaInsets.top + PlinxTVShellMetrics.contentClearance
                    : proxy.size.height * heroMetrics.heightRatio
                let backdropHeight = proxy.size.height * TvBrowseHeroMetrics.backdropHeightRatio
                let rowsHeight = max(proxy.size.height - heroHeight, 0)

                ZStack(alignment: .topLeading) {
                    Color.appBackground
                        .ignoresSafeArea()

                    if let heroMedia {
                        TvPinnedHeroBackdrop(
                            media: heroMedia,
                            bottomFadeStartLocation: heroMetrics.backdropFadeStartLocation
                        )
                        .frame(height: backdropHeight)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    }

                    VStack(spacing: 0) {
                        heroSection(
                            pageWidth: proxy.size.width,
                            topSafeAreaInset: proxy.safeAreaInsets.top
                        )
                            .frame(height: heroHeight)

                        ScrollView {
                            VStack(alignment: .leading, spacing: 0) {
                                if showsFilters {
                                    filterContent()
                                        .padding(.top, 6)
                                        .padding(.bottom, Self.filterSpacing)
                                }

                                rowsContent(scrollProxy)
                                    // One section, so Down from any filter chip reaches the rows even when the
                                    // chips stand to the right of every card, as a centered row does.
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .focusSection()
                            }
                            // The page runs under the leading safe area so the first card's focus ring has room;
                            // its content starts on the content edge.
                            .padding(.leading, LayoutMetrics.tvContentEdgeInset)
                            .padding(.top, 6)
                            // The viewport runs to the screen's bottom edge; the last row still scrolls clear of
                            // the bottom safe area.
                            .padding(.bottom, 16 + proxy.safeAreaInsets.bottom)
                            .frame(minHeight: rowsHeight, alignment: .top)
                        }
                        .clipped()
                        .frame(height: rowsHeight + proxy.safeAreaInsets.bottom)
                        .mask {
                            TvShelfViewportMask(topFadeHeight: heroMetrics.shelfTransitionHeight)
                        }
                    }
                }
            }
            .ignoresSafeArea(edges: [.top, .horizontal])
        }
        .onChange(of: collapsesHeroBand, initial: true) { oldValue, collapses in
            guard isHeroCollapsed != collapses else { return }
            // A page that opens without a band starts without one; a later change animates.
            let animates = oldValue != collapses && !reduceMotion
            withAnimation(animates ? Motion.hero : nil) {
                isHeroCollapsed = collapses
            }
        }
    }

    /// The space between the filter chips and the first row's title: room for the chips' focus glow, so the row
    /// title never sits under it.
    static var filterSpacing: CGFloat { 28 }

    private func heroSection(pageWidth: CGFloat, topSafeAreaInset: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            navigationContent()

            Spacer(minLength: 0)

            if let heroMedia, !isHeroCollapsed {
                TvHeroMetadataPanel(
                    media: heroMedia,
                    identityWidth: TvBrowseHeroMetrics.identityWidth(pageWidth: pageWidth)
                )
                .frame(width: TvBrowseHeroMetrics.columnWidth(pageWidth: pageWidth), alignment: .leading)
                .padding(.bottom, heroMetrics.metadataBottomPadding)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.leading, LayoutMetrics.tvContentEdgeInset)
        .padding(.top, topSafeAreaInset + heroMetrics.contentTopPadding)
        .clipped()
    }
}

/// Fades shelf content to transparency at the fixed top edge. The pinned hero
/// remains the only source of color, so bright and dark artwork blend naturally.
private struct TvShelfViewportMask: View {
    let topFadeHeight: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            if topFadeHeight > 0 {
                LinearGradient(
                    colors: [.clear, .black],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: topFadeHeight)
            }

            Rectangle().fill(.black)
        }
    }
}

private struct TvHeroExternalRating: Identifiable, Hashable {
    let id: String
    let provider: String
    let value: String
    let isAudience: Bool

    /// The IMDb, Rotten Tomatoes and TMDB scores of a title, critics before
    /// audiences. Jellyfin's community score is left to the star fallback.
    static func resolve(from ratings: [MediaRating]) -> [TvHeroExternalRating] {
        var ratingsByID: [String: TvHeroExternalRating] = [:]

        for rating in ratings {
            let provider: String
            let isAudience: Bool
            let formattedValue: String
            switch rating.source {
            case .imdb:
                provider = "IMDb"
                isAudience = false
                formattedValue = String(format: "%.1f", rating.value)
            case .tmdb:
                provider = "TMDB"
                isAudience = false
                formattedValue = String(format: "%.1f", rating.value)
            case .rottenTomatoesCritic:
                provider = "Rotten Tomatoes"
                isAudience = false
                formattedValue = rottenTomatoesPercentage(rating.value)
            case .rottenTomatoesAudience:
                provider = "Rotten Tomatoes"
                isAudience = true
                formattedValue = rottenTomatoesPercentage(rating.value)
            case .jellyfinCritics:
                // Jellyfin's critic rating is already the Tomatometer percentage.
                provider = "Rotten Tomatoes"
                isAudience = false
                formattedValue = "\(Int(rating.value.rounded()))%"
            case .jellyfinCommunity:
                continue
            }

            let id = "\(normalizedProvider(provider))-\(isAudience ? "audience" : "critic")"
            guard ratingsByID[id] == nil else { continue }
            ratingsByID[id] = TvHeroExternalRating(
                id: id,
                provider: provider,
                value: formattedValue,
                isAudience: isAudience
            )
        }

        return ratingsByID.values.sorted { lhs, rhs in
            let lhsPriority = lhs.sortPriority
            let rhsPriority = rhs.sortPriority
            if lhsPriority != rhsPriority { return lhsPriority < rhsPriority }
            if lhs.isAudience != rhs.isAudience { return lhs.isAudience == false }
            return lhs.provider < rhs.provider
        }
    }

    /// Plex reports Rotten Tomatoes scores out of ten.
    private static func rottenTomatoesPercentage(_ rawValue: Double) -> String {
        let percentage = rawValue <= 10 ? rawValue * 10 : rawValue
        return "\(Int(percentage.rounded()))%"
    }

    static func normalizedProvider(_ provider: String) -> String {
        provider
            .lowercased()
            .replacingOccurrences(of: "[^a-z0-9]", with: "", options: .regularExpression)
    }

    private var sortPriority: Int {
        switch Self.normalizedProvider(provider) {
        case "rottentomatoes", "rt": return isAudience ? 1 : 0
        case "imdb": return 2
        case "tmdb", "themoviedatabase", "themoviedb": return 3
        case "tvdb": return 4
        default: return 9
        }
    }
}

/// Full metadata of a hero title (its series, for an episode): the external
/// ratings and clear logo that listings leave out, one request per title, kept
/// for the hero column as focus comes back to it. Requests go through the server's
/// `MediaServices`, so a title the safety boundary blocks resolves to `nil`.
@MainActor
enum TvHeroDetailsLoader {
    private static var cache: [MediaIdentity: MediaItem] = [:]
    private static var inFlight: [MediaIdentity: Task<MediaItem?, Never>] = [:]
    private static var cachedPolicyRevision: Int?
    private static let cacheLimit = 64

    static func details(for media: MediaItem, services: MediaServices) async -> MediaItem? {
        let revision = ContentSafetyGate.shared.revision
        if cachedPolicyRevision != revision {
            cache.removeAll()
            cachedPolicyRevision = revision
        }

        let identity = MediaIdentity(server: media.identity.server, itemID: media.metadataRatingKey)
        if let cached = cache[identity] {
            return cached
        }
        if let pending = inFlight[identity] {
            return await pending.value
        }

        let task = Task { @MainActor in
            try? await services.detail.mediaItem(id: identity.itemID)
        }
        inFlight[identity] = task
        let details = await task.value
        inFlight[identity] = nil

        guard let details, cachedPolicyRevision == ContentSafetyGate.shared.revision else { return details }
        if cache.count >= cacheLimit {
            cache.removeAll()
        }
        cache[identity] = details
        return details
    }
}

/// The hero's leading column: the title's identity (its clear logo, else its name), its facts and its summary, each in
/// a slot of fixed height, so the column keeps its place as focus moves between titles with and without a logo or a
/// summary, and always ends above the rows. The first title shows at once from its listing. After that the column
/// changes as one: it keeps the previous title while the next one's logo and ratings resolve, so moving along a row
/// never flashes an empty slot or a name the logo then replaces, but never longer than `titleHoldLimit`.
private struct TvHeroMetadataPanel: View {
    @Environment(ServerRegistry.self) private var registry
    @Environment(MediaServices.self) private var scopedServices: MediaServices?
    @Environment(SettingsManager.self) private var settingsManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let media: MediaItem
    /// The identity's box: a hero logo's, short of where the backdrop's artwork begins.
    let identityWidth: CGFloat

    /// The title the column draws.
    @State private var shown: Shown?
    /// The title focus is on, with what has resolved of it so far, while the column still draws the previous one.
    @State private var incoming: Shown?

    private struct Shown {
        let media: MediaItem
        let logoPath: String?
        let externalRatings: [TvHeroExternalRating]

        /// What a title's listing has: no ratings, and the logo the listing names.
        init(listing media: MediaItem) {
            self.init(media: media, logoPath: media.preferredLogoPath, externalRatings: [])
        }

        init(media: MediaItem, logoPath: String?, externalRatings: [TvHeroExternalRating]) {
            self.media = media
            self.logoPath = logoPath
            self.externalRatings = externalRatings
        }
    }

    var body: some View {
        // Each slot is drawn whether or not it has content, so a title without a logo, facts or summary leaves the
        // others where they were.
        VStack(alignment: .leading, spacing: 0) {
            Color.clear
                .frame(width: identityWidth, height: TvBrowseHeroMetrics.identityHeight)
                .overlay(alignment: .bottomLeading) {
                    identity
                }

            Color.clear
                .frame(height: TvBrowseHeroMetrics.factsRowHeight)
                .overlay(alignment: .leading) {
                    factsRow
                        .shadow(color: .black.opacity(0.72), radius: 3, y: 1)
                }
                .padding(.top, TvBrowseHeroMetrics.identityFactsSpacing)

            Color.clear
                .frame(height: TvBrowseHeroMetrics.summaryHeight)
                .overlay(alignment: .topLeading) {
                    summary
                        .shadow(color: .black.opacity(0.72), radius: 3, y: 1)
                }
                .padding(.top, TvBrowseHeroMetrics.factsSummarySpacing)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: media.identity) {
            await resolve()
        }
        .task(id: media.identity) {
            await showIncomingAfterHoldLimit()
        }
    }

    @ViewBuilder
    private var identity: some View {
        if let shown {
            // The logo, else the name in `heroTitle` on at most two lines, shrinking a little to fit the slot.
            TitleLogoView(
                media: shown.media,
                logoPath: shown.logoPath,
                maxSize: LayoutMetrics.heroLogoMaxSize,
                alignment: .bottomLeading
            )
            .shadow(color: .black.opacity(0.58), radius: 16, y: 6)
        }
    }

    @ViewBuilder
    private var factsRow: some View {
        if let shown {
            HStack(spacing: TvBrowseHeroMetrics.factsItemSpacing) {
                MediaFactsLine(facts: MediaFactsFormatter.facts(for: shown.media))

                ForEach(shown.externalRatings) { rating in
                    ratingBadge(rating)
                }

                if shown.externalRatings.isEmpty, let score = shown.media.rating {
                    HStack(spacing: 5) {
                        Image(systemName: "star.fill")
                        Text(String(format: "%.1f", score))
                    }
                    .font(.facts)
                    .foregroundStyle(.textSecondary)
                    .fixedSize()
                }
            }
        }
    }

    @ViewBuilder
    private var summary: some View {
        if let summary = shown?.media.summary, !summary.isEmpty {
            Text(summary)
                .font(.bodyText)
                .lineSpacing(1.2)
                .foregroundStyle(.textSupporting)
                .lineLimit(TvBrowseHeroMetrics.summaryLineLimit)
        }
    }

    private func ratingBadge(_ rating: TvHeroExternalRating) -> some View {
        HStack(spacing: 5) {
            ratingProviderIconView(rating)
            Text(rating.value)
                .font(.facts)
                .foregroundStyle(.textSecondary)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
        .plinxGlass(.control(.compact), in: RoundedRectangle(cornerRadius: Radius.compact, style: .continuous))
        .fixedSize()
    }

    /// Resolves the title's logo and ratings, from the full metadata of the title (its series, for an episode) that
    /// listings leave out, then shows the title. While the column still draws the previous title, the logo is loaded
    /// into `TitleLogoView`'s cache first, so it appears with the title rather than after it; a title already drawn
    /// takes its ratings at once, and its logo crossfades in as `TitleLogoView` decodes it.
    private func resolve() async {
        let media = media
        var next = Shown(listing: media)
        incoming = next
        // Nothing drawn yet (the page opening, a library tab's first title): the listing shows at once.
        if shown == nil {
            show(next)
        }
        guard let services = registry.services(for: .playable(media), scoped: scopedServices) else {
            show(next)
            return
        }
        if let details = await TvHeroDetailsLoader.details(for: media, services: services) {
            guard !Task.isCancelled else { return }
            next = Shown(
                media: media,
                logoPath: details.preferredLogoPath ?? next.logoPath,
                externalRatings: TvHeroExternalRating.resolve(from: details.ratings)
            )
            incoming = next
        }
        if !isShowing(media), settingsManager.interface.showsTitleLogo, let logoPath = next.logoPath,
           !Task.isCancelled
        {
            await TitleLogoView.preload(
                media: media,
                services: services,
                maxSize: LayoutMetrics.heroLogoMaxSize,
                logoPath: logoPath
            )
        }
        guard !Task.isCancelled else { return }
        show(next)
    }

    /// Shows the title focus is on with what has resolved of it, once the column has held the previous title for
    /// `titleHoldLimit`.
    private func showIncomingAfterHoldLimit() async {
        try? await Task.sleep(for: TvBrowseHeroMetrics.titleHoldLimit)
        guard !Task.isCancelled, !isShowing(media) else { return }
        show(incoming.flatMap { $0.media.identity == media.identity ? $0 : nil } ?? Shown(listing: media))
    }

    private func isShowing(_ media: MediaItem) -> Bool {
        shown?.media.identity == media.identity
    }

    private func show(_ title: Shown) {
        withAnimation(reduceMotion ? nil : Motion.crossfade) {
            shown = title
        }
    }

    @ViewBuilder
    private func ratingProviderIconView(_ rating: TvHeroExternalRating) -> some View {
        let assetName = ratingIconAssetName(rating)
        if UIImage(named: assetName) != nil {
            Image(assetName)
                .renderingMode(.original)
                .resizable()
                .scaledToFit()
                .frame(height: TvBrowseHeroMetrics.ratingIconHeight)
        } else {
            Image(systemName: ratingProviderSFSymbol(rating))
                .font(.system(size: IconSize.fact, weight: .semibold))
                .foregroundStyle(Color.accentColor)
        }
    }

    private func ratingIconAssetName(_ rating: TvHeroExternalRating) -> String {
        let norm = TvHeroExternalRating.normalizedProvider(rating.provider)
        if (norm == "rottentomatoes" || norm == "rt") && rating.isAudience {
            return "rating.rt.audience"
        }
        switch norm {
        case "imdb": return "rating.imdb"
        case "rottentomatoes", "rt": return "rating.rt"
        case "tmdb", "themoviedatabase", "themoviedb": return "rating.tmdb"
        default: return "rating.\(norm)"
        }
    }

    private func ratingProviderSFSymbol(_ rating: TvHeroExternalRating) -> String {
        let norm = TvHeroExternalRating.normalizedProvider(rating.provider)
        if (norm == "rottentomatoes" || norm == "rt") && rating.isAudience {
            return "popcorn.fill"
        }
        switch norm {
        case "imdb": return "star.fill"
        case "rottentomatoes", "rt": return "circle.dotted.circle"
        case "tmdb", "themoviedatabase", "themoviedb": return "movieclapper.fill"
        case "tvdb": return "tv.fill"
        default: return "chart.bar.fill"
        }
    }
}

/// The artwork of a hero title, pinned to the top and trailing edges of the page and faded into it on its leading
/// side and at its bottom (`PlinxTVTitleArtworkFrame`). The title's identity is the hero column's
/// (`TvHeroMetadataPanel`), on the dark side of the leading fade, never over the artwork. The Plinx title page draws its
/// title's artwork with it too.
struct TvPinnedHeroBackdrop: View {
    @Environment(ServerRegistry.self) private var registry
    @Environment(MediaServices.self) private var scopedServices: MediaServices?

    let media: MediaItem
    let bottomFadeStartLocation: CGFloat
    let fillsBase: Bool

    @State private var backdrop: Image?

    /// - Parameters:
    ///   - bottomFadeStartLocation: Where the artwork starts fading out towards the bottom, as a share of its height.
    ///   - fillsBase: Whether the app background fills the page under the artwork; a title page draws its own.
    init(media: MediaItem, bottomFadeStartLocation: CGFloat, fillsBase: Bool = true) {
        self.media = media
        self.bottomFadeStartLocation = bottomFadeStartLocation
        self.fillsBase = fillsBase
    }

    var body: some View {
        ZStack {
            if fillsBase {
                Color.appBackground
            }

            // Until the artwork arrives (or when it fails) the base shows
            // through: the app background, or nothing when `fillsBase` is off.
            if let backdrop {
                PlinxTVTitleArtworkFrame(bottomFadeStartLocation: bottomFadeStartLocation) {
                    backdrop
                        .resizable()
                        .scaledToFill()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: media.identity) {
            await loadImage()
        }
    }

    /// The services of the title's server; the detail screen's own services when it is scoped to one.
    private var services: MediaServices? {
        registry.services(for: .playable(media), scoped: scopedServices)
    }

    /// Keeps the previous backdrop until the next one is decoded, so moving
    /// along a row never flashes the base between titles.
    private func loadImage() async {
        let path = media.grandparentArtPath
            ?? media.artPath
            ?? media.grandparentThumbPath
            ?? media.parentThumbPath
            ?? media.thumbPath

        guard let path, let services else {
            backdrop = nil
            return
        }

        var image: Image?
        if let resource = try? await services.artwork.artwork(path: path, width: 3840, height: 2160) {
            image = await ArtworkResourceView.image(for: resource)
        }
        guard !Task.isCancelled else { return }
        backdrop = image
    }
}

/// Places a title's backdrop artwork the one way Apple TV does, on Home's and a library's hero
/// (`TvPinnedHeroBackdrop`) and on both title pages (`PlinxTVTitlePageBackdrop`): over the trailing part of the page
/// (`TvBrowseHeroMetrics.backdropWidthRatio`) and a little past its trailing edge
/// (`TvBrowseHeroMetrics.backdropTrailingOverscan`), faded in from the leading side and out towards the bottom.
/// `artwork` fills the frame it is given, as a resizable image scaled to fill does.
struct PlinxTVTitleArtworkFrame<Artwork: View>: View {
    /// Where the artwork starts fading out towards the bottom, as a share of its height.
    let bottomFadeStartLocation: CGFloat
    @ViewBuilder let artwork: () -> Artwork

    var body: some View {
        GeometryReader { proxy in
            artwork()
                .frame(
                    width: TvBrowseHeroMetrics.backdropArtworkWidth(pageWidth: proxy.size.width),
                    height: proxy.size.height
                )
                .clipped()
                .mask { PlinxTVTitleArtworkMask(bottomFadeStartLocation: bottomFadeStartLocation) }
                .offset(x: TvBrowseHeroMetrics.backdropTrailingOverscan)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        }
    }
}

/// The fade of a title's backdrop artwork (`PlinxTVTitleArtworkFrame`): in from the leading side, out towards the
/// bottom.
private struct PlinxTVTitleArtworkMask: View {
    let bottomFadeStartLocation: CGFloat

    var body: some View {
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0.0),
                .init(color: .black.opacity(0.14), location: TvBrowseHeroMetrics.horizontalFadeSoftStart),
                .init(color: .black.opacity(0.70), location: TvBrowseHeroMetrics.horizontalFadeMidpoint),
                .init(color: .black, location: TvBrowseHeroMetrics.horizontalFadeEnd),
                .init(color: .black, location: 1.0),
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
        .mask(
            LinearGradient(
                stops: [
                    .init(color: .black, location: 0.0),
                    .init(color: .black, location: bottomFadeStartLocation),
                    .init(color: .black.opacity(0.86), location: 0.70),
                    .init(color: .black.opacity(0.38), location: 0.88),
                    .init(color: .clear, location: 1.0),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }
}

#endif
