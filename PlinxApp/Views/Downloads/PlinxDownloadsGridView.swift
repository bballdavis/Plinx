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
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @EnvironmentObject private var mainCoordinator: MainCoordinator
    @State private var failedDownloadForActions: DownloadItem?
    @State private var failedDownloadActionError: String?
    @State private var showsUnavailableDownload = false
    @State private var showManage = false
    @State private var layoutMode: LayoutMode = .grid
    /// The grid page's width, measured by `libraryGridPageWidth`. Zero until the first layout pass.
    @State private var gridContainerWidth: CGFloat = 0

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

    /// The metadata block under each poster (two title lines and two metadata lines) is at least this tall, so rows
    /// keep one rhythm at the default text size. Larger Dynamic Type sizes grow the block, and the row with it, rather
    /// than letting the text run over the next row's posters.
    private let gridTextMinimumHeight: CGFloat = 74

    private let gridRowSpacing: CGFloat = 18

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                // Filtered once per pass: the access filter reads the offline store for every download.
                let downloads = visibleDownloads
                if downloads.isEmpty {
                    emptyState
                } else {
                    if layoutMode == .grid {
                        let entries = gridEntries(for: downloads)
                        let columns = DownloadsGridLayoutPolicy.columns(
                            for: entries.map(\.entry),
                            availableWidth: libraryGridAvailableWidth(containerWidth: gridContainerWidth),
                            heightIsCompact: verticalSizeClass == .compact
                        )
                        gridRows(entries, columns: columns)
                            .frame(width: columns.metrics.contentWidth, alignment: .leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, libraryGridHorizontalPadding)
                            .padding(.top, 8)
                            .padding(.bottom, 120)
                    } else {
                        LazyVStack(spacing: 8) {
                            ForEach(downloads) { item in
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
        .libraryGridPageWidth($gridContainerWidth)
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
        PlinxPageHeader {
            if offlineRoot == nil {
                chromeButton(systemImage: "chevron.left") {
                    mainCoordinator.tab = .home
                }
                .accessibilityIdentifier("downloads.back")
            }
        } title: {
            // The offline root is a tab of its own; otherwise Downloads opens with a Back button, as a page.
            PlinxPageTitle(Text("tabs.downloads", tableName: "Plinx"), role: offlineRoot == nil ? .page : .tab)
        } trailing: {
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

    // MARK: - Grid cells

    /// One download with its decoded poster and the artwork shape the grid draws for it. Decoded once per pass.
    private struct GridEntry {
        let item: DownloadItem
        let poster: PlatformImage?
        let entry: DownloadsGridLayoutPolicy.Entry
    }

    private func gridEntries(for downloads: [DownloadItem]) -> [GridEntry] {
        downloads.map { item in
            let poster = localPosterImage(for: item)
            let artwork = DownloadsGridLayoutPolicy.artwork(
                for: item.metadata.resolvedArtworkLayoutStyle,
                imageSize: poster?.size
            )
            return GridEntry(
                item: item,
                poster: poster,
                entry: DownloadsGridLayoutPolicy.Entry(id: item.id, artwork: artwork)
            )
        }
    }

    /// The poster grid. Rows are not lazy, so every card stays built with its accessibility hooks, even when it is
    /// scrolled off screen. Rows and cards are keyed by download id, never by position, so a re-sorted or removed
    /// download keeps its own cell.
    private func gridRows(_ entries: [GridEntry], columns: DownloadsGridLayoutPolicy.Columns) -> some View {
        let rows = DownloadsGridLayoutPolicy.rows(for: entries.map(\.entry), columns: columns)
        let entriesByID = Dictionary(entries.map { ($0.item.id, $0) }, uniquingKeysWith: { first, _ in first })

        return VStack(alignment: .leading, spacing: gridRowSpacing) {
            ForEach(rows) { row in
                HStack(alignment: .top, spacing: 0) {
                    ForEach(row.placements) { placement in
                        if let cell = entriesByID[placement.id] {
                            gridCell(
                                cell.item,
                                poster: cell.poster,
                                placement: placement,
                                posterAreaHeight: row.posterAreaHeight
                            )
                            .padding(.leading, placement.leadingGap)
                        }
                    }
                }
            }
        }
    }

    private func gridCell(
        _ item: DownloadItem,
        poster: PlatformImage?,
        placement: DownloadsGridLayoutPolicy.Placement,
        posterAreaHeight: CGFloat
    ) -> some View {
        let cellWidth = placement.cellWidth
        let posterSize = placement.posterSize
        let captionSpacing: CGFloat = 6

        return VStack(alignment: .leading, spacing: captionSpacing) {
            posterCell(
                item,
                poster: poster,
                posterSize: posterSize,
                slotHeight: posterAreaHeight,
                cellWidth: cellWidth
            )
            metadataLabels(for: item, titleLineLimit: 2)
                .frame(width: cellWidth, alignment: .topLeading)
                .frame(minHeight: gridTextMinimumHeight, alignment: .topLeading)
        }
        .frame(width: cellWidth, alignment: .topLeading)
        // Accessibility hooks outside the Button so XCTest finds them as .other elements
        // (Button labels are not traversable as otherElements / descendants in iOS 26).
        // Thumbnail: the artwork's own frame (portrait or landscape dimensions drive the frame check), on the bottom
        // edge of the row's poster slot, where the artwork is drawn. The wrapper is not hit-testable, so the Button
        // keeps every tap.
        .overlay(alignment: .topLeading) {
            Color.clear
                .frame(width: cellWidth, height: posterAreaHeight)
                .overlay(alignment: .bottomLeading) {
                    Color.clear
                        .frame(width: posterSize.width, height: posterSize.height)
                        .accessibilityIdentifier("downloads.thumbnail.\(item.id)")
                }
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
                .frame(width: max(posterSize.width - 8, 0), height: gridTextMinimumHeight)
                .accessibilityIdentifier("downloads.progress.\(item.id)")
                .allowsHitTesting(false)
        }
    }

    private func posterCell(
        _ item: DownloadItem,
        poster: PlatformImage?,
        posterSize: CGSize,
        slotHeight: CGFloat,
        cellWidth: CGFloat
    ) -> some View {
        return Button {
            handleTap(on: item)
        } label: {
            // The row's shared poster slot. The artwork sits on the slot's bottom edge, so the titles below it line up
            // across the row.
            Color.clear
                .frame(width: cellWidth, height: slotHeight)
                .overlay {
                    posterArtwork(
                        for: item,
                        poster: poster,
                        posterSize: posterSize
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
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
        PlinxPageHeader {
            PlinxChromeButton(systemImage: "chevron.left") {
                dismiss()
            }
        }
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
