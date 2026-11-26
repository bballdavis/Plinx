import Foundation
import PlinxUI
import SwiftUI

#if canImport(UIKit)
import UIKit

private typealias PlatformImage = UIImage
#elseif canImport(AppKit)
import AppKit

private typealias PlatformImage = NSImage
#endif

/// The main downloads tab: a poster grid (or list) of the active profile's
/// downloads, with an Edit button that opens the parent-gated management list
/// (storage, every download on the device, delete).
///
/// Only downloads `DownloadAccessPolicy` allows are shown: owned by the active
/// profile (`ownerID`) and allowed by the current content policy
/// through `ContentSafetyGate`. Playback goes through the app's single player
/// presentation (`MainCoordinator.showLocalPlayer`), whose player re-checks the
/// title before it loads.
@MainActor
struct PlinxDownloadsGridView: View {
    @Environment(DownloadManager.self) private var downloadManager
    @Environment(ServerRegistry.self) private var registry
    @Environment(SettingsManager.self) private var settingsManager
    @Environment(ParentalAccessCoordinator.self) private var parentalAccessCoordinator
    @EnvironmentObject private var mainCoordinator: MainCoordinator
    @State private var failedDownloadForActions: DownloadItem?
    @State private var failedDownloadActionError: String?
    @State private var showsUnavailableDownload = false
    @State private var showManage = false
    @State private var layoutMode: LayoutMode = .grid
    @State private var viewportSize: CGSize = .zero

    /// Set while Downloads is the whole app (the offline Downloads root): the
    /// connection banner sits above the title row and there is no Back
    /// button, because there is no Home to go back to until the connection
    /// returns. `nil` for the ordinary Downloads tab.
    var offlineRoot: PlinxConnectionRecoveryView.Context?

    private var accessPolicy: DownloadAccessPolicy {
        DownloadAccessPolicy(downloadManager: downloadManager)
    }

    private var visibleDownloads: [DownloadItem] {
        accessPolicy.filter(downloadManager.sortedOwnedItems)
    }

    private enum LayoutMode {
        case grid
        case list

        var iconName: String {
            switch self {
            case .grid:
                return "list.bullet"
            case .list:
                return "square.grid.2x2"
            }
        }
    }

    private var gridSpacing: CGFloat {
        #if os(tvOS)
        18
        #else
        10
        #endif
    }

    private struct GridPosterLayout {
        let posterSize: CGSize
        let posterWidth: CGFloat
        let posterHeight: CGFloat
        let cardWidth: CGFloat
    }

    private var gridPosterHeight: CGFloat {
        #if os(tvOS)
        isPortraitViewport ? 295 : 270
        #else
        isPortraitViewport ? 235 : 220
        #endif
    }

    private var gridTextHeight: CGFloat {
        #if os(tvOS)
        92
        #else
        74
        #endif
    }

    private var gridRowSpacing: CGFloat {
        #if os(tvOS)
        26
        #else
        18
        #endif
    }

    private var gridMinCardWidth: CGFloat {
        #if os(tvOS)
        isPortraitViewport ? 180 : 210
        #else
        isPortraitViewport ? 132 : 148
        #endif
    }

    private var gridMaxCardWidth: CGFloat {
        #if os(tvOS)
        isPortraitViewport ? 280 : 360
        #else
        isPortraitViewport ? 220 : 300
        #endif
    }

    private var gridCardHeight: CGFloat {
        gridPosterHeight + gridTextHeight + 8
    }

