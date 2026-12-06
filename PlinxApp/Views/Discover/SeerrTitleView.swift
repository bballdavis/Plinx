import PlinxCore
import PlinxUI
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// SeerrTitleView — a Seerr title, for a child (docs/product/seerr-discover.md,
// "Seerr title page")
// ─────────────────────────────────────────────────────────────────────────────
//
// Title, year, runtime or seasons, the US certification that let it through,
// genres, overview, cast names (no person pages) and a lazily loaded, filtered
// More like this row. There is no trailer, no ratings link, no "open in Plex",
// no collection, no 4K, no season picker and no episode list.
//
// The one action follows the title's state: Ask a grown-up (with one
// confirmation, then a thank-you), Waiting for a grown-up with Never mind,
// A grown-up is already checking (never says who), On its way, Watch (the
// library page) or the request limit. Asking goes through the profile's own
// safe Seerr catalog as the profile's own Seerr user; a parent approves in
// Seerr.
//
// On Apple TV the page is laid out like the Plinx title page
// (`PlinxTVTitlePageMetrics`, `PlinxTVTitlePageBackdrop`): the labeled Back
// under the shell's band, the title column on the content edge over the
// title's artwork on the trailing side, and the action focused when it opens.
//
// ─────────────────────────────────────────────────────────────────────────────

struct SeerrTitleView: View {
    let ref: SeerrTitleRef
    let seerr: DiscoverSeerr
    /// Apple TV: Up from the page's Back returns to the shell header.
    var onRequestShellNavigationFocus: () -> Void = {}
    /// Apple TV: a Down from the shell header, which focuses the page's action again (or its Back when it has none).
    var contentFocusRequest = 0

    private enum Phase: Equatable {
        case loading
        case loaded(SeerrTitleDetail)
        case unavailable
        case failed
    }

    @EnvironmentObject private var coordinator: MainCoordinator
    @Environment(\.dismiss) private var dismiss
    #if !os(tvOS)
        @Environment(\.horizontalSizeClass) private var sizeClass
    #else
        private let sizeClass: UserInterfaceSizeClass? = nil
        /// One focus value for the page's Back and its action, so only one of them ever asks for the focus.
        @FocusState private var focusedTarget: SeerrTitleFocusTarget?
        /// The loaded title may take the focus from the loading page's Back only within
        /// `PlinxTVPageFirstFocus.handOffWindow` of the page appearing, as a pushed page's first item does.
        @State private var firstFocus = PlinxTVPageFirstFocus()
        /// Whether the title loaded after that window while the child was on Back: the loaded page's Back keeps the
        /// focus, so a Select already on its way to Back never asks, watches or withdraws an ask instead.
        @State private var keepsBackFocus = false
    #endif
    @State private var phase: Phase = .loading
    @State private var related: [SeerrTitle] = []
    @State private var isConfirmingAsk = false
    @State private var isWorking = false
    @State private var showsThanks = false
    @State private var showsActionFailure = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            PlinxAmbientBackground()
                .accessibilityIdentifier("seerr.title.screen")

            switch phase {
            case .loading:
                PlinxLoadingStateView(
                    role: .content,
                    label: LocalizedStringResource("discover.title.loading", table: "Plinx"),
                    accessibilityIdentifier: "seerr.title.loading"
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .unavailable:
                PlinxStateView(.unavailable, titleIdentifier: "seerr.title.unavailable")
            case .failed:
                PlinxStateView(
                    .error,
                    title: LocalizedStringResource("discover.title.error", table: "Plinx"),
                    message: LocalizedStringResource("discover.seerr.error.help", table: "Plinx"),
                    titleIdentifier: "seerr.title.error",
                    onRetry: { Task { await load() } }
                )
            case let .loaded(detail):
                content(detail)
            }

            #if !os(tvOS)
                // The page header's Back button, over the title's backdrop.
                PlinxPageHeader {
                    PlinxChromeButton(systemImage: "chevron.left") {
                        dismiss()
                    }
                    .accessibilityIdentifier("seerr.title.back")
                }
            #else
                // The loaded page scrolls its Back with its content; meanwhile it stands in the same place.
                if !isLoaded {
                    tvBackButton
                        .padding(.top, PlinxTVTitlePageMetrics.shellClearance + PlinxTVTitlePageMetrics.topPadding)
                }
            #endif
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .task(id: ref) {
            await load()
        }
        #if os(tvOS)
        .defaultFocus($focusedTarget, keepsBackFocus ? .back : primaryFocusTarget)
        .onAppear {
            firstFocus.pageAppeared()
        }
        .onChange(of: focusedTarget) { previous, target in
            if target == .action {
                keepsBackFocus = false
            }
            // Focus that enters the page from outside (a Down from the shell header, or the loading Back giving way
            // to the loaded page) lands on Back, the control nearest the header; the action takes it, as when the
            // page opens, unless the title loaded too late to take it. A move from the action up to Back is the
            // child's own and stays.
            guard previous == nil, target == .back, primaryFocusTarget == .action, !keepsBackFocus else { return }
            focusedTarget = .action
        }
        .onChange(of: contentFocusRequest) { _, _ in
            keepsBackFocus = false
            focusPrimaryTarget()
        }
        #endif
        .background {
            alerts
        }
    }

