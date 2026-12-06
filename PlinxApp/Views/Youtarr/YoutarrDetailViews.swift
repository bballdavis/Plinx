import SwiftUI
import PlinxCore
import PlinxUI

struct YoutarrVideoDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: YoutarrVideoDetailViewModel

    let video: YoutarrVideo
    let configuration: YoutarrConfiguration
    let requestState: YoutarrVideoActionState
    let requestAction: () -> Void

    #if os(tvOS)
    private enum FocusTarget: Hashable {
        case back
        case request
    }

    @FocusState private var focusedTarget: FocusTarget?
    #endif

    init(
        video: YoutarrVideo,
        configuration: YoutarrConfiguration,
        requestState: YoutarrVideoActionState,
        requestAction: @escaping () -> Void
    ) {
        self.video = video
        self.configuration = configuration
        self.requestState = requestState
        self.requestAction = requestAction
        _viewModel = StateObject(
            wrappedValue: YoutarrVideoDetailViewModel(
                video: video,
                configuration: configuration
            )
        )
    }

    var body: some View {
        ZStack {
            PlinxAmbientBackground()
                .accessibilityIdentifier("youtarr.details.screen")

            VStack(spacing: 0) {
                detailHeader

                #if os(tvOS)
                // On the content edge, as Back above: a readable column, not centered.
                PlinxTVPageScrollView {
                    detailColumn
                }
                #else
                ScrollView {
                    detailColumn
                        .padding(.horizontal, 20)
                        .padding(.bottom, 32)
                }
                #endif
            }
        }
        .task {
            await viewModel.load()
        }
        #if os(tvOS)
        // The sheet always opens on Back. Ask sends the request at once, with no confirmation step, so the sheet
        // never moves the focus to it, not even for a child who selects a card twice quickly; the child moves to it.
        .defaultFocus($focusedTarget, .back)
        .onAppear {
            // Back is the fallback only while nothing has moved the focus. It waits a turn so the target is in the view
            // tree, and it never undoes a move the child already made.
            Task { @MainActor in
                await Task.yield()
                if focusedTarget == nil {
                    focusedTarget = .back
                }
            }
        }
        #endif
    }

    private var detailColumn: some View {
        VStack(alignment: .leading, spacing: 20) {
            YoutarrThumbnailView(
                rawURL: viewModel.detail?.thumbnailUrl ?? video.thumbnailUrl,
                configuration: configuration,
                aspectRatio: 16 / 9
            )
            .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))

            YoutarrWideRequestControl(
                video: video,
                state: requestState,
                action: requestAction
            )
            #if os(tvOS)
            .focused($focusedTarget, equals: .request)
            #endif

            primaryInformation

            if viewModel.phase == .loading {
                PlinxLoadingStateView(
                    role: .inline,
                    label: LocalizedStringResource("youtarr.details.loading", table: "Plinx")
                )
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
            }

            if case .failed(let message) = viewModel.phase {
                PlinxStateView(
                    .error,
                    title: LocalizedStringResource("youtarr.details.error", table: "Plinx"),
                    verbatimMessage: message,
                    titleIdentifier: "youtarr.details.error",
                    actionIdentifier: "youtarr.explore.retry",
                    onRetry: retryDetails
                )
                .frame(minHeight: 180)
            }

            if let detail = viewModel.detail {
                fullInformation(detail)
                    .accessibilityIdentifier("youtarr.details.loaded")
            } else if let description = video.description,
                      !description.isEmpty {
                descriptionSection(description)
            }
        }
        .frame(maxWidth: 820, alignment: .leading)
    }

    private var detailHeader: some View {
        #if os(tvOS)
            // The pushed-page band, in a sheet: Back and the title on the content edge. Up from Ask reaches Back.
            PlinxTVPageContextRow(title: Text("youtarr.details.title", tableName: "Plinx"), clearsShell: false) {
                Button {
                    dismiss()
                } label: {
                    PlinxTVBackButtonLabel()
                }
                .buttonStyle(.plinx(.secondary, width: .fit))
                .focusEffectDisabled()
                .focused($focusedTarget, equals: .back)
                // Down from Back reaches Request, which sits under Back's leading edge. Naming the route keeps it
                // deterministic. When Request can't be pressed this route stands aside and the focus engine takes
                // Down (to Retry, when the details failed to load).
                .onMoveCommand { direction in
                    guard direction == .down, !requestState.preventsSubmission else { return }
                    focusedTarget = .request
                }
                .accessibilityIdentifier("youtarr.details.close")
            }
        #else
            PlinxPageHeader {
                PlinxPageTitle(Text("youtarr.details.title", tableName: "Plinx"))
            } trailing: {
                closeButton
            }
        #endif
    }

    #if !os(tvOS)
    private var closeButton: some View {
        PlinxChromeButton(systemImage: "xmark") {
            dismiss()
        }
        .accessibilityLabel(Text("common.close", tableName: "Plinx"))
        .accessibilityIdentifier("youtarr.details.close")
    }
    #endif

    private var primaryInformation: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(viewModel.detail?.title ?? video.title)
                .font(.tileTitle)
                .foregroundStyle(.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Text(viewModel.detail?.channelTitle ?? video.channelTitle)
                .font(.rowTitle)
                .foregroundStyle(.textSecondary)

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: Self.factChipMinimumWidth), alignment: .leading)],
                alignment: .leading,
                spacing: 10
            ) {
                if let rating = viewModel.detail?.rating ?? video.rating {
                    detailChip(
                        rating.displayValue,
                        systemImage: "checkmark.shield"
                    )
                }
                if let duration = viewModel.detail?.duration ?? video.duration {
                    detailChip(
                        duration.displayValue,
                        systemImage: "clock"
                    )
                }
                if let published = formattedPublishedDate {
                    detailChip(
                        published,
                        systemImage: "calendar"
                    )
                }
                if let views = compactCount(viewModel.detail?.metadata?.viewCount) {
                    detailChip(
                        views + " " + YoutarrStrings.value("youtarr.details.views"),
                        systemImage: "play.rectangle"
                    )
                }
                if let likes = compactCount(viewModel.detail?.metadata?.likeCount) {
                    detailChip(
                        likes + " " + YoutarrStrings.value("youtarr.details.likes"),
                        systemImage: "hand.thumbsup"
                    )
                }
            }
        }
    }

    @ViewBuilder
    private func fullInformation(_ detail: YoutarrVideoDetail) -> some View {
        if let description = detail.metadata?.description, !description.isEmpty {
            descriptionSection(description)
        }

        let rows = technicalRows(detail)
        if !rows.isEmpty {
            detailSection(titleKey: "youtarr.details.videoInformation") {
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        HStack(alignment: .firstTextBaseline, spacing: 16) {
                            Text(row.0)
                                .foregroundStyle(.textSecondary)
                            Spacer()
                            Text(row.1)
                                .foregroundStyle(.textPrimary)
                                .multilineTextAlignment(.trailing)
                        }
                        .font(.facts)
                        .padding(.vertical, 10)

                        if index < rows.count - 1 {
                            PlinxHairline()
                        }
                    }
                }
                .padding(.horizontal, 14)
                .background(
                    RoundedRectangle(cornerRadius: Radius.row, style: .continuous)
                        .fill(.surfaceSubtle)
                )
            }
        }

        if let tags = detail.metadata?.tags, !tags.isEmpty {
            detailSection(titleKey: "youtarr.details.tags") {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(tags.prefix(16), id: \.self) { tag in
                            Text(tag)
                                .modifier(YoutarrDetailChipStyle())
                        }
                    }
                }
            }
        }
    }

    private func descriptionSection(_ description: String) -> some View {
        detailSection(titleKey: "youtarr.details.description") {
            Text(description)
                .font(.bodyText)
                .foregroundStyle(.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func detailSection<Content: View>(
        titleKey: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(LocalizedStringKey(titleKey), tableName: "Plinx")
                .font(.sectionTitle)
                .foregroundStyle(.textPrimary)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }

    /// The narrowest column of the fact chips. Apple TV's metadata role is larger, so its columns are wider: at the
    /// iPhone width a date or a view count was cut short.
    private static var factChipMinimumWidth: CGFloat {
        #if os(tvOS)
            280
        #else
            118
        #endif
    }

    private func detailChip(_ text: String, systemImage: String) -> some View {
        Label(text, systemImage: systemImage)
            .lineLimit(1)
            .modifier(YoutarrDetailChipStyle())
    }

    private var formattedPublishedDate: String? {
        let raw = viewModel.detail?.publishedAt ?? video.publishedAt
        guard let raw else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = formatter.date(from: raw) else { return nil }
        return date.formatted(date: .abbreviated, time: .omitted)
    }

    private func compactCount(_ value: Int?) -> String? {
        value?.formatted(.number.notation(.compactName))
    }

    private func technicalRows(
        _ detail: YoutarrVideoDetail
    ) -> [(String, String)] {
        var rows: [(String, String)] = []
        if let categories = detail.metadata?.categories, !categories.isEmpty {
            rows.append((
                YoutarrStrings.value("youtarr.details.category"),
                categories.joined(separator: ", ")
            ))
        }
        if let availability = detail.metadata?.availability ?? detail.availability,
           !availability.isEmpty {
            rows.append((
                YoutarrStrings.value("youtarr.details.availability"),
                availability.capitalized
            ))
        }
        if let language = detail.metadata?.language, !language.isEmpty {
            rows.append((
                YoutarrStrings.value("youtarr.details.language"),
                language.uppercased()
            ))
        }
        if let resolution = resolutionDescription(detail) {
            rows.append((
                YoutarrStrings.value("youtarr.details.resolution"),
                resolution
            ))
        }
        if let fps = detail.metadata?.fps {
            rows.append((
                YoutarrStrings.value("youtarr.details.frameRate"),
                String(format: "%.0f fps", fps)
            ))
        }
        if let available = detail.metadata?.availableResolutions, !available.isEmpty {
            rows.append((
                YoutarrStrings.value("youtarr.details.availableResolutions"),
                available.sorted().map { "\($0)p" }.joined(separator: ", ")
            ))
        }
        if let followers = compactCount(detail.metadata?.channelFollowerCount) {
            rows.append((
                YoutarrStrings.value("youtarr.details.channelFollowers"),
                followers
            ))
        }
        return rows
    }

    private func resolutionDescription(_ detail: YoutarrVideoDetail) -> String? {
        if let resolution = detail.metadata?.resolution, !resolution.isEmpty {
            return resolution
        }
        if let width = detail.metadata?.width, let height = detail.metadata?.height {
            return "\(width) × \(height)"
        }
        return detail.videoResolution
    }

    private func retryDetails() {
        Task { @MainActor in
            await viewModel.retry()
        }
    }
}

/// Video Details' one action, drawn like the Seerr title page's: Ask is the primary button, and a state the child
/// can't act on is a disabled secondary button, so it still reads as the page's action.
private struct YoutarrWideRequestControl: View {
    let video: YoutarrVideo
    let state: YoutarrVideoActionState
    let action: () -> Void

    var body: some View {
        switch state {
        case .eligible:
            actionButton(
                title: YoutarrStrings.value("youtarr.request.action"),
                systemImage: "arrow.down.to.line.compact"
            )

        case .failed:
            actionButton(
                title: YoutarrStrings.value("youtarr.request.retry"),
                systemImage: "arrow.clockwise"
            )

        case .submitting:
            stateButton {
                HStack(spacing: 10) {
                    PlinxLoadingStateView(role: .inline)
                    Text("youtarr.request.submitting", tableName: "Plinx")
                }
            }
            .accessibilityIdentifier("youtarr.request.submitting.\(video.youtubeId)")

        case .requested:
            if let kidStatus = state.requestedKidStatus {
                // The shared kid status, as in My asks.
                stateButton {
                    Label {
                        Text(LocalizedStringKey(kidStatus.titleKey), tableName: "Plinx")
                    } icon: {
                        Image(systemName: kidStatus.systemImage)
                    }
                }
                .accessibilityIdentifier("youtarr.details.status.\(kidStatus.rawValue)")
            } else {
                // Youtarr confirmed a request without saying where it is: Asked, as the card's state line says.
                stateButton {
                    Label {
                        Text("discover.card.status.asked", tableName: "Plinx")
                    } icon: {
                        Image(systemName: "clock.fill")
                    }
                }
                .accessibilityIdentifier("youtarr.details.status.asked")
            }

        case .downloaded:
            stateButton {
                Label(
                    YoutarrStrings.value("youtarr.explore.downloaded"),
                    systemImage: "checkmark.circle.fill"
                )
            }

        case .unavailable:
            stateButton {
                Label(
                    YoutarrStrings.value("youtarr.explore.unavailable"),
                    systemImage: "lock.fill"
                )
            }
        }
    }

    private func actionButton(title: String, systemImage: String) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
        }
        .buttonStyle(.plinx(.primary))
        .accessibilityIdentifier("youtarr.details.request.\(video.youtubeId)")
    }

    private func stateButton<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        Button {} label: {
            content()
        }
        .buttonStyle(.plinx(.secondary))
        .disabled(true)
    }
}

/// A fact or tag on Video Details: a resting chip.
private struct YoutarrDetailChipStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.cardMetadata.weight(.semibold))
            .foregroundStyle(.textSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(.surfaceRaised, in: Capsule())
    }
}
