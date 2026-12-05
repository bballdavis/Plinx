import SwiftUI
import UIKit
import PlinxUI

/// The kid-facing library list: the active profile's visible libraries as
/// banner tiles. Data comes from the shared `LibraryViewModel`; the banner
/// artwork is its library preview, which `SafeMediaServices` builds only from
/// titles the parent's policy allows.
struct PlinxLibraryView: View {
    @State var viewModel: LibraryViewModel
    var topContent: AnyView? = nil
    var onSelectLibrary: (Library) -> Void
    var onRequestShellNavigationFocus: () -> Void = {}
    var contentFocusRequest: Int = 0
    @State private var artworkRefreshToken = UUID()
    /// Hot-reload order of each library's backdrops, so every reload shows a new arrangement.
    @State private var shuffledArtworks: [LibraryIdentity: [ArtworkResource]] = [:]
    @AppStorage(LibraryCardLayoutPolicy.hotReloadLibraryArtworkStorageKey)
    private var hotReloadLibraryArtwork = false
    @AppStorage(LibraryCardLayoutPolicy.bannerArtworkCountStorageKey)
    private var storedBannerArtworkCount = 0

    @Environment(ServerRegistry.self) private var registry
    #if os(tvOS)
    @EnvironmentObject private var tvFocusCoordinator: PlinxTVFocusCoordinator
    @FocusState private var focusedLibraryID: LibraryIdentity?
    @State private var contentFocusGeneration = 0
    #else
    /// Whether the window has a side status area (an iPhone Duo, open or closed), which the banners run under.
    @State private var hasSideStatusArea = false
    #endif

    /// Hidden libraries (the parent's "Visible Libraries" setting) never reach this list.
    private var libraries: [Library] {
        PlinxLibraryVisibility.browsableLibraries(viewModel.visibleLibraries)
    }