    private var isPortraitViewport: Bool {
        let resolvedSize = viewportSize == .zero ? UIScreen.main.bounds.size : viewportSize
        return resolvedSize.height >= resolvedSize.width
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                if visibleDownloads.isEmpty {
                    emptyState
                } else {
                    if layoutMode == .grid {
                        DownloadsAdaptiveFlowLayout(itemSpacing: gridSpacing, rowSpacing: gridRowSpacing) {
                            ForEach(visibleDownloads) { item in
                                gridCell(item)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, LayoutMetrics.pageMargin)
                        .padding(.top, 8)
                        .padding(.bottom, 120)
                    } else {
                        LazyVStack(spacing: 8) {
                            ForEach(visibleDownloads) { item in
                                listRow(item)
                            }
                        }
                        .padding(.horizontal, LayoutMetrics.pageMargin)
                        .padding(.top, 8)
                        .padding(.bottom, 120)
                    }
                }
            }
        }
        .accessibilityIdentifier("downloads.grid.scroll")
        .background {
            GeometryReader { proxy in
                Color.clear
                    .preference(key: DownloadsViewportSizePreferenceKey.self, value: proxy.size)
            }
        }
        .onPreferenceChange(DownloadsViewportSizePreferenceKey.self) { newSize in
            guard newSize != .zero else { return }
            viewportSize = newSize
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            VStack(spacing: 0) {
                if let offlineRoot {
                    PlinxConnectionRecoveryView(
                        context: offlineRoot,
                        downloadsAvailable: true,
                        style: .banner
                    )
                }
                titleRow
            }
        }
        .sheet(isPresented: $showManage) {
            Group {
                if parentalAccessCoordinator.isUnlocked {
                    PlinxDownloadsManageView()
                } else {
                    ParentalGateView(onAllowed: {})
                }
            }
        }
        .onChange(of: showManage) { _, isPresented in
            if !isPresented {
                parentalAccessCoordinator.lock()
            }
        }
        .confirmationDialog(
            Text(failedDownloadForActions?.metadata.title ?? ""),
            isPresented: Binding(
                get: { failedDownloadForActions != nil },
                set: { if !$0 { failedDownloadForActions = nil } }
            ),
            titleVisibility: .visible,
            presenting: failedDownloadForActions
        ) { item in
            Button(String(localized: "downloads.failed.redownload", table: "Plinx")) {
                Task { await redownload(item) }
            }
            .accessibilityIdentifier("downloads.failed.redownload")
            Button(String(localized: "downloads.failed.remove", table: "Plinx"), role: .destructive) {
                Task { await remove(item) }
            }
            .accessibilityIdentifier("downloads.failed.remove")
            Button(String(localized: "common.actions.cancel", table: "Plinx"), role: .cancel) {}
        } message: { _ in
            Text("downloads.failed.message", tableName: "Plinx")
        }
        .alert(
            Text("downloads.failed.redownloadError.title", tableName: "Plinx"),
            isPresented: Binding(
                get: { failedDownloadActionError != nil },
                set: { if !$0 { failedDownloadActionError = nil } }
            )
        ) {
            Button(String(localized: "common.actions.ok", table: "Plinx"), role: .cancel) {}
        } message: {
            Text(failedDownloadActionError ?? "")
        }
        .alert(
            Text("downloads.offline.unavailable.title", tableName: "Plinx"),
            isPresented: $showsUnavailableDownload
        ) {
            Button(String(localized: "common.actions.ok", table: "Plinx"), role: .cancel) {}
        } message: {
            Text("downloads.offline.unavailable.message", tableName: "Plinx")
        }
    }

    // MARK: - Tap handling

    private func handleTap(on item: DownloadItem) {
        switch DownloadTapAction.resolve(for: item, decision: accessPolicy.decision(for: item)) {
        case .play:
            play(item)
        case .showFailureActions:
            failedDownloadForActions = item
        case .none:
            break
        }
    }

    /// Plays the local file through the app's player presentation. The
    /// request carries the download's owner, so watch progress is recorded
    /// for that profile and synchronized once its server is reachable.
    private func play(_ item: DownloadItem) {
        guard accessPolicy.decision(for: item) == .allowed,
              let request = downloadManager.localPlaybackRequest(for: item),
              ContentSafetyGate.shared.isAllowed(request.media)
        else {
            showsUnavailableDownload = true
            return
        }
        mainCoordinator.showLocalPlayer(request)
    }

    private func remove(_ item: DownloadItem) async {
        guard accessPolicy.decision(for: item) == .allowed, item.status == .failed else { return }
        await downloadManager.delete(item)
    }

    /// Restarts a failed download. `DownloadManager`'s retry resumes from the partial
    /// file when iOS kept one, else prepares it again on the server, which goes
    /// through the safety boundary and re-checks the title against the
    /// server's current metadata. When the download cannot be retried in place
    /// (its server's services are not registered yet), a fresh download is
    /// enqueued first and the failed entry removed only once it started, so
    /// nothing is lost while offline.
    private func redownload(_ item: DownloadItem) async {
        guard accessPolicy.decision(for: item) == .allowed, item.status == .failed,
              let current = downloadManager.items.first(where: { $0.id == item.id })
        else { return }

        if downloadManager.canRetry(current) {
            downloadManager.retry(current)
            return
        }
        // A newer copy of the same title is already scheduled or finished:
        // that copy is the redownload, so only the failed entry goes.
        guard current.canRetry(among: downloadManager.items) else {
            await downloadManager.delete(current)
            return
        }
        guard let server = current.identity?.server,
              let services = registry.services(for: server)
        else {
            failedDownloadActionError = String(localized: "downloads.failed.redownloadError.message", table: "Plinx")
            return
        }
        let newDownloadIDs = await downloadManager.enqueueItem(itemID: current.itemID, services: services)
        guard !newDownloadIDs.isEmpty else {
            failedDownloadActionError = String(localized: "downloads.failed.redownloadError.message", table: "Plinx")
            return
        }
        if let stale = downloadManager.items.first(where: { $0.id == item.id }) {
            await downloadManager.delete(stale)
        }
    }

    // MARK: - Header

    private var titleRow: some View {
        ZStack {
            Text("tabs.downloads", tableName: "Plinx")
                .font(.sectionTitle)
                .foregroundStyle(.textPrimary)

            HStack {
                if offlineRoot == nil {
                    chromeButton(systemImage: "chevron.left") {
                        mainCoordinator.tab = .home
                    }
                    .accessibilityIdentifier("downloads.back")
                }

                Spacer()
                HStack(spacing: 12) {
                    chromeButton(systemImage: layoutMode.iconName) {
                        layoutMode = layoutMode == .grid ? .list : .grid
                    }
                    .accessibilityLabel(Text(layoutMode == .grid ? "downloads.layout.list" : "downloads.layout.grid", tableName: "Plinx"))
                    .accessibilityIdentifier("downloads.layout")

                    chromeButton(systemImage: "pencil") {
                        parentalAccessCoordinator.lock()
                        showManage = true
                    }
                    .accessibilityLabel(Text("downloads.manage.open", tableName: "Plinx"))
                    .accessibilityIdentifier("downloads.manage")
                }
            }
        }
        .padding(.horizontal, PlinxPageHeaderMetrics.horizontalPadding)
        .padding(.top, PlinxPageHeaderMetrics.topPadding)
        .padding(.bottom, PlinxPageHeaderMetrics.bottomPadding)
    }

    // MARK: - Grid cells

    private func gridCell(_ item: DownloadItem) -> some View {
        let localPoster = localPosterImage(for: item)
        let layout = gridPosterLayout(for: item, poster: localPoster)

        return VStack(alignment: .leading, spacing: 6) {
            posterCell(
                item,
                poster: localPoster,
                posterSize: layout.posterSize,
                posterWidth: layout.posterWidth,
                posterHeight: layout.posterHeight,
                cardWidth: layout.cardWidth
            )
            metadataLabels(for: item, titleLineLimit: 2)
                .frame(width: layout.cardWidth, height: gridTextHeight, alignment: .topLeading)
        }
        .frame(width: layout.cardWidth, height: gridCardHeight, alignment: .topLeading)
        // Accessibility hooks outside the Button so XCTest finds them as .other elements
        // (Button labels are not traversable as otherElements / descendants in iOS 26).
        // Thumbnail: full poster area (portrait or landscape dimensions drive the frame check).
        .overlay(alignment: .topLeading) {
            Color.clear
                .frame(width: layout.posterWidth, height: layout.posterHeight)
                .accessibilityIdentifier("downloads.thumbnail.\(item.id)")
                .allowsHitTesting(false)
        }
        // Progress: placed at the bottom of the card (non-overlapping with thumbnail above)
        // so iOS 26 doesn't merge the two accessibility elements. Width = track width.
        // Unconditional: this is a geometry hook for testing the progress track layout
        // (width must fit within the thumbnail). The progress bar inside the Button shows
        // only when downloading; this overlay is always present so restoreRunningTasks()
        // resetting status to .failed doesn't make the element disappear before tests query it.
        .overlay(alignment: .bottomLeading) {
            Color.clear
                .frame(width: max(layout.posterWidth - 8, 0), height: gridTextHeight)
                .accessibilityIdentifier("downloads.progress.\(item.id)")
                .allowsHitTesting(false)
        }
    }

    private func posterCell(
        _ item: DownloadItem,
        poster: PlatformImage?,
        posterSize: CGSize,
        posterWidth _: CGFloat,
        posterHeight _: CGFloat,
        cardWidth: CGFloat
    ) -> some View {
        return Button {
            handleTap(on: item)
        } label: {
            // Always use gridPosterHeight so text labels align across mixed portrait/landscape rows.
            // The artwork is centered within the fixed-height area.
            Color.clear
                .frame(width: cardWidth, height: gridPosterHeight)
                .overlay {
                    posterArtwork(
                        for: item,
                        poster: poster,
                        posterSize: posterSize
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                }
        }
        // The card's press, as on every other media card.
        .buttonStyle(PlinkButtonStyle())
        .opacity(item.isPlayable ? 1 : 0.85)
    }

    private func listRow(_ item: DownloadItem) -> some View {
        let isPortrait = item.metadata.prefersPortraitArtwork
        let posterSize = isPortrait ? CGSize(width: 45, height: 68) : CGSize(width: 78, height: 44)

        return Button {
            handleTap(on: item)
        } label: {
            HStack(alignment: .center, spacing: 12) {
                posterImage(for: item)
                    .frame(width: posterSize.width, height: posterSize.height)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.badge, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    metadataLabels(for: item, titleLineLimit: 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .trailing, spacing: 4) {
                    if let downloadedSize = downloadedSize(for: item) {
                        Text(formattedBytes(downloadedSize))
                            .font(.cardMetadata)
                            .foregroundStyle(.textSecondary)
                            .lineLimit(1)
                    }

                    if item.isPlayable {
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: IconSize.rowAction, weight: .semibold))
                            .foregroundStyle(Color.accentColor)
                    }
                }
                .frame(minWidth: item.isPlayable ? 40 : nil, maxHeight: .infinity, alignment: .center)
            }
            .padding(10)
            .background(.surfaceSubtle, in: RoundedRectangle(cornerRadius: Radius.compact, style: .continuous))
        }
        .buttonStyle(PlinkButtonStyle())
        .opacity(item.isPlayable ? 1 : 0.85)
    }

    private func metadataLabels(for item: DownloadItem, titleLineLimit: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(item.metadata.title)
                .font(.cardTitle)
                .foregroundStyle(.textPrimary)
                .lineLimit(titleLineLimit)

            if secondaryLeadingLabel(for: item) != nil || secondaryTrailingLabel(for: item) != nil {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if let secondary = secondaryLeadingLabel(for: item) {
                        Text(secondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)

                    if let trailing = secondaryTrailingLabel(for: item) {
                        Text(trailing)
                            .lineLimit(1)
                    }
                }
                .font(.headline)
                .foregroundStyle(.textSecondary)
            }

            if let tertiary = tertiaryLabel(for: item) {
                Text(tertiary)
                    .font(.headline)
                    .foregroundStyle(.textSecondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func secondaryLeadingLabel(for item: DownloadItem) -> String? {
        switch item.metadata.type {
        case .episode:
            return item.metadata.subtitle
        case .movie:
            return joinedMeta([item.metadata.year.map(String.init), item.metadata.contentRating])
        case .season:
            return item.metadata.parentTitle
        case .series:
            return joinedMeta([item.metadata.contentRating, item.metadata.year.map(String.init)])
        case .clip:
            return item.metadata.year.map(String.init)
        case .collection, .playlist, .folder, .unknown:
            return item.metadata.subtitle
        }
    }

    private func secondaryTrailingLabel(for item: DownloadItem) -> String? {
        guard item.metadata.type == .clip, let duration = item.metadata.duration else {
            return nil
        }

        return duration.mediaDurationText()
    }

    private func tertiaryLabel(for item: DownloadItem) -> String? {
        DownloadStatusText.label(
            for: item,
            isWaitingForWiFi: isWaitingForWiFi(item)
        )
    }

    /// Same rule as the shared downloads list: a transfer that has not
    /// received a byte while Wi-Fi only applies and the device is off Wi-Fi.
    private func isWaitingForWiFi(_ item: DownloadItem) -> Bool {
        item.status == .downloading
            && (item.allowsCellularAccess.map { !$0 } ?? settingsManager.downloads.wifiOnly)
            && downloadManager.isOnWiFi == false
            && item.progress == 0
            && item.bytesWritten == 0
            && item.taskIdentifier != nil
    }

    private func joinedMeta(_ parts: [String?]) -> String? {
        let values = parts.compactMap { value -> String? in
            guard let value, !value.isEmpty else { return nil }
            return value
        }
        guard !values.isEmpty else { return nil }
        return values.joined(separator: " • ")
    }

    private func formattedBytes(_ value: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: value, countStyle: .file)
    }

    private func downloadedSize(for item: DownloadItem) -> Int64? {
        if let fileSize = item.metadata.fileSize, fileSize > 0 {
            return fileSize
        }

        return item.bytesWritten > 0 ? item.bytesWritten : nil
    }

    private func chromeButton(systemImage: String, action: @escaping () -> Void) -> some View {
        PlinxChromeButton(systemImage: systemImage, action: action)
    }

    /// The shared card's artwork (`DownloadPosterCardModel`), with the transfer's capsule and the accent outline of a
    /// running download.
    private func posterArtwork(
        for item: DownloadItem,
        poster: PlatformImage?,
        posterSize: CGSize
    ) -> some View {
        PlinxMediaCard(
            shape: posterSize.width > posterSize.height ? .landscape : .poster,
            width: posterSize.width,
            artworkHeight: posterSize.height,
            title: item.metadata.title,
            showsLabels: false,
            badge: DownloadPosterCardModel.badge(for: item)
        ) {
            posterImageView(poster, kind: item.metadata.type)
        }
        .overlay(alignment: .bottom) {
            // The card's capsule in its place, labeled as a download (the card's own slot is watch progress).
            if let progress = DownloadPosterCardModel.transferProgress(for: item) {
                progress
                    .padding(.horizontal, PlinxCardMetrics.progressInset)
                    .padding(.bottom, PlinxCardMetrics.progressInset)
            }
        }
        .overlay {
            if item.status.isActive {
                RoundedRectangle(cornerRadius: PlinxCardMetrics.cornerRadius, style: .continuous)
                    .strokeBorder(Color.accentColor, lineWidth: 2)
            }
        }
    }

    private func gridPosterLayout(for item: DownloadItem, poster: PlatformImage?) -> GridPosterLayout {
        let posterSize = posterFrameSize(for: item, poster: poster)
        let posterWidth = posterSize.width
        let cardWidth = gridCardWidth(for: posterWidth)
        return GridPosterLayout(
            posterSize: posterSize,
            posterWidth: posterWidth,
            posterHeight: posterSize.height,
            cardWidth: cardWidth
        )
    }

    private func posterFrameSize(for item: DownloadItem, poster: PlatformImage?) -> CGSize {
        // "Other Videos" libraries (Plex agent = "none": personal media, YouTube, home videos)
        // use type=movie but store landscape thumbnails, not portrait movie posters. The only
        // reliable signal at display time is the downloaded poster's aspect ratio. If the poster
        // is wider than tall, render landscape even though prefersPortraitArtwork is true.
        // Note: clip-type items (Plex extras/trailers) can't be downloaded — enqueueItem filters
        // them — so type-based landscape logic is irrelevant for real download items.
        let posterIsLandscape = poster.map { $0.size.width > $0.size.height } ?? false
        let prefersPortrait = !posterIsLandscape && item.metadata.prefersPortraitArtwork

        if prefersPortrait {
            let width = min(gridPosterHeight * DownloadsArtworkLayoutPolicy.portraitAspectRatio, gridMaxCardWidth)
            return CGSize(width: width, height: gridPosterHeight)
        }

        let landscapeHeight = min(gridPosterHeight * DownloadsArtworkLayoutPolicy.portraitAspectRatio, 160)
        let ratio = DownloadsArtworkLayoutPolicy.displayAspectRatio(
            for: item.metadata.resolvedArtworkLayoutStyle,
            imageSize: poster?.size
        )
        let landscapeWidth = min(landscapeHeight * ratio, gridMaxCardWidth)
        return CGSize(width: landscapeWidth, height: landscapeHeight)
    }

    private func gridCardWidth(for posterWidth: CGFloat) -> CGFloat {
        max(posterWidth, gridMinCardWidth)
    }

    private func localPosterImage(for item: DownloadItem) -> PlatformImage? {
        guard let posterURL = downloadManager.localPosterURL(for: item) else { return nil }
        return PlatformImage(contentsOfFile: posterURL.path)
    }

    private func posterImage(for item: DownloadItem) -> some View {
        posterImageView(localPosterImage(for: item), kind: item.metadata.type)
    }

    /// The downloaded poster, or the card's placeholder with the item's type glyph.
    @ViewBuilder
    private func posterImageView(_ image: PlatformImage?, kind: MediaKind) -> some View {
        if let image {
            #if canImport(UIKit)
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
            #elseif canImport(AppKit)
            Image(nsImage: image)
                .resizable()
                .scaledToFill()
            #endif
        } else {
            MediaArtworkPlaceholder(mediaKind: kind)
        }
    }

    // MARK: - Empty state

    private var emptyState: some View {
        PlinxStateView(
            .empty,
            title: LocalizedStringResource("downloads.empty.title", table: "Plinx"),
            message: LocalizedStringResource("downloads.empty.message", table: "Plinx")
        )
        .padding(.vertical, 36)
    }
}

// MARK: - Manage view

/// Parent-only download management, shown inside the parental gate: storage,
/// the active profile's downloads, and every other download on the device
/// (other profiles' downloads, downloads kept without an owner from earlier
/// versions, and titles the current content policy blocks) so a parent can
/// delete them. Nothing here plays.
@MainActor
struct PlinxDownloadsManageView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(DownloadManager.self) private var downloadManager
    @Environment(OfflineCoordinator.self) private var offlineCoordinator
    @Environment(ParentalAccessCoordinator.self) private var parentalAccessCoordinator

    /// Pushed inside Settings (Downloads and storage), under the Settings gate
    /// and navigation bar, instead of in the Downloads tab's own gated sheet.
    var isInSettings = false

    /// The download the parent chose to delete, waiting for confirmation.
    @State private var downloadPendingDeletion: DownloadItem?

    private var profileDownloads: [DownloadItem] {
        DownloadAccessPolicy(downloadManager: downloadManager).filter(downloadManager.sortedOwnedItems)
    }

    /// Listed only while the parental gate is unlocked, so this view fails
    /// closed if it is ever shown outside the gate.
    private var otherDownloads: [DownloadItem] {
        guard parentalAccessCoordinator.isUnlocked else { return [] }
        let profileDownloadIDs = Set(profileDownloads.map(\.id))
        return downloadManager.sortedItems.filter { !profileDownloadIDs.contains($0.id) }
    }

    var body: some View {
        List {
            Section {
                DownloadsStorageSummaryView(summary: downloadManager.storageSummary)
            }

            if profileDownloads.isEmpty, otherDownloads.isEmpty {
                Text("downloads.empty.message", tableName: "Plinx")
                    .foregroundStyle(.textSecondary)
            }

            if !profileDownloads.isEmpty {
                Section {
                    ForEach(profileDownloads) { item in
                        row(item)
                    }
                }
            }

            if !otherDownloads.isEmpty {
                Section {
                    ForEach(otherDownloads) { item in
                        row(item)
                    }
                } header: {
                    Text("offline.downloads.others")
                } footer: {
                    Text("offline.downloads.others.footer")
                }
            }
        }
        .modifier(ManageChrome(isInSettings: isInSettings, header: manageHeader))
        // An alert rather than a dialog: it always shows Cancel next to Delete.
        .alert(
            Text(downloadPendingDeletion?.metadata.title ?? ""),
            isPresented: Binding(
                get: { downloadPendingDeletion != nil },
                set: { if !$0 { downloadPendingDeletion = nil } }
            ),
            presenting: downloadPendingDeletion
        ) { item in
            Button(role: .destructive) {
                Task { await downloadManager.delete(item) }
            } label: {
                Text("downloads.manage.delete.confirm.action", tableName: "Plinx")
            }
            .accessibilityIdentifier("downloads.manage.delete.confirm")
            Button("common.actions.cancel", role: .cancel) {}
        } message: { _ in
            Text("downloads.manage.delete.confirm.message", tableName: "Plinx")
        }
        .task {
            // Queued downloads waiting for a connection start as soon as the
            // monitor sees one.
            offlineCoordinator.availability.refresh()
        }
    }

    /// The Downloads tab's sheet draws its own Back button; inside Settings
    /// the navigation bar does.
    private struct ManageChrome<Header: View>: ViewModifier {
        let isInSettings: Bool
        let header: Header

        func body(content: Content) -> some View {
            if isInSettings {
                content
                    .plinxSettingsListPage(title: Text("settings.downloads.manage"))
                    .accessibilityIdentifier("settings.downloads.manage.screen")
            } else {
                content
                    .safeAreaInset(edge: .top, spacing: 0) {
                        header
                    }
                    .toolbar(.hidden, for: .navigationBar)
            }
        }
    }

    private func row(_ item: DownloadItem) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(item.metadata.title)
                    .font(.headline)
                    .lineLimit(2)

                if let subtitle = item.metadata.subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.textSecondary)
                        .lineLimit(1)
                }

                if let status = DownloadStatusText.label(for: item, isWaitingForWiFi: false) {
                    Text(status)
                        .font(.caption)
                        .foregroundStyle(.textSecondary)
                }

                if let qualitySummary = qualitySummary(for: item) {
                    Text(qualitySummary)
                        .font(.caption2)
                        .foregroundStyle(.textSecondary)
                        .lineLimit(2)
                }

                if let sizeSummary = sizeSummary(for: item) {
                    Text(sizeSummary)
                        .font(.caption2)
                        .foregroundStyle(.textSecondary)
                        .lineLimit(1)
                }

                if item.status == .failed, let errorMessage = item.errorMessage {
                    Text(errorMessage)
                        .font(.caption2)
                        .foregroundStyle(.destructive)
                        .lineLimit(2)
                }
            }

            Spacer()

            if item.status.isActive {
                ProgressView(value: DownloadStatusText.progressValue(for: item))
                    .frame(width: 90)
            }

            Button(role: .destructive) {
                downloadPendingDeletion = item
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("common.actions.delete"))
            .accessibilityIdentifier("downloads.manage.delete.\(item.id)")
        }
        .padding(.vertical, 4)
    }

    private var manageHeader: some View {
        HStack(spacing: 12) {
            PlinxChromeButton(systemImage: "chevron.left") {
                dismiss()
            }
            Spacer()
        }
        .padding(.horizontal, PlinxPageHeaderMetrics.horizontalPadding)
        .padding(.top, PlinxPageHeaderMetrics.topPadding)
        .padding(.bottom, PlinxPageHeaderMetrics.bottomPadding)
    }

    /// The version and, when it is not the original file, the quality that
    /// was requested and the one the server produced.
    private func qualitySummary(for item: DownloadItem) -> String? {
        let requested = item.metadata.requestedQuality
        let effective = item.metadata.effectiveQuality
        let quality: String? = if requested.isOriginal, effective.isOriginal {
            nil
        } else {
            String.localizedStringWithFormat(
                NSLocalizedString("downloads.manage.quality", tableName: "Plinx", comment: ""),
                requested.title,
                effective.title
            )
        }
        let parts = [item.metadata.versionLabel, quality].compactMap { value -> String? in
            guard let value, !value.isEmpty else { return nil }
            return value
        }
        return parts.isEmpty ? nil : parts.joined(separator: " • ")
    }

    private func sizeSummary(for item: DownloadItem) -> String? {
        guard item.status == .completed, let fileSize = item.metadata.fileSize, fileSize > 0 else {
            return nil
        }
        return String(localized: "downloads.status.completed \(Self.formattedBytes(fileSize))")
    }

    private static func formattedBytes(_ value: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: value, countStyle: .file)
    }
}

