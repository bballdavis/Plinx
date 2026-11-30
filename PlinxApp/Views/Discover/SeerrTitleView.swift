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
// ─────────────────────────────────────────────────────────────────────────────

struct SeerrTitleView: View {
    let ref: SeerrTitleRef
    let seerr: DiscoverSeerr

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
        @FocusState private var isActionFocused: Bool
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
            #endif
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .task(id: ref) {
            await load()
        }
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

    // MARK: - Content

    private func content(_ detail: SeerrTitleDetail) -> some View {
        #if os(tvOS)
            // Apple TV pins the backdrop edge to edge behind the page, as the library title page does, and the
            // scrolling text never prints under the shell header.
            ZStack(alignment: .top) {
                backdrop(detail.title)
                    // Fades into the page's background instead of ending on an edge.
                    .mask {
                        LinearGradient(colors: [.black, .black, .clear], startPoint: .top, endPoint: .bottom)
                    }
                    .ignoresSafeArea()
                scrollingContent(detail)
                    .plinxTVScrollsBelowShell()
            }
        #else
            scrollingContent(detail)
        #endif
    }

    private func scrollingContent(_ detail: SeerrTitleDetail) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                #if os(tvOS)
                    Color.clear
                        .frame(height: backdropHeight)
                        .accessibilityHidden(true)
                #else
                    backdrop(detail.title)
                #endif

                VStack(alignment: .leading, spacing: 12) {
                    Text(verbatim: detail.title.name)
                        .font(.heroTitle)
                        .foregroundStyle(.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("seerr.title.name")

                    let facts = SeerrTitleFacts.line(detail, rating: ContentSafetyGate.shownRating(of: detail.certification))
                    if !facts.isEmpty {
                        Text(verbatim: facts)
                            .font(.facts)
                            .foregroundStyle(.textSecondary)
                            .accessibilityIdentifier("seerr.title.facts")
                    }
                }
                .padding(.horizontal, LayoutMetrics.pageMargin)

                action(for: detail)
                    .padding(.horizontal, LayoutMetrics.pageMargin)

                if let overview = detail.title.overview, !overview.isEmpty {
                    Text(verbatim: overview)
                        .font(.bodyText)
                        .foregroundStyle(.textSupporting)
                        .lineLimit(3)
                        .padding(.horizontal, LayoutMetrics.pageMargin)
                }

                if !detail.castNames.isEmpty {
                    Text("discover.title.cast \(ListFormatter.localizedString(byJoining: Array(detail.castNames.prefix(5))))", tableName: "Plinx")
                        .font(.facts)
                        .foregroundStyle(.textSecondary)
                        .padding(.horizontal, LayoutMetrics.pageMargin)
                }

                relatedRow
            }
            .padding(.bottom, 32)
        }
        .scrollClipDisabled()
    }

    private func backdrop(_ title: SeerrTitle) -> some View {
        let url = (title.backdropPath ?? title.posterPath).flatMap {
            seerr.services?.catalog.artworkURL(path: $0, width: backdropWidth)
        }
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
        #if os(tvOS)
            420
        #else
            sizeClass == .compact ? 240 : 360
        #endif
    }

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
                .modifier(SeerrTitleActionFocus(isFocused: actionFocus))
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
                .modifier(SeerrTitleActionFocus(isFocused: actionFocus))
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
                    .modifier(SeerrTitleActionFocus(isFocused: actionFocus))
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
        private var actionFocus: FocusState<Bool>.Binding? {
            $isActionFocused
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
            VStack(alignment: .leading, spacing: 12) {
                DiscoverSectionHeader(titleKey: "discover.title.moreLikeThis")
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: SeerrCardMetrics.railSpacing) {
                        ForEach(shown) { title in
                            SeerrTitleCard(model: seerr.cardModel(for: title, width: width), width: width) {
                                SeerrTitleOpener(seerr: seerr, coordinator: coordinator).open(title)
                            }
                        }
                    }
                    .padding(.horizontal, LayoutMetrics.pageMargin)
                    .padding(.vertical, PlinxCardMetrics.focusHalo)
                }
                .scrollClipDisabled()
                #if os(tvOS)
                    .focusSection()
                #endif
            }
            .accessibilityIdentifier("seerr.title.related")
        }
    }

    // MARK: - Loading and asking

    private func load() async {
        guard let services = seerr.services else {
            phase = .unavailable
            return
        }
        if case .loaded = phase {} else {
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
            phase = .loaded(detail)
            #if os(tvOS)
                isActionFocused = true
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

/// On Apple TV the page's action is focused when the page opens.
private struct SeerrTitleActionFocus: ViewModifier {
    #if os(tvOS)
        let isFocused: FocusState<Bool>.Binding?

        func body(content: Content) -> some View {
            if let isFocused {
                content.focused(isFocused)
            } else {
                content
            }
        }
    #else
        let isFocused: Bool?

        func body(content: Content) -> some View {
            content
        }
    #endif
}

/// The facts line of a Seerr title page: year, runtime or seasons, the certification and up to two genres.
enum SeerrTitleFacts {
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