    /// The ask confirmation, the thank-you and the failure. On Apple TV they take the system tint, so a focused
    /// button reads dark on its white plate and an unfocused one light on grey; the Plinx accent on the white plate
    /// was too faint for a child to read.
    private var alerts: some View {
        Color.clear
            .alert(
                Text("discover.ask.confirm.title", tableName: "Plinx"),
                isPresented: $isConfirmingAsk
            ) {
                Button {
                    Task { await ask() }
                } label: {
                    Text("discover.ask.confirm.yes", tableName: "Plinx")
                }
                .accessibilityIdentifier("seerr.title.confirmAsk")
                Button(role: .cancel) {} label: {
                    Text("discover.ask.confirm.notNow", tableName: "Plinx")
                }
            } message: {
                Text("discover.ask.confirm.message \(titleName)", tableName: "Plinx")
            }
            .alert(Text("discover.ask.thanks", tableName: "Plinx"), isPresented: $showsThanks) {
                Button(role: .cancel) {} label: {
                    Text("common.actions.ok", tableName: "Plinx")
                }
                .accessibilityIdentifier("seerr.title.thanksOK")
            }
            .alert(Text("discover.ask.failed", tableName: "Plinx"), isPresented: $showsActionFailure) {
                Button(role: .cancel) {} label: {
                    Text("common.actions.ok", tableName: "Plinx")
                }
            }
            #if os(tvOS)
            .tint(nil)
            #endif
    }

    private var titleName: String {
        if case let .loaded(detail) = phase {
            return detail.title.name
        }
        return ""
    }

    private var isLoaded: Bool {
        if case .loaded = phase {
            return true
        }
        return false
    }

    // MARK: - Content

