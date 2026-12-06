import Observation
import SwiftUI
import PlinxUI

#if os(tvOS)
private enum PersonDetailFocusTarget: Hashable {
    case back
    case item(String)
}
#endif

struct PersonDetailView: View {
    @State var viewModel: PersonDetailViewModel
    let onSelectMedia: (MediaDisplayItem) -> Void
    /// Apple TV: moves the focus to the shell header, on Up from Back.
    var onRequestShellNavigationFocus: () -> Void = {}
    /// Apple TV: changes when a Down from the shell header asks the page for its focus.
    var contentFocusRequest = 0

    #if os(tvOS)
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focusedTarget: PersonDetailFocusTarget?
    @State private var contentFocusGeneration = 0
    /// The card focused last, so returning from a title's page lands on it again.
    @State private var lastFocusedItemID: String?
    /// When the first titles, arriving while Back holds the focus, may take it.
    @State private var firstFocus = PlinxTVPageFirstFocus()
    #endif

    #if os(tvOS)
    /// Apple TV: the pushed-page band (Back and the person's name), then the portrait and the person's titles, on the
    /// content edge.
    var body: some View {
        VStack(spacing: 0) {
            PlinxTVPageContextRow(title: viewModel.person.name) {
                Button {
                    dismiss()
                } label: {
                    PlinxTVBackButtonLabel()
                }
                .buttonStyle(.plinx(.secondary, width: .fit))
                .focusEffectDisabled()
                .focused($focusedTarget, equals: .back)
                .accessibilityIdentifier("person.back")
                .onMoveCommand { direction in
                    switch direction {
                    case .up:
                        contentFocusGeneration &+= 1
                        onRequestShellNavigationFocus()
                    case .down:
                        focusedTarget = contentFocusTarget
                    default:
                        break
                    }
                }
            }

            PlinxTVPageScrollView {
                VStack(alignment: .leading, spacing: contentSpacing) {
                    header
                    mediaContent
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .task {
            await viewModel.load()
        }
        // When the system places the focus itself (as the page is pushed), it takes the page's target, not Back.
        .defaultFocus($focusedTarget, contentFocusTarget)
        .onAppear {
            // The first title (or the title left last), or Back while the titles load.
            firstFocus.pageAppeared()
            restoreContentFocus()
        }
        .onChange(of: contentFocusRequest) { _, _ in
            restoreContentFocus()
        }
        .onChange(of: focusedTarget) { _, target in
            guard case let .item(id) = target else { return }
            lastFocusedItemID = id
            firstFocus.contentFocused()
        }
        .onChange(of: viewModel.items.isEmpty) { _, isEmpty in
            // The first titles arrived just after the page appeared, while Back held the focus it was given: the first
            // title takes it. Later titles leave Back focused (`PlinxTVPageFirstFocus`).
            guard !isEmpty, firstFocus.allowsHandOff(isBackFocused: focusedTarget == .back) else { return }
            restoreContentFocus()
        }
    }

    /// Focuses the title left last, else the first title, else Back. It waits a turn so the target is in the view
    /// tree (on appearing, when the titles arrive, or on a Down from the shell).
    private func restoreContentFocus() {
        contentFocusGeneration &+= 1
        let generation = contentFocusGeneration
        Task { @MainActor in
            await Task.yield()
            guard generation == contentFocusGeneration else { return }
            focusedTarget = contentFocusTarget
        }
    }

    private var contentFocusTarget: PersonDetailFocusTarget {
        PlinxTVFocusCoordinator.resolvedContentID(
            currentID: lastFocusedItemID,
            availableIDs: viewModel.items.map(\.id)
        ).map(PersonDetailFocusTarget.item) ?? .back
    }
    #else
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: contentSpacing) {
                header
                mediaContent
            }
            .padding(.horizontal, PosterGridMetrics.horizontalPadding)
            .padding(.vertical, PosterGridMetrics.verticalPadding)
        }
        .plinxNavigationBarNeverMinimizes()
        .navigationTitle(viewModel.person.name)
        #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
        #endif
            .task {
                await viewModel.load()
            }
    }
    #endif

    private var header: some View {
        HStack(spacing: headerSpacing) {
            portrait

            // Apple TV names the person once, in the page band above.
            #if !os(tvOS)
            Text(viewModel.person.name)
                .font(.heroTitle)
                .foregroundStyle(.textPrimary)
                .lineLimit(3)
            #endif
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var mediaContent: some View {
        if viewModel.isLoading, viewModel.items.isEmpty {
            PlinxLoadingStateView(role: .content, label: LocalizedStringResource("person.detail.loading"))
                .frame(maxWidth: .infinity, minHeight: 180)
        } else if viewModel.mediaErrorMessage != nil, viewModel.items.isEmpty {
            PlinxStateView(.error)
                .frame(maxWidth: .infinity, minHeight: 240)
        } else if viewModel.items.isEmpty {
            PlinxStateView(.empty)
                .frame(maxWidth: .infinity, minHeight: 240)
        } else {
            #if os(tvOS)
            PlinxTVPageGrid(layout: .portrait) { cardWidth in
                ForEach(viewModel.items, id: \.id) { item in
                    MediaItemCard(
                        media: item,
                        shape: .poster,
                        width: cardWidth,
                        // The person page has no hero to point at the focused card.
                        reportsFocus: false
                    ) {
                        onSelectMedia(item)
                    }
                    .focused($focusedTarget, equals: .item(item.id))
                }
            }
            #else
            PosterGrid { cardWidth in
                ForEach(viewModel.items, id: \.id) { item in
                    MediaItemCard(media: item, shape: .poster, width: cardWidth) {
                        onSelectMedia(item)
                    }
                }
            }
            #endif
        }
    }

    private var portrait: some View {
        ZStack {
            Circle()
                .fill(.surfaceSubtle)

            if viewModel.imageResource != nil {
                ArtworkResourceView(resource: viewModel.imageResource)
            } else {
                portraitPlaceholder
            }
        }
        .frame(width: portraitSize, height: portraitSize)
        .clipShape(Circle())
    }

    private var portraitPlaceholder: some View {
        VStack(spacing: 8) {
            Image(systemName: "person.fill")
                .font(.title)
                .foregroundStyle(.textTertiary)
            Text("media.detail.cast.noPhoto")
                .font(.cardMetadata)
                .foregroundStyle(.textTertiary)
        }
    }

    private var portraitSize: CGFloat {
        #if os(tvOS)
            180
        #else
            112
        #endif
    }

    private var headerSpacing: CGFloat {
        #if os(tvOS)
            32
        #else
            20
        #endif
    }

    private var contentSpacing: CGFloat {
        #if os(tvOS)
            48
        #else
            24
        #endif
    }
}