    var body: some View {
        Group {
            if viewModel.isLoading && libraries.isEmpty {
                PlinxLoadingStateView(
                    role: .content,
                    label: LocalizedStringResource(
                        "library.loading.plinx",
                        table: "Plinx"
                    ),
                    accessibilityIdentifier: "library.loading"
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .ignoresSafeArea(.container, edges: .horizontal)
            } else if viewModel.errorMessage != nil, libraries.isEmpty {
                PlinxStateView(.error, onRetry: { Task { await viewModel.load() } })
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                libraryList
            }
        }
        .task(id: registry.readyServers) {
            // Servers joining or leaving the profile update the list in place.
            await viewModel.load()
            await viewModel.syncServers()
        }
        .onAppear {
            if hotReloadLibraryArtwork {
                artworkRefreshToken = UUID()
            }
        }
        .onChange(of: ContentSafetyGate.shared.revision) { _, _ in
            // Previews were sampled under the old policy.
            viewModel.previews = [:]
            shuffledArtworks = [:]
            artworkRefreshToken = UUID()
        }
        #if os(tvOS)
        .onChange(of: libraries.map(\.identity)) { oldIDs, ids in
            guard focusedLibraryID != nil else { return }
            focusedLibraryID = PlinxTVFocusCoordinator.resolvedContentID(
                currentID: focusedLibraryID,
                previousIDs: oldIDs,
                availableIDs: ids
            )
        }
        .onChange(of: contentFocusRequest) { _, _ in
            requestContentFocus()
        }
        .onChange(of: focusedLibraryID) { _, id in
            guard let id else { return }
            tvFocusCoordinator.rememberContentTarget(id, in: .library)
        }
        #endif
    }

    private var libraryList: some View {
        let libraries = libraries
        return ScrollView {
            LazyVStack(spacing: libraryListSpacing) {
                if let topContent {
                    topContent
                }

                ForEach(Array(libraries.enumerated()), id: \.element.identity) { rowIndex, library in
                    // On Apple TV the banners stand in the safe area, so they run from one content edge
                    // (`LayoutMetrics.tvContentEdgeInset`) to the other with no padding of their own; only the
                    // focused banner's scale reaches past them.
                    libraryTile(library, rowIndex: rowIndex, libraries: libraries)
                        #if !os(tvOS)
                        .padding(.horizontal, PlinxRootContentMetrics.horizontalMargin)
                        // On an iPhone Duo the banners span the whole display, under its side status area, with the
                        // margin counted from the display edges. The header above keeps its safe inset, and a
                        // phone's camera housing never counts as a side status area.
                        .ignoresSafeArea(.container, edges: hasSideStatusArea ? .horizontal : [])
                        #endif
                }
            }
            #if os(tvOS)
            .padding(.top, tvShellClearance)
            #endif
            // On iPhone and iPad the header (`PlinxPageHeader`) brings its own top inset.
            .padding(.bottom, bottomContentPadding)
        }
        #if !os(tvOS)
        .onGeometryChange(for: Bool.self) { proxy in
            LayoutMetrics.sideStatusAreaInsets(proxy.safeAreaInsets) != EdgeInsets()
        } action: { hasSideStatusArea = $0 }
        #endif
    }

    @ViewBuilder
    private func libraryTile(_ library: Library, rowIndex: Int, libraries: [Library]) -> some View {
        let tileBody = LibraryTileBody(
            library: library,
            bannerArtworks: bannerArtworks(for: library),
            tileHeight: libraryTileHeight,
            artworkRefreshToken: artworkRefreshToken,
            ensureArtwork: { library in
                await loadArtwork(for: library)
            },
            placeholder: { libraryPlaceholder(for: $0) },
            adaptiveArtwork: { artworks, size in
                adaptiveLibraryArtwork(
                    artworks: artworks,
                    size: size,
                    placeholder: libraryPlaceholder(for: library)
                )
            }
        )

        #if os(tvOS)
        Button {
            onSelectLibrary(library)
        } label: {
            tileBody
        }
            .buttonStyle(PlinkButtonStyle())
            .focusEffectDisabled()
            .focused($focusedLibraryID, equals: library.identity)
            .plinxFocusSurface(
                isSelected: false,
                isFocused: focusedLibraryID == library.identity,
                style: PlinxFocusSurfaceStyle(
                    focusedScale: 1.05,
                    focusedShadowRadius: 30,
                    cornerRadius: Radius.glass
                )
            )
            .contentShape(RoundedRectangle(cornerRadius: Radius.glass, style: .continuous))
            .onMoveCommand { direction in
                handleMoveCommand(direction, fromRow: rowIndex, libraries: libraries)
            }
        #else
        Button { onSelectLibrary(library) } label: {
            tileBody
        }
        .buttonStyle(.plain)
        #endif
    }

    private func bannerArtworks(for library: Library) -> [ArtworkResource] {
        shuffledArtworks[library.identity] ?? viewModel.artworks(for: library)
    }

    private func loadArtwork(for library: Library) async {
        if hotReloadLibraryArtwork {
            viewModel.previews[library.identity] = nil
        }
        await viewModel.ensurePreview(for: library)
        if hotReloadLibraryArtwork {
            shuffledArtworks[library.identity] = viewModel.artworks(for: library).shuffled()
        }
    }

    #if os(tvOS)
    private func requestContentFocus() {
        let ids = libraries.map(\.identity)
        let target = PlinxTVFocusCoordinator.resolvedContentID(
            currentID: focusedLibraryID,
            availableIDs: ids,
            preferredID: tvFocusCoordinator.rememberedContentTarget(
                in: .library,
                availableIDs: ids
            )
        )

        contentFocusGeneration &+= 1
        let generation = contentFocusGeneration
        focusedLibraryID = nil
        guard let target else { return }

        Task { @MainActor in
            await Task.yield()
            guard generation == contentFocusGeneration else { return }
            focusedLibraryID = target
        }
    }

    private func handleMoveCommand(_ direction: MoveCommandDirection, fromRow rowIndex: Int, libraries: [Library]) {
        switch direction {
        case .up:
            if rowIndex == 0 {
                contentFocusGeneration &+= 1
                onRequestShellNavigationFocus()
            } else if libraries.indices.contains(rowIndex - 1) {
                focusedLibraryID = libraries[rowIndex - 1].identity
            }
        case .down:
            guard libraries.indices.contains(rowIndex + 1) else { return }
            focusedLibraryID = libraries[rowIndex + 1].identity
        default:
            break
        }
    }
    #endif

    private func libraryPlaceholder(for library: Library) -> some View {
        PlinxCardArtworkPlaceholder(systemImage: library.iconName)
    }

    private var bannerArtworkDisplayCount: Int {
        LibraryCardLayoutPolicy.resolvedBannerArtworkDisplayCount(
            storedCount: storedBannerArtworkCount,
            userInterfaceIdiom: UIDevice.current.userInterfaceIdiom
        )
    }

    private var libraryTileHeight: CGFloat {
        #if os(tvOS)
        220
        #else
        160
        #endif
    }

    private var libraryListSpacing: CGFloat {
        #if os(tvOS)
        18
        #else
        10
        #endif
    }

    private var bottomContentPadding: CGFloat {
        #if os(tvOS)
        36
        #else
        120
        #endif
    }

    #if os(tvOS)
    /// Apple TV: room above the first banner, under the shell's clearance row, so the shell's tab capsule never
    /// crowds it and the focused banner's scale and glow stay clear of the capsule.
    private var tvShellClearance: CGFloat {
        32
    }
    #endif

    private func adaptiveLibraryArtwork(
        artworks: [ArtworkResource],
        size: CGSize,
        placeholder: some View,
    ) -> some View {
        let aspect = size.width / max(size.height, 1)
        let isUltraWide = aspect > 2.1
        let artwork = Array(artworks.prefix(bannerArtworkDisplayCount))

        guard let first = artwork.first else {
            return AnyView(placeholder)
        }

        return AnyView(ZStack {
            if isUltraWide {
                ultraWidePanelArtwork(
                    artworks: artwork,
                    size: size,
                    placeholder: placeholder
                )
            } else {
                LibraryBannerImage(resource: first) { image in
                    image
                        .resizable()
                        .scaledToFill()
                        .frame(width: size.width, height: size.height)
                } fallback: {
                    placeholder
                }
            }
        }
        .frame(width: size.width, height: size.height))
    }

    private func ultraWidePanelArtwork(
        artworks: [ArtworkResource],
        size: CGSize,
        placeholder: some View,
    ) -> some View {
        guard let first = artworks.first else { return AnyView(placeholder) }

        let displayCount = min(artworks.count, bannerArtworkDisplayCount)
        let panelBaseWidth = size.width / CGFloat(max(displayCount, 1))
        let overlap: CGFloat = panelBaseWidth * 0.12
        let panelWidth = panelBaseWidth + overlap
        let panelAlignments: [Alignment] = (0..<displayCount).map { index in
            if index == 0 {
                return .leading
            } else if index == displayCount - 1 {
                return .trailing
            }
            return .center
        }
        let edgeBlurRadius: CGFloat = 5
        let displaySources = Array(artworks.prefix(displayCount))

        return AnyView(ZStack {
            LibraryBannerImage(resource: first) { image in
                image
                    .resizable()
                    .scaledToFill()
                    .frame(width: size.width, height: size.height)
                    .blur(radius: 18)
                    .overlay(Color.black.opacity(0.28))
            } fallback: {
                placeholder
            }

            HStack(spacing: -overlap) {
                ForEach(displaySources.indices, id: \.self) { index in
                    LibraryBannerImage(resource: displaySources[index]) { image in
                        ZStack {
                            image
                                .resizable()
                                .scaledToFill()
                                .frame(width: panelWidth, height: size.height, alignment: panelAlignments[index])
                                .clipped()
                                .blur(radius: edgeBlurRadius)
                                .overlay(Color.black.opacity(0.16))
                                .mask(edgeBlurMask(for: index, total: displaySources.count))

                            image
                                .resizable()
                                .scaledToFill()
                                .frame(width: panelWidth, height: size.height, alignment: panelAlignments[index])
                                .clipped()
                        }
                        .frame(width: panelWidth, height: size.height)
                        .clipped()
                        .mask(panelEdgeMask(for: index, total: displaySources.count))
                    } fallback: {
                        Color.clear.frame(width: panelWidth, height: size.height)
                    }
                }
            }
            .frame(width: size.width + overlap * CGFloat(max(displaySources.count - 1, 0)), height: size.height)
            .clipped()
        }
        .frame(width: size.width, height: size.height))
    }

    private func edgeBlurMask(for index: Int, total: Int) -> LinearGradient {
        var stops: [Gradient.Stop] = [.init(color: .clear, location: 0)]

        if index > 0 {
            stops += [
                .init(color: .clear, location: 0.15),
                .init(color: .white, location: 0.25),
                .init(color: .clear, location: 0.35),
            ]
        }

        if index < total - 1 {
            stops += [
                .init(color: .clear, location: 0.65),
                .init(color: .white, location: 0.75),
                .init(color: .clear, location: 0.85),
            ]
        }

        stops.append(.init(color: .clear, location: 1))
        return LinearGradient(stops: stops, startPoint: .leading, endPoint: .trailing)
    }

    private func panelEdgeMask(for index: Int, total: Int) -> LinearGradient {
        let leadingWhite: CGFloat = index == 0 ? 0.18 : 0.08
        let trailingWhite: CGFloat = index == total - 1 ? 0.82 : 0.92
        return LinearGradient(
            stops: [
                .init(color: .clear, location: 0),
                .init(color: .white, location: leadingWhite),
                .init(color: .white, location: trailingWhite),
                .init(color: .clear, location: 1),
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }
}

/// One library backdrop, decoded through the absorbed artwork caches. Works for
/// remote artwork and for the offline store's cached image data alike.
private struct LibraryBannerImage<Content: View, Fallback: View>: View {
    let resource: ArtworkResource
    @ViewBuilder let content: (Image) -> Content
    @ViewBuilder let fallback: () -> Fallback

    @State private var image: Image?

    var body: some View {
        Group {
            if let image {
                content(image)
            } else {
                fallback()
            }
        }
        .task(id: Self.key(for: resource)) {
            image = await ArtworkResourceView.image(for: resource)
        }
    }

    private static func key(for resource: ArtworkResource) -> String {
        switch resource {
        case let .url(url):
            url.absoluteString
        case let .data(data):
            "data:\(data.count):\(data.hashValue)"
        }
    }
}

private struct LibraryTileBody<Placeholder: View, Artwork: View>: View {
    let library: Library
    let bannerArtworks: [ArtworkResource]
    let tileHeight: CGFloat
    let artworkRefreshToken: UUID
    let ensureArtwork: (Library) async -> Void
    let placeholder: (Library) -> Placeholder
    let adaptiveArtwork: ([ArtworkResource], CGSize) -> Artwork

    var body: some View {
        ZStack(alignment: .bottom) {
            GeometryReader { proxy in
                Group {
                    if !bannerArtworks.isEmpty {
                        adaptiveArtwork(bannerArtworks, proxy.size)
                    } else {
                        placeholder(library)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: tileHeight)
                .clipped()
            }

            LinearGradient(
                colors: [.clear, .black.opacity(0.85)],
                startPoint: .top,
                endPoint: .bottom
            )

            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Image(systemName: library.iconName)
                        .font(.system(size: iconSize, weight: .bold))
                        .foregroundStyle(.textSupporting)
                    Text(library.title)
                        .font(titleFont)
                        .foregroundStyle(.textPrimary)
                        .lineLimit(2)
                }
                .padding(labelPadding)
                Spacer()
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: tileHeight)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .task(id: artworkRefreshToken) {
            await ensureArtwork(library)
        }
    }

    private var iconSize: CGFloat {
        #if os(tvOS)
        IconSize.tile
        #else
        27
        #endif
    }

    /// Apple TV takes the tile role: the system title styles run about 60 points there, larger than the shell's
    /// page title above the banners.
    private var titleFont: Font {
        #if os(tvOS)
        .tileTitle
        #else
        .title3.bold()
        #endif
    }

    private var labelPadding: CGFloat {
        #if os(tvOS)
        20
        #else
        14
        #endif
    }

    private var cornerRadius: CGFloat {
        #if os(tvOS)
        // The banner's focus surface draws its ring on this shape.
        Radius.glass
        #else
        16
        #endif
    }
}