    private func content(_ detail: SeerrTitleDetail) -> some View {
        #if os(tvOS)
            // Apple TV lays the page out like the Plinx title page: the artwork on the trailing side behind the page,
            // the Back under the shell's band, then the title column on the content edge. The scrolling text never
            // prints under the shell header.
            GeometryReader { proxy in
                ZStack(alignment: .topLeading) {
                    PlinxTVTitlePageBackdrop {
                        // Through Seerr's image proxy like every Seerr image, and drawn only once it has loaded, so
                        // the page's background shows meanwhile and when there is none, as on the Plinx title page.
                        PlinxTVTitleArtworkFrame(
                            bottomFadeStartLocation: PlinxTVTitlePageMetrics.artworkBottomFadeStartLocation
                        ) {
                            SeerrArtworkImage(
                                url: backdropURL(detail.title),
                                title: detail.title.name,
                                showsTitleTile: false,
                                showsPlaceholder: false
                            )
                        }
                    }

                    ScrollView {
                        VStack(alignment: .leading, spacing: PlinxTVTitlePageMetrics.sectionSpacing) {
                            tvBackButton

                            VStack(alignment: .leading, spacing: PlinxTVTitlePageMetrics.columnSpacing) {
                                titleColumn(detail)
                            }
                            .frame(width: PlinxTVTitlePageMetrics.columnWidth(in: proxy.size.width), alignment: .leading)

                            relatedRow
                        }
                        .padding(.top, PlinxTVTitlePageMetrics.topPadding)
                        .padding(.bottom, PlinxTVTitlePageMetrics.bottomPadding)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    // The page stands on the safe area's leading edge, the Apple TV content edge, with no inset of its
                    // own: focus rings and focused cards reach past it, and the rail runs on past the trailing edge.
                    .scrollClipDisabled()
                    .plinxTVScrollsBelowShell()
                }
                .safeAreaInset(edge: .top, spacing: 0) {
                    Color.clear
                        .frame(height: PlinxTVTitlePageMetrics.shellClearance)
                        .accessibilityHidden(true)
                }
            }
        #else
            scrollingContent(detail)
        #endif
    }

    #if !os(tvOS)
    private func scrollingContent(_ detail: SeerrTitleDetail) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                backdrop(detail.title)

                titleColumn(detail)

                relatedRow
            }
            .padding(.bottom, 32)
        }
        .scrollClipDisabled()
    }
    #endif

    /// The title and its facts, the action, the overview and the cast, on Discover's content edges
    /// (`DiscoverContentInsets`): the page margin on iPhone and iPad; none on Apple TV, where the column stands on the
    /// safe area's leading edge.
    @ViewBuilder
    private func titleColumn(_ detail: SeerrTitleDetail) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(verbatim: detail.title.name)
                .font(.heroTitle)
                .foregroundStyle(.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("seerr.title.name")

            factsLine(detail)
        }
        .discoverContentInsets()

        action(for: detail)
            .discoverContentInsets()

        if let overview = detail.title.overview, !overview.isEmpty {
            Text(verbatim: overview)
                .font(.bodyText)
                .foregroundStyle(.textSupporting)
                .lineLimit(3)
                .discoverContentInsets()
        }

        if !detail.castNames.isEmpty {
            Text("discover.title.cast \(ListFormatter.localizedString(byJoining: Array(detail.castNames.prefix(5))))", tableName: "Plinx")
                .font(.facts)
                .foregroundStyle(.textSecondary)
                .discoverContentInsets()
        }
    }

    /// Year, runtime or seasons, two genres and the certification that let the title through. Apple TV draws them as
    /// the Plinx title page does, the certification as its outlined badge (`MediaFactsLine`).
    @ViewBuilder
    private func factsLine(_ detail: SeerrTitleDetail) -> some View {
        let rating = ContentSafetyGate.shownRating(of: detail.certification)
        #if os(tvOS)
            let facts = SeerrTitleFacts.facts(detail, rating: rating)
            if !facts.isEmpty {
                MediaFactsLine(facts: facts)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("seerr.title.facts")
            }
        #else
            let facts = SeerrTitleFacts.line(detail, rating: rating)
            if !facts.isEmpty {
                Text(verbatim: facts)
                    .font(.facts)
                    .foregroundStyle(.textSecondary)
                    .accessibilityIdentifier("seerr.title.facts")
            }
        #endif
    }

    private func backdropURL(_ title: SeerrTitle) -> URL? {
        (title.backdropPath ?? title.posterPath).flatMap {
            seerr.services?.catalog.artworkURL(path: $0, width: backdropWidth)
        }
    }

    #if !os(tvOS)
    private func backdrop(_ title: SeerrTitle) -> some View {
        let url = backdropURL(title)
        // The artwork fills its box as an overlay, so a wider image never widens the page (and pushes the page header
        // and text off the page margin).
        return Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: backdropHeight)
            .overlay {
                SeerrArtworkImage(url: url, title: title.name, systemImage: "film.fill", showsTitleTile: false)
            }
            .clipped()
            .overlay {
                LinearGradient(
                    colors: [Color.heroShade, Color.appBackground],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .accessibilityHidden(true)
    }

    private var backdropHeight: CGFloat {
        sizeClass == .compact ? 240 : 360
    }
    #endif

    private var backdropWidth: CGFloat {
        #if os(tvOS)
            1280
        #else
            780
        #endif
    }

    // MARK: - Action

    @ViewBuilder
    private func action(for detail: SeerrTitleDetail) -> some View {
        let state = seerr.state(for: detail.title)
        VStack(alignment: .leading, spacing: 12) {
            switch state {
            case .watch:
                Button {
                    if let item = seerr.libraryItem(for: ref) {
                        coordinator.showMediaDetail(item)
                    }
                } label: {
                    Label {
                        Text("discover.title.watch", tableName: "Plinx")
                    } icon: {
                        Image(systemName: "play.fill")
                    }
                }
                .buttonStyle(.plinx(.primary, width: .fit))
                .accessibilityIdentifier("seerr.title.watch")
                .modifier(SeerrTitleActionFocus(focus: actionFocus))
            case .ask:
                Button {
                    isConfirmingAsk = true
                } label: {
                    Label {
                        Text("discover.title.ask", tableName: "Plinx")
                    } icon: {
                        Image(systemName: "hand.raised.fill")
                    }
                }
                .buttonStyle(.plinx(.primary, width: .fit))
                .disabled(isWorking)
                .accessibilityIdentifier("seerr.title.ask")
                .modifier(SeerrTitleActionFocus(focus: actionFocus))
            case let .askedByMe(requestID):
                stateLine("discover.title.waiting", systemImage: "clock.fill", identifier: "seerr.title.waiting")
                if requestID > 0 {
                    Button {
                        Task { await cancel(requestID) }
                    } label: {
                        Text("discover.title.neverMind", tableName: "Plinx")
                    }
                    .buttonStyle(.plinx(.secondary, width: .fit))
                    .disabled(isWorking)
                    .accessibilityIdentifier("seerr.title.neverMind")
                    .modifier(SeerrTitleActionFocus(focus: actionFocus))
                }
            case .askedBySomeoneElse:
                stateLine("discover.title.othersAsked", systemImage: "clock.fill", identifier: "seerr.title.othersAsked")
            case .onItsWay:
                stateLine("discover.title.onItsWay", systemImage: "arrow.down.circle.fill", identifier: "seerr.title.onItsWay")
            case .quotaReached:
                stateLine("discover.title.quotaReached", systemImage: "hand.raised.fill", identifier: "seerr.title.quota")
            case .viewOnly, .hidden:
                EmptyView()
            }
        }
    }

    #if os(tvOS)
        private var actionFocus: FocusState<SeerrTitleFocusTarget?>.Binding? {
            $focusedTarget
        }

        /// The labeled Back of every pushed Apple TV page, on the content edge under the shell's band.
        private var tvBackButton: some View {
            Button {
                dismiss()
            } label: {
                PlinxTVBackButtonLabel()
            }
            .buttonStyle(.plinx(.secondary, width: .fit))
            .focusEffectDisabled()
            .focused($focusedTarget, equals: .back)
            .accessibilityIdentifier("seerr.title.back")
            .onMoveCommand { direction in
                guard direction == .up else { return }
                onRequestShellNavigationFocus()
            }
        }

        /// The page's action once the title has loaded and its state offers something to press; otherwise its Back.
        private var primaryFocusTarget: SeerrTitleFocusTarget {
            if case let .loaded(detail) = phase, hasFocusableAction(detail) {
                return .action
            }
            return .back
        }

        /// Focuses the page's action, or its Back when the title's state offers nothing to press.
        private func focusPrimaryTarget() {
            focusedTarget = primaryFocusTarget
        }

        private func hasFocusableAction(_ detail: SeerrTitleDetail) -> Bool {
            switch seerr.state(for: detail.title) {
            case .watch, .ask:
                !isWorking
            case let .askedByMe(requestID):
                requestID > 0 && !isWorking
            case .askedBySomeoneElse, .onItsWay, .quotaReached, .viewOnly, .hidden:
                false
            }
        }
    #else
        private var actionFocus: Bool? {
            nil
        }
    #endif

    /// A state the child can't act on, drawn as a disabled button so it reads as the page's action.
    private func stateLine(_ key: String, systemImage: String, identifier: String) -> some View {
        Button {} label: {
            Label {
                Text(LocalizedStringKey(key), tableName: "Plinx")
            } icon: {
                Image(systemName: systemImage)
            }
        }
        .buttonStyle(.plinx(.secondary, width: .fit))
        .disabled(true)
        .accessibilityIdentifier(identifier)
    }

    // MARK: - More like this

    @ViewBuilder
    private var relatedRow: some View {
        let shown = related.filter { seerr.state(for: $0).isShown && $0.ref != ref }
        if !shown.isEmpty {
            let width = SeerrCardMetrics.width(sizeClass: sizeClass)
            let rail = ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: SeerrCardMetrics.railSpacing) {
                    ForEach(shown) { title in
                        SeerrTitleCard(model: seerr.cardModel(for: title, width: width), width: width) {
                            SeerrTitleOpener(seerr: seerr, coordinator: coordinator).open(title)
                        }
                    }
                }
                // On the title column's edge, as Discover's rails are: on Apple TV the first card stands on the
                // content edge and the rail runs on past the trailing one.
                .discoverContentInsets()
                .padding(.vertical, PlinxCardMetrics.focusHalo)
            }
            .scrollClipDisabled()
            #if os(tvOS)
                // The Plinx title page's section title, so both title pages' rows read alike.
                MediaHubSection(title: String(localized: "discover.title.moreLikeThis", table: "Plinx")) {
                    rail
                        .focusSection()
                }
                .accessibilityIdentifier("seerr.title.related")
            #else
                VStack(alignment: .leading, spacing: 12) {
                    DiscoverSectionHeader(titleKey: "discover.title.moreLikeThis")
                    rail
                }
                .accessibilityIdentifier("seerr.title.related")
            #endif
        }
    }

    // MARK: - Loading and asking

    private func load() async {
        guard let services = seerr.services else {
            phase = .unavailable
            return
        }
        let wasLoaded = isLoaded
        if !wasLoaded {
            phase = .loading
        }
        do {
            let detail = try await services.catalog.title(ref)
            await seerr.lookUpLibrary(for: [detail.title])
            guard seerr.state(for: detail.title).isShown else {
                // Available, but not in this profile's library: shown as unavailable, never hinting at a library.
                phase = .unavailable
                return
            }
            #if os(tvOS)
                // Decided before the loaded page replaces the loading Back, so its default focus already agrees.
                let keepsBack = !wasLoaded && focusedTarget == .back
                    && !firstFocus.allowsHandOff(isBackFocused: true)
                keepsBackFocus = keepsBack
            #endif
            phase = .loaded(detail)
            #if os(tvOS)
                // A reload of a page already open (coming back from a related title) leaves the focus where the
                // child left it.
                if !wasLoaded {
                    if keepsBack {
                        focusedTarget = .back
                    } else {
                        focusPrimaryTarget()
                    }
                }
            #endif
            await loadRelated(services)
        } catch {
            guard !error.isCancellation else { return }
            phase = (error as? ContentSafetyError) == .blocked ? .unavailable : .failed
        }
    }

    /// More like this, loaded only once the page is open, and filtered like every Seerr listing.
    private func loadRelated(_ services: SeerrServices) async {
        guard related.isEmpty else { return }
        for kind in [SeerrRelatedKind.recommendations, .similar] {
            guard let page = try? await services.catalog.related(to: ref, kind: kind, page: 1) else { continue }
            await seerr.lookUpLibrary(for: page.titles)
            if !page.titles.isEmpty {
                related = page.titles
                return
            }
        }
    }

    private func ask() async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            try await seerr.ask(ref)
            showsThanks = true
        } catch {
            if (error as? ContentSafetyError) == .blocked {
                // The title no longer passes the family's policy: it leaves the page, and nothing reached Seerr.
                phase = .unavailable
            } else if !error.isCancellation {
                showsActionFailure = true
            }
        }
    }

    private func cancel(_ requestID: Int) async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            try await seerr.cancel(ref, requestID: requestID)
        } catch {
            if !error.isCancellation {
                showsActionFailure = true
            }
        }
    }
}

