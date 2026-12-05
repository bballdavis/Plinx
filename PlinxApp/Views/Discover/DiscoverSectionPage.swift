import PlinxUI
import SwiftUI

/// The page a Discover section's title opens (its See all): the section's title, under a back button, then everything
/// in the section, scrolling. Seerr rows (`SeerrRowPage`) and Youtarr's videos and channels (`YoutarrVideosPage`,
/// `YoutarrChannelsPage`) use it.
///
/// On Apple TV it is a pushed page: the band (Back and the title) and the content on the content edge. The page's
/// first item, which the content marks with `plinxTVPageFirstItem(_:)`, takes the focus when the page appears; while
/// the content marks none (it loads, it is empty, or it marks no item), Back holds it. Up from Back returns to the
/// shell header's tab (`onRequestShellNavigationFocus`).
struct DiscoverSectionPage<Content: View>: View {
    let title: Text
    let screenIdentifier: String
    let backIdentifier: String
    var refresh: (@Sendable () async -> Void)?
    /// Apple TV: Up from Back returns to the shell header's tab.
    var onRequestShellNavigationFocus: () -> Void = {}
    @ViewBuilder let content: () -> Content

    @Environment(\.dismiss) private var dismiss
    #if os(tvOS)
    @FocusState private var focusedTarget: PlinxTVPageFocus?
    /// Whether the content has marked its first item (`PlinxTVPageHasFirstItemKey`).
    @State private var hasFirstItem = false
    @State private var focusGeneration = 0
    /// The first appearance places the focus; on coming back, tvOS restores it where the child left it.
    @State private var hasPlacedFocus = false
    /// The page has just appeared for the first time, so the system's own first pick follows the page's target.
    @State private var isPlacingFirstFocus = true
    /// When the first item, arriving while Back holds the focus, may take it.
    @State private var firstFocus = PlinxTVPageFirstFocus()
    #endif

    var body: some View {
        ZStack(alignment: .topLeading) {
            PlinxAmbientBackground()
                .accessibilityIdentifier(screenIdentifier)

            #if os(tvOS)
                VStack(alignment: .leading, spacing: 0) {
                    PlinxTVPageContextRow(title: title) {
                        Button {
                            dismiss()
                        } label: {
                            PlinxTVBackButtonLabel()
                        }
                        .buttonStyle(.plinx(.secondary, width: .fit))
                        .focusEffectDisabled()
                        .focused($focusedTarget, equals: .back)
                        .accessibilityIdentifier(backIdentifier)
                        .onMoveCommand { direction in
                            guard direction == .up else { return }
                            onRequestShellNavigationFocus()
                        }
                    }

                    if let refresh {
                        tvScroller.plinxRefreshable(action: refresh)
                    } else {
                        tvScroller
                    }
                }
            #else
                if let refresh {
                    scroller.plinxRefreshable(action: refresh)
                } else {
                    scroller
                }
            #endif
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        #if os(tvOS)
        // When the system places the page's first focus itself (as the page is pushed), it takes the page's target,
        // not Back over the first item. Later, tvOS's own pick (after a sheet or a pushed page) stands.
        .defaultFocus($focusedTarget, isPlacingFirstFocus ? contentFocusTarget : nil)
        .task {
            guard isPlacingFirstFocus else { return }
            try? await Task.sleep(for: PlinxTVPageFirstFocus.handOffWindow)
            isPlacingFirstFocus = false
        }
        .onPreferenceChange(PlinxTVPageHasFirstItemKey.self) { hasFirstItem = $0 }
        .onAppear {
            firstFocus.pageAppeared()
            guard !hasPlacedFocus else { return }
            hasPlacedFocus = true
            placeFocus()
        }
        .onChange(of: focusedTarget) { _, target in
            if target == .firstItem {
                firstFocus.contentFocused()
            }
        }
        .onChange(of: hasFirstItem) { _, hasFirstItem in
            // The first item arrived just after the page appeared, while Back held the focus it was given: the item
            // takes it. A later item leaves Back focused (`PlinxTVPageFirstFocus`).
            guard hasFirstItem, firstFocus.allowsHandOff(isBackFocused: focusedTarget == .back) else { return }
            placeFocus()
        }
        #endif
    }

    #if os(tvOS)
    private var tvScroller: some View {
        PlinxTVPageScrollView {
            content()
        }
        .environment(\.plinxTVPageFocus, $focusedTarget)
    }

    /// The first item when the content marks one, else Back.
    private var contentFocusTarget: PlinxTVPageFocus {
        hasFirstItem ? .firstItem : .back
    }

    /// Focuses the first item, or Back while the content marks none. The target is chosen before the focus moves, so
    /// only one of the two is ever asked for. It waits a turn so the target is in the view tree.
    private func placeFocus() {
        focusGeneration &+= 1
        let generation = focusGeneration
        Task { @MainActor in
            await Task.yield()
            guard generation == focusGeneration else { return }
            focusedTarget = contentFocusTarget
        }
    }
    #else
    private var scroller: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                PlinxPageHeader {
                    PlinxChromeButton(systemImage: "chevron.left") {
                        dismiss()
                    }
                    .accessibilityIdentifier(backIdentifier)
                } title: {
                    PlinxPageTitle(title)
                }
                content()
            }
            .padding(.bottom, 32)
        }
        .scrollClipDisabled()
    }
    #endif
}
