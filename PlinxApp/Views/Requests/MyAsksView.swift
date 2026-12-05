import Combine
import PlinxUI
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// My asks — one list of a child's requests, Seerr and Youtarr alike
// ─────────────────────────────────────────────────────────────────────────────
//
// Grouped by the shared status (`KidRequestStatus`): Ready to watch, On its
// way, Waiting for a grown-up, Not this time, Something went wrong. Seerr asks
// come from the profile's own safe catalog: only the signed-in Seerr user's
// own requests, each judged again, so a tighter policy hides old asks. A ready
// Seerr title opens its library page; any other opens its Seerr title page.
// Youtarr requests come from the family's Youtarr, as before.
//
// The list refreshes only while it is on screen and only while something is
// still waiting or on its way.
//
// ─────────────────────────────────────────────────────────────────────────────

/// The child's own Seerr asks, with the titles they are for.
@MainActor
@Observable
final class SeerrAsksModel {
    struct Ask: Identifiable, Equatable {
        let id: Int
        let title: SeerrTitle
        let status: KidRequestStatus
    }

    enum Phase: Equatable {
        case idle
        case loading
        case loaded
        case failed
    }

    /// At most this many pages of requests are read.
    static let maximumPages = 3
    static let refreshInterval: Duration = .seconds(30)

    private(set) var asks: [Ask] = []
    private(set) var phase: Phase = .idle
    @ObservationIgnored let seerr: DiscoverSeerr
    @ObservationIgnored private var titles: [SeerrTitleRef: SeerrTitle] = [:]

    init(seerr: DiscoverSeerr) {
        self.seerr = seerr
    }

    var hasActive: Bool {
        asks.contains { $0.status.isActive }
    }

    func load(silently: Bool = false) async {
        guard let services = seerr.services else {
            asks = []
            phase = .loaded
            return
        }
        if !silently {
            phase = .loading
        }
        do {
            var requests: [SeerrAsk] = []
            var page = 1
            var pages = 1
            repeat {
                let loaded = try await services.catalog.myRequests(page: page)
                requests += loaded.asks
                pages = loaded.pages
                page += 1
            } while page <= min(pages, Self.maximumPages)

            var result: [Ask] = []
            for request in requests {
                // The title page judges the title again; one that no longer passes is left out.
                guard let title = await title(of: request.ref, services: services) else { continue }
                await seerr.lookUpLibrary(for: [title])
                let isInLibrary = seerr.libraryItem(for: request.ref) != nil
                guard let status = KidRequestStatus.seerr(
                    request: request.status,
                    availability: request.availability ?? title.availability,
                    isInLibrary: isInLibrary,
                ) else { continue }
                result.append(Ask(id: request.id, title: title, status: status))
            }
            asks = result
            phase = .loaded
        } catch {
            guard !error.isCancellation else { return }
            if !silently || asks.isEmpty {
                phase = .failed
            }
        }
    }

    private func title(of ref: SeerrTitleRef, services: SeerrServices) async -> SeerrTitle? {
        if let known = titles[ref] {
            return known
        }
        guard let detail = try? await services.catalog.title(ref) else { return nil }
        titles[ref] = detail.title
        return detail.title
    }
}

/// The family's Youtarr requests, when Youtarr is set up.
@MainActor
final class MyAsksYoutarr: ObservableObject {
    let model: YoutarrRequestsViewModel?
    let configuration: YoutarrConfiguration?
    private var forwarding: AnyCancellable?

    init(configuration: YoutarrConfiguration?) {
        self.configuration = configuration
        model = configuration.map { YoutarrRequestsViewModel(configuration: $0) }
        forwarding = model?.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
        }
    }
}

struct MyAsksView: View {
    @EnvironmentObject private var coordinator: MainCoordinator
    @Environment(\.dismiss) private var dismiss
    @StateObject private var youtarr: MyAsksYoutarr
    @State private var seerrAsks: SeerrAsksModel?

    private let seerr: DiscoverSeerr?
    /// Apple TV: Up from Back returns to the shell header's tab.
    private let onRequestShellNavigationFocus: () -> Void