#if os(tvOS)
    /// What the Apple TV Seerr title page focuses: its Back or its one action.
    private enum SeerrTitleFocusTarget: Hashable {
        case back
        case action
    }
#endif

/// On Apple TV the page's action is focused when the page opens.
private struct SeerrTitleActionFocus: ViewModifier {
    #if os(tvOS)
        let focus: FocusState<SeerrTitleFocusTarget?>.Binding?

        func body(content: Content) -> some View {
            if let focus {
                content.focused(focus, equals: .action)
            } else {
                content
            }
        }
    #else
        let focus: Bool?

        func body(content: Content) -> some View {
            content
        }
    #endif
}

/// The facts line of a Seerr title page: year, runtime or seasons, the certification and up to two genres.
enum SeerrTitleFacts {
    #if os(tvOS)
        /// Apple TV: the facts as the Plinx title page words them (year, "1h 32m" or "2 seasons", two genres), with the
        /// certification apart, for `MediaFactsLine` to draw as its outlined badge.
        static func facts(_ detail: SeerrTitleDetail, rating: PlinxRating?) -> MediaFacts {
            var tokens: [String] = []
            if let year = detail.title.year {
                tokens.append(String(year))
            }
            switch detail.title.ref.kind {
            case .movie:
                if let minutes = detail.runtimeMinutes, minutes > 0 {
                    tokens.append(TimeInterval(minutes * 60).mediaDurationText())
                }
            case .tv:
                if let seasons = detail.seasonCount, seasons > 0 {
                    tokens.append(String(localized: "media.labels.seasonsCount \(seasons)"))
                }
            }
            tokens += detail.genres.prefix(2)
            return MediaFacts(tokens: tokens, contentRating: rating?.rawValue)
        }
    #endif

    static func line(_ detail: SeerrTitleDetail, rating: PlinxRating?) -> String {
        var parts: [String] = []
        if let year = detail.title.year {
            parts.append(String(year))
        }
        switch detail.title.ref.kind {
        case .movie:
            if let minutes = detail.runtimeMinutes, minutes > 0 {
                parts.append(Duration.seconds(minutes * 60).formatted(
                    .units(allowed: [.hours, .minutes], width: .abbreviated)
                ))
            }
        case .tv:
            if let seasons = detail.seasonCount, seasons > 0 {
                parts.append(String(localized: "discover.title.seasons \(seasons)", table: "Plinx"))
            }
        }
        if let rating {
            parts.append(rating.rawValue)
        }
        parts += detail.genres.prefix(2)
        return parts.joined(separator: " · ")
    }
}