// MARK: - Status text

/// Status line and progress of a download, shared by the grid, the list and
/// the management view.
enum DownloadStatusText {
    static func label(for item: DownloadItem, isWaitingForWiFi: Bool) -> String? {
        switch item.status {
        case .queued:
            return String(localized: "downloads.status.queued", table: "Plinx")
        case .preparing:
            // While the server transcodes, `progress` is its preparation progress.
            return String.localizedStringWithFormat(
                NSLocalizedString("downloads.status.preparing %lld", tableName: "Plinx", comment: ""),
                percent(item.progress)
            )
        case .downloading:
            if isWaitingForWiFi {
                return String(localized: "downloads.status.waitingForWiFi")
            }
            if item.totalBytes <= 0, item.bytesWritten > 0 {
                // A live transcode sends no length: show what has arrived.
                let received = ByteCountFormatter.string(fromByteCount: item.bytesWritten, countStyle: .file)
                return String(localized: "downloads.status.downloadingBytes \(received)")
            }
            return String.localizedStringWithFormat(
                NSLocalizedString("downloads.status.downloading %lld", tableName: "Plinx", comment: ""),
                percent(item.progress)
            )
        case .completed:
            return nil
        case .failed:
            return String(localized: "downloads.status.failed", table: "Plinx")
        }
    }