    #if os(tvOS)
    private enum FocusTarget: Hashable {
        case back
        case row(String)
    }

    @FocusState private var focusedTarget: FocusTarget?
    @State private var focusGeneration = 0
    /// The row focused last, so returning from a title's page lands on it again.
    @State private var lastFocusedRowID: String?
    /// When the first asks, arriving while Back holds the focus, may take it.
    @State private var firstFocus = PlinxTVPageFirstFocus()
    #endif

    init(
        youtarrConfiguration: YoutarrConfiguration?,
        seerr: DiscoverSeerr?,
        onRequestShellNavigationFocus: @escaping () -> Void = {}
    ) {
        self.seerr = seerr
        self.onRequestShellNavigationFocus = onRequestShellNavigationFocus
        _youtarr = StateObject(wrappedValue: MyAsksYoutarr(configuration: youtarrConfiguration))
        _seerrAsks = State(initialValue: seerr.flatMap { $0.isAvailable ? SeerrAsksModel(seerr: $0) : nil })
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            PlinxAmbientBackground()
                .accessibilityIdentifier("asks.screen")

            VStack(alignment: .leading, spacing: 0) {
                header
                content
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        #if os(tvOS)
        // Menu returns to Discover, never past it out of the app.
        .onExitCommand { dismiss() }
        // When the system places the focus itself (as the page is pushed), it takes the page's target, not Back.
        .defaultFocus($focusedTarget, contentFocusTarget)
        .onAppear {
            // The first ask (or the ask left last), or Back while the asks load and when there are none.
            firstFocus.pageAppeared()
            restoreFocus()
        }
        .onChange(of: focusedTarget) { _, target in
            guard case let .row(id) = target else { return }
            lastFocusedRowID = id
            firstFocus.contentFocused()
        }
        .onChange(of: rows.isEmpty) { _, isEmpty in
            // The first asks arrived just after the page appeared, while Back held the focus it was given: the first
            // ask takes it. Later asks leave Back focused (`PlinxTVPageFirstFocus`).
            guard !isEmpty, firstFocus.allowsHandOff(isBackFocused: focusedTarget == .back) else { return }
            restoreFocus()
        }
        #endif
        .task {
            await youtarr.model?.appear()
        }
        .task {
            guard let seerrAsks else { return }
            await seerrAsks.load()
            // Refreshes only while on screen (this task ends with the page) and while something is still moving.
            while !Task.isCancelled {
                try? await Task.sleep(for: SeerrAsksModel.refreshInterval)
                guard !Task.isCancelled, seerrAsks.hasActive else { continue }
                await seerrAsks.load(silently: true)
            }
        }
        .onDisappear {
            youtarr.model?.disappear()
        }
    }

    #if os(tvOS)
    /// Apple TV: the page band of a page opened from a card, with its Back button, so Menu and Select always have
    /// something to act on, even when there are no asks yet.
    private var header: some View {
        PlinxTVPageContextRow(title: Text("requests.myAsks.title", tableName: "Plinx")) {
            Button {
                dismiss()
            } label: {
                PlinxTVBackButtonLabel()
            }
            .buttonStyle(.plinx(.secondary, width: .fit))
            .focusEffectDisabled()
            .focused($focusedTarget, equals: .back)
            .accessibilityIdentifier("asks.back")
            .onMoveCommand { direction in
                guard direction == .up else { return }
                onRequestShellNavigationFocus()
            }
        }
    }

    /// Focuses the ask left last, else the first ask, else Back. It waits a turn so the target is in the view tree.
    private func restoreFocus() {
        focusGeneration &+= 1
        let generation = focusGeneration
        Task { @MainActor in
            await Task.yield()
            guard generation == focusGeneration else { return }
            focusedTarget = contentFocusTarget
        }
    }

    private var contentFocusTarget: FocusTarget {
        PlinxTVFocusCoordinator.resolvedContentID(
            currentID: lastFocusedRowID,
            availableIDs: orderedRows.map(\.id)
        ).map(FocusTarget.row) ?? .back
    }
    #else
    private var header: some View {
        PlinxPageHeader {
            PlinxChromeButton(systemImage: "chevron.left") {
                dismiss()
            }
            .accessibilityIdentifier("asks.back")
        } title: {
            PlinxPageTitle(Text("requests.myAsks.title", tableName: "Plinx"))
        }
    }
    #endif

    // MARK: - Rows

    private enum Row: Identifiable {
        case seerr(SeerrAsksModel.Ask)
        case youtarr(YoutarrRequest, KidRequestStatus)

        var id: String {
            switch self {
            case let .seerr(ask): "seerr.\(ask.id)"
            case let .youtarr(request, _): "youtarr.\(request.id)"
            }
        }

        var status: KidRequestStatus {
            switch self {
            case let .seerr(ask): ask.status
            case let .youtarr(_, status): status
            }
        }
    }

    private var rows: [Row] {
        let seerrRows = (seerrAsks?.asks ?? []).map(Row.seerr)
        let youtarrRows = (youtarr.model?.requests ?? []).compactMap { request -> Row? in
            KidRequestStatus.youtarr(request.status).map { .youtarr(request, $0) }
        }
        return seerrRows + youtarrRows
    }

    /// The rows in the order the list shows them, grouped by status.
    private var orderedRows: [Row] {
        let rows = rows
        return KidRequestStatus.groupOrder.flatMap { status in rows.filter { $0.status == status } }
    }

    private var isLoading: Bool {
        let youtarrLoading = youtarr.model.map { $0.phase == .idle || $0.phase == .loading } ?? false
        let seerrLoading = seerrAsks.map { $0.phase == .idle || $0.phase == .loading } ?? false
        return youtarrLoading || seerrLoading
    }

    /// Every source the profile has failed. One that answered, even with nothing, shows its answer: a Youtarr key
    /// without request access must not hide the child's Seerr asks behind an error.
    private var hasFailed: Bool {
        guard youtarr.model != nil || seerrAsks != nil else { return false }
        let youtarrFailed: Bool
        if let model = youtarr.model {
            if case .failed = model.phase {
                youtarrFailed = true
            } else {
                youtarrFailed = false
            }
        } else {
            youtarrFailed = true
        }
        let seerrFailed = seerrAsks.map { $0.phase == .failed } ?? true
        return youtarrFailed && seerrFailed
    }

    @ViewBuilder
    private var content: some View {
        let rows = rows
        if rows.isEmpty {
            if isLoading {
                PlinxLoadingStateView(
                    role: .content,
                    label: LocalizedStringResource("requests.myAsks.loading", table: "Plinx"),
                    accessibilityIdentifier: "asks.loading"
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if hasFailed {
                PlinxStateView(
                    .error,
                    title: LocalizedStringResource("requests.myAsks.error", table: "Plinx"),
                    titleIdentifier: "asks.error",
                    onRetry: { Task { await reload() } }
                )
            } else {
                PlinxStateView(
                    .empty,
                    title: LocalizedStringResource("requests.myAsks.empty", table: "Plinx"),
                    message: LocalizedStringResource("requests.myAsks.empty.help", table: "Plinx"),
                    titleIdentifier: "asks.empty"
                )
            }
        } else {
            #if os(tvOS)
            // On the content edge, as the band above; the rows' focus scale runs past it.
            PlinxTVPageScrollView {
                askList(rows)
            }
            .plinxRefreshable {
                await reload()
            }
            #else
            ScrollView {
                askList(rows)
                    .padding(.horizontal, LayoutMetrics.pageMargin)
                    .padding(.vertical, 8)
            }
            .plinxRefreshable {
                await reload()
            }
            #endif
        }
    }

    private func askList(_ rows: [Row]) -> some View {
        LazyVStack(alignment: .leading, spacing: 24) {
            ForEach(KidRequestStatus.groupOrder, id: \.self) { status in
                let group = rows.filter { $0.status == status }
                if !group.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Label {
                            Text(LocalizedStringKey(status.titleKey), tableName: "Plinx")
                        } icon: {
                            Image(systemName: status.systemImage)
                        }
                        .font(.sectionTitle)
                        .foregroundStyle(.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("asks.group.\(status.rawValue)")

                        ForEach(group) { row in
                            rowView(row)
                                #if os(tvOS)
                                .focused($focusedTarget, equals: .row(row.id))
                                #endif
                        }
                    }
                }
            }
            if youtarr.model?.isLoadingNextPage == true {
                PlinxLoadingStateView(role: .inline)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    @ViewBuilder
    private func rowView(_ row: Row) -> some View {
        switch row {
        case let .seerr(ask):
            Button {
                open(ask)
            } label: {
                MyAskRow(
                    title: ask.title.name,
                    subtitle: ask.title.year.map(String.init),
                    status: ask.status,
                    shape: .poster
                ) {
                    SeerrArtworkImage(
                        url: ask.title.posterPath.flatMap { seerr?.services?.catalog.artworkURL(path: $0, width: 92) },
                        title: ask.title.name
                    )
                }
            }
            .buttonStyle(PlinkButtonStyle())
            #if os(tvOS)
                .focusEffectDisabled()
            #endif
                .accessibilityIdentifier("asks.seerr.\(ask.id)")
        case let .youtarr(request, status):
            let video = request.videoYoutubeID.flatMap { youtarr.model?.videoDetails[$0] }
            MyAskRow(
                title: video?.title ?? YoutarrStrings.value("youtarr.requests.video"),
                subtitle: video?.channelTitle,
                status: status,
                shape: .landscape
            ) {
                if let configuration = youtarr.configuration {
                    YoutarrCardArtwork(rawURL: video?.thumbnailUrl, configuration: configuration)
                }
            }
            #if os(tvOS)
            // Not a button, but focusable so the remote can scroll the list.
            .focusable()
            #endif
            .accessibilityIdentifier("asks.youtarr.\(request.id)")
            .task {
                await youtarr.model?.loadVideoDetailIfNeeded(for: request)
            }
            .task {
                await youtarr.model?.loadNextPageIfNeeded(after: request)
            }
        }
    }

    private func open(_ ask: SeerrAsksModel.Ask) {
        if ask.status == .ready, let item = seerr?.libraryItem(for: ask.title.ref) {
            coordinator.showMediaDetail(item)
        } else {
            coordinator.showDiscover(.seerrTitle(ask.title.ref))
        }
    }

    private func reload() async {
        async let youtarrReload: Void = youtarr.model?.reload() ?? ()
        async let seerrReload: Void = seerrAsks?.load() ?? ()
        _ = await (youtarrReload, seerrReload)
    }
}

/// One ask: small artwork, the title, an optional subtitle and the shared status.
private struct MyAskRow<Artwork: View>: View {
    let title: String
    let subtitle: String?
    let status: KidRequestStatus
    let shape: PlinxCardShape
    @ViewBuilder let artwork: () -> Artwork

    #if os(tvOS)
        @Environment(\.isFocused) private var isFocused
        private let artworkHeight: CGFloat = 120
    #else
        private let isFocused = false
        private let artworkHeight: CGFloat = 72
    #endif

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            artwork()
                .frame(width: (artworkHeight * shape.aspectRatio).rounded(), height: artworkHeight)
                .clipShape(RoundedRectangle(cornerRadius: Radius.compact, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: title)
                    .font(.rowTitle)
                    .foregroundStyle(.textPrimary)
                    .lineLimit(2)
                if let subtitle, !subtitle.isEmpty {
                    Text(verbatim: subtitle)
                        .font(.cardMetadata)
                        .foregroundStyle(.textSecondary)
                        .lineLimit(1)
                }
                status.badge
                    .padding(.top, 2)
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: Radius.row, style: .continuous)
                .fill(.surfaceRaised)
        )
        #if os(tvOS)
            .plinxFocusSurface(
                isSelected: false,
                isFocused: isFocused,
                style: PlinxFocusSurfaceStyle(cornerRadius: Radius.row)
            )
        #endif
            .accessibilityElement(children: .combine)
    }
}
