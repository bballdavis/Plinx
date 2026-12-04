import PlinxUI
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// Plinx server selection (iPhone, iPad and Apple TV)
//
// The one `SelectServerView`: the server step of Plex account setup, drawn on
// the quiet onboarding shell. Every server of the account is checked by
// default; a parent can uncheck servers and give an unreachable or relayed
// server a custom address. Driven by the absorbed `ServerSelectionViewModel`.
// ─────────────────────────────────────────────────────────────────────────────

struct SelectServerView: View {
    @State private var viewModel: ServerSelectionViewModel
    #if os(tvOS)
    @FocusState private var focusedServerID: String?
    #else
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    init(viewModel: ServerSelectionViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    private var isExpanded: Bool {
        #if os(tvOS)
        true
        #else
        horizontalSizeClass == .regular
        #endif
    }

    var body: some View {
        content
            .background(PlinxAmbientBackground(intensity: .hero))
            .tint(.accentColor)
            .task { await viewModel.load() }
            .taskPresentation(item: $viewModel.customAddressModel) { model in
                CustomServerAddressView(model: model)
            }
            // Going back while the sample library starts could add a family account beside it.
            .navigationBarBackButtonHidden(viewModel.isStartingSampleLibrary)
            .accessibilityIdentifier("serverSelection")
    }

    // MARK: - Layout

    #if os(tvOS)
    private var content: some View {
        VStack(alignment: .leading, spacing: 28) {
            HStack(alignment: .top) {
                header
                Spacer(minLength: 24)
                PlinxOnboardingStepIndicator(step: .server, isExpanded: true)
            }
            serverContent
        }
        .padding(.horizontal, 64)
        .padding(.vertical, 48)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onChange(of: viewModel.servers) { _, servers in
            if focusedServerID == nil, let first = servers.first {
                focusedServerID = first.clientIdentifier
            }
        }
    }
    #else
    private var content: some View {
        GeometryReader { proxy in
            let layout = PlinxOnboardingLayout(width: proxy.size.width, height: proxy.size.height)
            let arrangement = layout.usesColumns
                ? AnyLayout(HStackLayout(alignment: .top, spacing: 32))
                : AnyLayout(VStackLayout(alignment: .leading, spacing: isExpanded ? 32 : 24))
            arrangement {
                header
                    .frame(maxWidth: layout.usesColumns ? 280 : .infinity, alignment: .leading)
                serverContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .padding(.horizontal, layout.horizontalPadding)
            .padding(.top, isExpanded ? 24 : 16)
            .padding(.bottom, 24)
            .frame(maxWidth: layout.usesColumns ? 1180 : 760)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack(alignment: .center) {
                PlinxOnboardingBackButton()
                    .disabled(viewModel.isStartingSampleLibrary)
                Spacer(minLength: 0)
                PlinxOnboardingStepIndicator(step: .server, isExpanded: isExpanded)
            }
            .padding(.horizontal, isExpanded ? 48 : PlinxPageHeaderMetrics.horizontalPadding)
            .padding(.top, PlinxPageHeaderMetrics.topPadding)
            .padding(.bottom, PlinxPageHeaderMetrics.bottomPadding)
        }
    }
    #endif

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("serverSelection.title")
                .font(.system(
                    size: isExpanded
                        ? PlinxBrandLayoutMetrics.onboardingExpandedTitleSize
                        : PlinxBrandLayoutMetrics.onboardingCompactTitleSize,
                    weight: .heavy
                ))
                .foregroundStyle(.textPrimary)
                .minimumScaleFactor(0.8)
                .accessibilityAddTraits(.isHeader)
            Text("serverSelection.multiple.subtitle")
                #if os(tvOS)
                // Apple TV's system title 3 is about 48 points: the body role reads as a subtitle under the title.
                .font(.bodyText.weight(.semibold))
                #else
                .font(.system(isExpanded ? .title3 : .body, design: .rounded, weight: .semibold))
                #endif
                .foregroundStyle(Color.textSupporting)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var serverContent: some View {
        if viewModel.servers.isEmpty, viewModel.isLoading || viewModel.emptyReason == nil {
            PlinxBrandedLoadingView(
                context: .content,
                titleKey: "serverSelection.loading"
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if viewModel.servers.isEmpty {
            emptyState
        } else {
            ScrollView {
                LazyVStack(spacing: isTV ? 28 : 12) {
                    ForEach(viewModel.servers, id: \.clientIdentifier) { server in
                        serverRow(server)
                    }

                    continueButton
                        .padding(.top, isTV ? 24 : 12)
                }
                .padding(.vertical, isTV ? 24 : 8)
                #if os(tvOS)
                .padding(.horizontal, 24)
                #endif
            }
            #if os(tvOS)
            .scrollClipDisabled()
            #endif
        }
    }

    private var isTV: Bool {
        #if os(tvOS)
        true
        #else
        false
        #endif
    }

    /// No server to list. An account that reaches no Plex Media Server explains what Plinx needs and, at first
    /// launch, offers the sample library in its place, so the setup never ends on a page with nowhere to go. A
    /// failed request says so instead of claiming the account has no server.
    private var emptyState: some View {
        let reason = viewModel.emptyReason ?? .loadFailed
        return ScrollView {
            VStack(spacing: 12) {
                Image(systemName: reason == .loadFailed ? "wifi.exclamationmark" : "server.rack")
                    .font(.system(size: isTV ? 64 : 40, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                    .padding(.bottom, 4)
                    .accessibilityHidden(true)
                // A system text style: no type role has its Apple TV size (48 bold), and onboarding keeps its layout.
                Text(reason == .loadFailed ? "serverSelection.loadFailed.title" : "serverSelection.noServers.title",
                     tableName: "Plinx")
                    .font(.title3.bold())
                    .foregroundStyle(.textPrimary)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("serverSelection.empty.title")
                Text(reason == .loadFailed ? "serverSelection.loadFailed.body" : "serverSelection.noServers.body",
                     tableName: "Plinx")
                    .foregroundStyle(Color.textSupporting)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                if viewModel.offersSampleLibrary {
                    Button {
                        Task { await viewModel.startSampleLibrary() }
                    } label: {
                        HStack {
                            if viewModel.isStartingSampleLibrary {
                                ProgressView().tint(.textPrimary)
                            }
                            Label {
                                Text("signIn.button.demo", tableName: "Plinx")
                                    .fontWeight(.semibold)
                            } icon: {
                                Image(systemName: "play.rectangle")
                            }
                        }
                    }
                    .buttonStyle(PlinxButtonStyle(.primary))
                    .frame(maxWidth: isTV ? 480 : .infinity)
                    .padding(.top, 8)
                    .disabled(viewModel.isStartingSampleLibrary || viewModel.isLoading)
                    .accessibilityIdentifier("serverSelection.demoButton")

                    Text("serverSelection.noServers.demoNote", tableName: "Plinx")
                        .font(.footnote)
                        .foregroundStyle(Color.textSupporting)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

                    if viewModel.sampleLibraryFailed {
                        Text("signIn.demo.failed", tableName: "Plinx")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Color.textPrimary)
                            .multilineTextAlignment(.center)
                            .accessibilityIdentifier("serverSelection.demoError")
                    }
                }

                Button {
                    Task { await viewModel.load() }
                } label: {
                    HStack {
                        if viewModel.isLoading {
                            ProgressView().tint(.textPrimary)
                        }
                        Text("serverSelection.retry")
                            .fontWeight(.semibold)
                    }
                }
                .buttonStyle(PlinxButtonStyle(viewModel.offersSampleLibrary ? .secondary : .primary))
                .frame(maxWidth: isTV ? 480 : .infinity)
                .padding(.top, 8)
                .disabled(viewModel.isLoading || viewModel.isStartingSampleLibrary)
                .accessibilityIdentifier("serverSelection.retry")
            }
            .frame(maxWidth: .infinity, alignment: .top)
            #if os(tvOS)
            .padding(.horizontal, 24)
            #endif
        }
        #if os(tvOS)
        .scrollClipDisabled()
        #endif
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var continueButton: some View {
        Button {
            viewModel.continueWithSelection()
        } label: {
            Text("common.actions.continue")
        }
        .buttonStyle(PlinxButtonStyle(.primary))
        .frame(maxWidth: isTV ? 480 : 460)
        .disabled(viewModel.selectedServerIDs.isEmpty)
        .frame(maxWidth: .infinity)
        #if os(tvOS)
        .focusSection()
        #endif
        .accessibilityIdentifier("serverSelection.continue")
    }

    // MARK: - Rows

    private func serverRow(_ server: PlexCloudResource) -> some View {
        VStack(alignment: .trailing, spacing: isTV ? 20 : 6) {
            serverToggle(server)
            if viewModel.suggestsCustomAddress(for: server) {
                Button {
                    viewModel.showCustomAddress(for: server)
                } label: {
                    Text("serverSelection.customAddress.suggest")
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                }
                #if os(tvOS)
                .plinxTVFocusButton(style: PlinxFocusSurfaceStyle(cornerRadius: Radius.control, focusedFillOpacity: 0.1))
                #else
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
                .frame(minHeight: 44)
                #endif
                .accessibilityIdentifier("serverSelection.customAddress.\(server.clientIdentifier)")
            }
        }
    }

    private func serverToggle(_ server: PlexCloudResource) -> some View {
        let isSelected = viewModel.isSelected(server)
        let shape = RoundedRectangle(cornerRadius: isTV ? 24 : 20, style: .continuous)

        return Button {
            viewModel.toggle(server)
        } label: {
            HStack(spacing: isTV ? 28 : 14) {
                Image(systemName: "server.rack")
                    .font(.system(size: isTV ? 30 : 20, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: isTV ? 72 : 48, height: isTV ? 72 : 48)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.accentColor.opacity(0.14))
                    )

                VStack(alignment: .leading, spacing: 4) {
                    Text(server.name)
                        .font(.system(isTV ? .title3 : .headline, design: .rounded, weight: .heavy))
                        .foregroundStyle(.textPrimary)
                    ServerConnectionSummary(state: viewModel.probeState(of: server))
                        .font(.system(isTV ? .callout : .subheadline, design: .rounded, weight: .medium))
                }

                Spacer(minLength: 8)

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: isTV ? 34 : 24, weight: .semibold))
                    .foregroundStyle(isSelected ? Color.accentColor : Color.textTertiary)
            }
            .padding(isTV ? 28 : 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(shape.fill(.surfaceSolid))
            .overlay(
                shape.strokeBorder(
                    isSelected ? Color.accentColor.opacity(0.7) : Color.strokeHairline,
                    lineWidth: isSelected ? 2 : 1
                )
            )
            .contentShape(shape)
        }
        #if os(tvOS)
        .focused($focusedServerID, equals: server.clientIdentifier)
        .plinxTVFocusButton(
            isSelected: isSelected,
            style: PlinxFocusSurfaceStyle(cornerRadius: 24, focusedFillOpacity: 0.08)
        )
        #else
        .buttonStyle(PlinkButtonStyle())
        #endif
        .contextMenu {
            Button("serverSelection.customAddress.use") {
                viewModel.showCustomAddress(for: server)
            }
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("serverSelection.server.\(server.clientIdentifier)")
    }
}