    /// `nil` (an indeterminate bar) while a transfer of unknown length is
    /// receiving data.
    static func progressValue(for item: DownloadItem) -> Double? {
        if item.status == .downloading, item.totalBytes <= 0, item.bytesWritten > 0 {
            return nil
        }
        return min(max(item.progress, 0), 1)
    }

    private static func percent(_ progress: Double) -> Int64 {
        Int64((min(max(progress, 0), 1) * 100).rounded())
    }
}

private struct DownloadsViewportSizePreferenceKey: PreferenceKey {
    static var defaultValue: CGSize = .zero

    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        let next = nextValue()
        if next != .zero {
            value = next
        }
    }
}

private struct DownloadsAdaptiveFlowLayout: Layout {
    let itemSpacing: CGFloat
    let rowSpacing: CGFloat

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache _: inout ()
    ) -> CGSize {
        let frames = arrangedFrames(for: subviews, in: proposal.width)
        guard let lastFrame = frames.last else {
            return CGSize(width: proposal.width ?? 0, height: 0)
        }

        let contentWidth = frames.map(\.maxX).max() ?? 0
        return CGSize(
            width: proposal.width ?? contentWidth,
            height: lastFrame.maxY
        )
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal _: ProposedViewSize,
        subviews: Subviews,
        cache _: inout ()
    ) {
        let frames = arrangedFrames(for: subviews, in: bounds.width)

        for (subview, frame) in zip(subviews, frames) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(width: frame.width, height: frame.height)
            )
        }
    }

    private func arrangedFrames(for subviews: Subviews, in availableWidth: CGFloat?) -> [CGRect] {
        let maxWidth = max(availableWidth ?? UIScreen.main.bounds.width, 1)
        var frames: [CGRect] = []
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            let width = min(size.width, maxWidth)
            let height = size.height

            if currentX > 0, currentX + width > maxWidth {
                currentX = 0
                currentY += rowHeight + rowSpacing
                rowHeight = 0
            }

            frames.append(CGRect(x: currentX, y: currentY, width: width, height: height))
            currentX += width + itemSpacing
            rowHeight = max(rowHeight, height)
        }

        return frames
    }
}
