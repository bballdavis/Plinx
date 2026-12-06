import SwiftUI
import PlinxUI

#if os(tvOS)
import CoreImage.CIFilterBuiltins
import UIKit
#endif

// ─────────────────────────────────────────────────────────────────────────────
// Plinx sign-in (iPhone, iPad and Apple TV)
//
// The one `SignInView`: the first step of account setup (`AccountSetupView`),
// drawn on the Plinx quiet shell on iOS and the portal on tvOS, in three modes
// that share one composition:
//
//   .welcome         the first screen: Continue leads to the provider choice
//   .chooseProvider  Plex or Jellyfin, two equal options; on iPhone and iPad
//                    choosing Plex starts the plex.tv sign-in on this screen
//   .plex            Plex sign-in on its own (reconnecting an account, and the
//                    Apple TV QR code after choosing Plex)
//
// It drives the platform `SignInViewModel` (PIN sign-in on plex.tv; the token
// goes to the setup flow). The sample library entry stays inside the sign-in
// information sheet on iOS and beside the main action on tvOS.
// ─────────────────────────────────────────────────────────────────────────────

struct SignInView: View {
    enum Mode {
        /// The first screen of the first launch; `onContinue` opens the provider choice.
        case welcome(onContinue: () -> Void)
        /// Plex or Jellyfin. `onChoose` receives Jellyfin, and on Apple TV also Plex, whose
        /// QR code is its own step; `onCancel` abandons adding a connection later on.
        case chooseProvider(onChoose: (MediaProvider) -> Void, onCancel: (() -> Void)?)
        /// Plex sign-in on its own.
        case plex
    }

    @State private var viewModel: SignInViewModel
    private let mode: Mode
    private let allowsSampleLibrary: Bool
    @Environment(SessionManager.self) private var sessionManager
    #if !os(tvOS)
    /// True when pushed by account setup; shows the onboarding back control.
    @Environment(\.isPresented) private var isPresented
    #endif
    @State private var isShowingSignInInfo = false
    @State private var launchDemoAfterInfo = false
    @State private var isLaunchingDemo = false
    @State private var demoLaunchFailed = false

    #if os(tvOS)
    private enum TVFocus: Hashable {
        case primary, secondary, demo, cancel
    }

    private let ciContext = CIContext()
    @FocusState private var tvFocus: TVFocus?
    #endif

    init(viewModel: SignInViewModel, mode: Mode = .plex, allowsSampleLibrary: Bool = true) {
        _viewModel = State(initialValue: viewModel)
        self.mode = mode
        self.allowsSampleLibrary = allowsSampleLibrary
    }

    /// The sample library is offered only while no family account exists
    /// (first launch), never when reconnecting or adding an account later.
    private var offersSampleLibrary: Bool {
        allowsSampleLibrary && sessionManager.status == .needsAccount
    }

    /// The screen's identifier, on a container so its controls keep their own.
    private var screenIdentifier: String {
        switch mode {
        case .welcome: "signIn.welcome"
        case .chooseProvider: "providerSelection"
        case .plex: "signIn"
        }
    }

    var body: some View {
        #if os(tvOS)
        tvOSBody
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(screenIdentifier)
        #else
        GeometryReader { proxy in
            let layout = PlinxOnboardingLayout(width: proxy.size.width, height: proxy.size.height)

            ZStack {
                PlinxAmbientBackground(intensity: .hero)

                VStack(spacing: 0) {
                    ScrollView {
                        quietShell(layout: layout)
                            .frame(maxWidth: layout.contentMaxWidth)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: layout == .compact ? nil : proxy.size.height)
                    }
                    .scrollIndicators(.hidden)
                    .scrollBounceBehavior(.basedOnSize)

                    if layout == .compact {
                        actionArea(layout: layout)
                            .frame(minHeight: 200, alignment: .center)
                            .padding(.horizontal, 24)
                            .padding(.bottom, 24)
                            .frame(maxWidth: .infinity)
                            .ignoresSafeArea(.container, edges: .horizontal)
                    }
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $isShowingSignInInfo, onDismiss: {
            guard launchDemoAfterInfo else { return }
            launchDemoAfterInfo = false
            launchDemo()
        }) {
            signInInformation
        }
        .onDisappear {
            viewModel.cancelSignIn()
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(screenIdentifier)
        #endif
    }

    #if !os(tvOS)
    // MARK: - Quiet shell (iPhone and iPad)

    /// Sign-in on the ambient dark shell: logo and step indicator on top,
    /// left-aligned headline, and the app's glass primary action. Wide iPad
    /// layouts add a "What happens next" card beside the copy.
    private func quietShell(layout: PlinxOnboardingLayout) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                leadingControl
                PlinxBrandLogoView(
                    asset: .lockupOnDark,
                    accessibilityIdentifier: "signIn.logo.fullColor",
                    maxWidth: layout.logoWidth
                )
                Spacer(minLength: 16)
                PlinxOnboardingStepIndicator(step: .connect, isExpanded: layout != .compact)
            }
            .padding(.top, layout == .compact ? 12 : 32)

            Spacer(minLength: layout == .compact ? 56 : 48)

            switch layout {
            case .wide, .expandedLandscape:
                HStack(alignment: .center, spacing: layout == .expandedLandscape ? 32 : 72) {
                    VStack(alignment: .leading, spacing: 0) {
                        headline(layout: layout)
                        actionArea(layout: layout)
                            .frame(maxWidth: 420)
                            .padding(.top, 40)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    PlinxOnboardingNextStepsCard(currentStep: .connect, isInformationDisabled: isLaunchingDemo) {
                        isShowingSignInInfo = true
                    }
                        .frame(maxWidth: 460)
                }
                Spacer(minLength: 48)
            case .regular:
                headline(layout: layout)
                PlinxOnboardingNextStepsCard(currentStep: .connect, isInformationDisabled: isLaunchingDemo) {
                    isShowingSignInInfo = true
                }
                    .padding(.top, 36)
                Spacer(minLength: 36)
                actionArea(layout: layout)
                    .frame(maxWidth: 460)
                    .frame(maxWidth: .infinity)
            case .compact:
                headline(layout: layout)
            }
        }
        .padding(.horizontal, layout.horizontalPadding)
        .padding(.bottom, layout == .compact ? 24 : 40)
        .accessibilityElement(children: .contain)
    }

    /// Back on a pushed step; Cancel where adding a connection can be abandoned.
    @ViewBuilder
    private var leadingControl: some View {
        if case let .chooseProvider(_, onCancel?) = mode {
            PlinxChromeButton(systemImage: "xmark", action: onCancel)
                .accessibilityLabel(Text("common.actions.cancel", tableName: "Plinx"))
                .accessibilityIdentifier("providerSelection.cancel")
        } else if isPresented {
            PlinxOnboardingBackButton()
        }
    }

    private func headline(layout: PlinxOnboardingLayout) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            PlinxOnboardingGrownUpEyebrow(isExpanded: layout != .compact)

            title
                .font(.system(size: layout.titleSize, weight: .heavy, design: .rounded))
                .foregroundStyle(.textPrimary)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(titleIdentifier)

            subtitle
                .font(.system(layout == .compact ? .title3 : .title2, design: .rounded, weight: .semibold))
                .foregroundStyle(Color.textSupporting)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func actionArea(layout: PlinxOnboardingLayout) -> some View {
        VStack(spacing: 14) {
            if let error = viewModel.errorMessage {
                PlinxOnboardingErrorMessage(message: error, accessibilityIdentifier: "signIn.error")
            }

            switch mode {
            case let .welcome(onContinue):
                primaryButton(
                    Text("common.actions.continue"),
                    systemImage: "person.crop.circle.badge.checkmark",
                    layout: layout,
                    action: onContinue
                )
                .disabled(isLaunchingDemo)
                .accessibilityIdentifier("signIn.primaryButton")
                .plinxDesignSemantic(PlinxBrandingSemantics.signInPrimaryButtonStyleValue)
            case let .chooseProvider(onChoose, _):
                plexButton(layout: layout, identifier: "provider.plex")
                primaryButton(
                    Text("signIn.provider.jellyfin", tableName: "Plinx"),
                    systemImage: "server.rack",
                    layout: layout
                ) {
                    onChoose(.jellyfin)
                }
                .disabled(viewModel.isAuthenticating || isLaunchingDemo)
                .accessibilityIdentifier("provider.jellyfin")
            case .plex:
                plexButton(layout: layout, identifier: "signIn.primaryButton")
                    .plinxDesignSemantic(PlinxBrandingSemantics.signInPrimaryButtonStyleValue)
            }

            if demoLaunchFailed {
                Text("signIn.demo.failed", tableName: "Plinx")
                    .font(.callout)
                    .foregroundStyle(Color.textSupporting)
                    .accessibilityIdentifier("signIn.demoError")
            }

            if isLaunchingDemo {
                ProgressView()
                    .accessibilityLabel(Text("signIn.demo.loading", tableName: "Plinx"))
            }

            if viewModel.isAuthenticating {
                Button("signIn.button.cancel") {
                    viewModel.cancelSignIn()
                }
                .buttonStyle(PlinxButtonStyle(.secondary))
                .accessibilityIdentifier("signIn.cancelButton")
            } else {
                footnote(layout: layout)
            }
        }
    }

    /// The glass primary action of the quiet shell; the provider choice shows two at equal weight.
    private func primaryButton(
        _ title: Text,
        systemImage: String,
        showsProgress: Bool = false,
        layout: PlinxOnboardingLayout,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if showsProgress {
                    ProgressView()
                        .tint(.textPrimary)
                } else {
                    Image(systemName: systemImage)
                        .font(.system(size: 22, weight: .semibold))
                }

                title
                    .font(.system(layout == .compact ? .title2 : .title3, design: .rounded, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
        .buttonStyle(PlinxButtonStyle(.primary, minHeight: layout == .compact ? 84 : 70))
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    /// Starts the plex.tv sign-in on this screen and shows its waiting state.
    private func plexButton(layout: PlinxOnboardingLayout, identifier: String) -> some View {
        primaryButton(
            Text(viewModel.isAuthenticating ? "signIn.button.waiting" : "signIn.button.continue"),
            systemImage: "person.crop.circle.badge.checkmark",
            showsProgress: viewModel.isAuthenticating,
            layout: layout
        ) {
            Task { await viewModel.startSignIn() }
        }
        .disabled(viewModel.isAuthenticating || isLaunchingDemo)
        .accessibilityIdentifier(identifier)
    }

    @ViewBuilder
    private func footnote(layout: PlinxOnboardingLayout) -> some View {
        switch mode {
        case .welcome:
            // Not tied to one provider: points to sign-in help and the sample library.
            footnoteRow(Text("signIn.help", tableName: "Plinx"), showsInformation: layout == .compact)
        case .chooseProvider:
            EmptyView()
        case .plex:
            footnoteRow(Text("signIn.footnote", tableName: "Plinx"), showsInformation: layout == .compact)
        }
    }

    /// Compact layouts keep the information control beside the footnote; larger ones show it on the
    /// What happens next card.
    private func footnoteRow(_ text: Text, showsInformation: Bool) -> some View {
        HStack(spacing: 4) {
            text
                .font(.system(.footnote, design: .rounded, weight: .semibold))
                .foregroundStyle(.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .fixedSize(horizontal: false, vertical: true)

            if showsInformation {
                PlinxSignInInformationButton(isCompact: true) {
                    isShowingSignInInfo = true
                }
                .disabled(isLaunchingDemo)
            }
        }
    }

    private var signInInformation: some View {
        PlinxSignInInformationSheet(
            isDemoDisabled: viewModel.isAuthenticating || isLaunchingDemo || !offersSampleLibrary,
            onExploreDemo: {
                launchDemoAfterInfo = true
                isShowingSignInInfo = false
            },
            onDone: { isShowingSignInInfo = false }
        )
    }

    #endif

    // MARK: - Copy

    private var title: Text {
        switch mode {
        case .welcome: Text("signIn.welcome.title", tableName: "Plinx")
        case .chooseProvider: Text("signIn.provider.title", tableName: "Plinx")
        case .plex: Text("signIn.portal.title", tableName: "Plinx")
        }
    }

    private var titleIdentifier: String {
        switch mode {
        case .chooseProvider: "providerSelection.title"
        case .welcome, .plex: "signIn.portal.title"
        }
    }

    private var subtitle: Text {
        switch mode {
        case .chooseProvider: Text("signIn.provider.subtitle", tableName: "Plinx")
        case .welcome, .plex: Text("signIn.portal.subtitle", tableName: "Plinx")
        }
    }

    private func launchDemo() {
        guard !isLaunchingDemo else { return }
        isLaunchingDemo = true
        demoLaunchFailed = false
        // Stop any pending Plex PIN poll so a late sign-in cannot race the demo.
        viewModel.cancelSignIn()
        Task { @MainActor in
            await DemoFixtureBootstrap.start(sessionManager: sessionManager)
            demoLaunchFailed = sessionManager.status != .ready
            isLaunchingDemo = false
        }
    }
}

#if !os(tvOS)
/// Login help and the clearly labeled sample-library entry of the sign-in
/// screens. Dismissing it never starts a session; choosing the sample library
/// first dismisses the sheet.
struct PlinxSignInInformationSheet: View {
    let isDemoDisabled: Bool
    let onExploreDemo: () -> Void
    let onDone: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("signIn.info.login.title", tableName: "Plinx")
                            .font(.title3.bold())
                            .accessibilityAddTraits(.isHeader)
                        Text("signIn.info.login.body", tableName: "Plinx")
                            .foregroundStyle(Color.textSupporting)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        Text("signIn.info.demo.title", tableName: "Plinx")
                            .font(.title3.bold())
                            .accessibilityAddTraits(.isHeader)
                        Text("signIn.info.demo.body", tableName: "Plinx")
                            .foregroundStyle(Color.textSupporting)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("signIn.info.demo.pin", tableName: "Plinx")
                            .foregroundStyle(Color.textSupporting)
                        Button(action: onExploreDemo) {
                            Label {
                                Text("signIn.button.demo", tableName: "Plinx")
                            } icon: {
                                Image(systemName: "play.rectangle")
                            }
                        }
                        .buttonStyle(.plinx(.secondary, width: .fit))
                        .disabled(isDemoDisabled)
                        .accessibilityIdentifier("signIn.demoButton")
                    }
                }
                .padding(24)
                .frame(maxWidth: 600, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .background(Color.appBackground.ignoresSafeArea())
            .plinxNavigationBarNeverMinimizes()
            .navigationTitle(Text("signIn.info.title", tableName: "Plinx"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: onDone) {
                        Text("common.actions.done", tableName: "Plinx")
                    }
                    .accessibilityIdentifier("signIn.infoDone")
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
}
#endif

#if os(tvOS)
extension SignInView {
    private var tvOSPanelHeight: CGFloat { 430 }
    private var tvOSPanelWidth: CGFloat { 430 }

    /// UI tests (Debug builds only) show a placeholder code instead of starting a plex.tv sign-in.
    private var isUITesting: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("--ui-testing")
        #else
        false
        #endif
    }

    private var isPlexMode: Bool {
        if case .plex = mode { return true }
        return false
    }

    private var tvOSBody: some View {
        ZStack {
            PlinxAmbientBackground(intensity: .hero)

            VStack(spacing: 28) {
                PlinxBrandLogoView(
                    asset: .lockupWhite,
                    accessibilityIdentifier: "signIn.logo.fullColor",
                    maxWidth: 390
                )
                .frame(height: 130)

                tvOSSignInSurface
            }
            .padding(.horizontal, 70)
            .padding(.top, 46)
            .padding(.bottom, 54)
            .frame(maxWidth: 1_590, maxHeight: 940)
            .background(tvOSPortalBackground)
        }
        .defaultFocus($tvFocus, .primary)
        .onAppear {
            if isPlexMode, !isUITesting, !viewModel.isAuthenticating, viewModel.pin == nil {
                Task { await viewModel.startSignIn() }
            }
            Task { @MainActor in
                await Task.yield()
                tvFocus = .primary
            }
        }
        .onDisappear {
            viewModel.cancelSignIn()
        }
    }

    @ViewBuilder
    private var tvOSSignInSurface: some View {
        HStack(alignment: .center, spacing: 64) {
            if isPlexMode {
                let liveQRCode = viewModel.pin.flatMap { plexAuthURL(pin: $0) }
                    .flatMap { qrImage(from: $0.absoluteString) }
                qrCodePlate(liveQRCode ?? (
                    isUITesting
                        ? qrImage(from: "PLINX UI TEST SIGN-IN PREVIEW")
                        : nil
                ))
            } else {
                brandPlate
            }
            instructionPanel
        }
        .frame(maxWidth: 1_410)
    }

    private var plateBackground: some View {
        RoundedRectangle(cornerRadius: 30, style: .continuous)
            .fill(Color.white)
            .overlay(
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .stroke(Color.white.opacity(0.65), lineWidth: 3)
            )
            .shadow(color: .black.opacity(0.22), radius: 18, x: 0, y: 12)
    }

    private func qrCodePlate(_ qrCode: UIImage?) -> some View {
        ZStack {
            plateBackground

            if let qrCode {
                Image(uiImage: qrCode)
                    .resizable()
                    .interpolation(.none)
                    .scaledToFit()
                    .padding(18)
            } else {
                ProgressView()
                    .progressViewStyle(.circular)
                    .tint(.black.opacity(0.65))
            }
        }
        .frame(width: tvOSPanelWidth, height: tvOSPanelHeight)
    }

    /// Before the QR code step, the plate it fills shows the Plinx mark.
    private var brandPlate: some View {
        ZStack {
            plateBackground
            PlinxBrandLogoView(
                asset: .markColor,
                accessibilityIdentifier: "signIn.plate.mark",
                maxWidth: 210
            )
            .accessibilityHidden(true)
        }
        .frame(width: tvOSPanelWidth, height: tvOSPanelHeight)
    }

    private var instructionPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Label {
                Text("signIn.grownUpStep", tableName: "Plinx")
                    .font(.system(size: 23, weight: .semibold, design: .rounded))
            } icon: {
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 22, weight: .semibold))
            }
            .foregroundStyle(Color(red: 0.02, green: 0.36, blue: 0.34))
            .padding(.horizontal, 20)
            .frame(minHeight: 48)
            .background(
                Capsule(style: .continuous)
                    .fill(Color(red: 0.76, green: 0.97, blue: 0.77))
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(Color.white.opacity(0.70), lineWidth: 2)
            )
            .accessibilityIdentifier("signIn.grownUpStep")

            title
                .font(.system(size: 56, weight: .bold, design: .rounded))
                .foregroundStyle(Color.white)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 18)
                .accessibilityIdentifier(titleIdentifier)

            switch mode {
            case .plex:
                instructions(Text("auth.signIn.qr.instructions", tableName: "Plinx"))
                tvOSSubtitle
            case .welcome:
                tvOSSubtitle
            case .chooseProvider:
                instructions(subtitle)
            }

            if let error = viewModel.errorMessage {
                Label {
                    Text(error)
                        .font(.system(size: 23, weight: .semibold, design: .rounded))
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                }
                .foregroundStyle(Color.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.black.opacity(0.24))
                )
                .padding(.top, 18)
            }

            tvOSActions
                .padding(.top, 32)
        }
        .frame(width: 700, alignment: .leading)
    }

    private func instructions(_ text: Text) -> some View {
        text
            .font(.system(size: 29, weight: .semibold, design: .rounded))
            .foregroundStyle(Color.white.opacity(0.92))
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 14)
    }

    private var tvOSSubtitle: some View {
        subtitle
            .font(.system(size: 25, weight: .medium, design: .rounded))
            .foregroundStyle(Color(red: 0.68, green: 0.95, blue: 0.78))
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 10)
    }

    private var tvOSActions: some View {
        VStack(alignment: .leading, spacing: 14) {
            switch mode {
            case .plex:
                HStack(spacing: 12) {
                    if viewModel.isAuthenticating {
                        ProgressView()
                            .tint(.white.opacity(0.9))
                    }
                    Text("auth.signIn.waiting", tableName: "Plinx")
                        .font(.system(size: 24, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.88))
                }
                .frame(minHeight: 30)

                tvOSProminentButton(
                    Text("auth.signIn.refreshCode", tableName: "Plinx"),
                    systemImage: "arrow.clockwise",
                    focus: .primary,
                    identifier: "signIn.refreshButton"
                ) {
                    viewModel.cancelSignIn()
                    Task { await viewModel.startSignIn() }
                }
                if offersSampleLibrary {
                    demoLibraryButton
                }
            case let .welcome(onContinue):
                tvOSProminentButton(
                    Text("common.actions.continue"),
                    systemImage: "person.crop.circle.badge.checkmark",
                    focus: .primary,
                    identifier: "signIn.primaryButton",
                    action: onContinue
                )
                if offersSampleLibrary {
                    demoLibraryButton
                }
            case let .chooseProvider(onChoose, onCancel):
                tvOSProminentButton(
                    Text("signIn.button.continue"),
                    systemImage: "person.crop.circle.badge.checkmark",
                    focus: .primary,
                    identifier: "provider.plex"
                ) {
                    onChoose(.plex)
                }
                tvOSProminentButton(
                    Text("signIn.provider.jellyfin", tableName: "Plinx"),
                    systemImage: "server.rack",
                    focus: .secondary,
                    identifier: "provider.jellyfin"
                ) {
                    onChoose(.jellyfin)
                }
                if let onCancel {
                    tvOSQuietButton(
                        Text("common.actions.cancel", tableName: "Plinx"),
                        systemImage: "xmark",
                        focus: .cancel,
                        identifier: "providerSelection.cancel",
                        action: onCancel
                    )
                }
            }
        }
    }

    /// The portal's main action: the accent gradient plate with a white focus ring.
    private func tvOSProminentButton(
        _ title: Text,
        systemImage: String,
        focus: TVFocus,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        let isFocused = tvFocus == focus
        return HStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 28, weight: .bold))
                .accessibilityHidden(true)
            title
                .font(.system(size: 28, weight: .bold, design: .rounded))
        }
        .foregroundStyle(Color.white)
        .frame(width: 560, height: 82)
        .background(prominentButtonBackground)
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(isFocused ? Color.white.opacity(0.98) : Color.clear, lineWidth: 4)
                .padding(5)
        )
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .scaleEffect(isFocused ? 1.018 : 1)
        .shadow(
            color: Color.accentColor.opacity(isFocused ? 0.42 : 0.14),
            radius: isFocused ? 14 : 8,
            x: 0,
            y: isFocused ? 7 : 4
        )
        .focusable(interactions: .activate)
        .focused($tvFocus, equals: focus)
        .focusEffectDisabled()
        .onTapGesture(perform: action)
        .animation(.easeOut(duration: 0.16), value: isFocused)
        // One button for VoiceOver and UI tests, not an icon and a label.
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(identifier)
        .accessibilityValue(isFocused ? "focused" : "not focused")
    }

    /// A supporting action on the portal: a translucent plate with a white outline.
    private func tvOSQuietButton(
        _ title: Text,
        systemImage: String,
        showsProgress: Bool = false,
        isEnabled: Bool = true,
        focus: TVFocus,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        let isFocused = tvFocus == focus
        return HStack(spacing: 12) {
            if showsProgress {
                ProgressView()
                    .tint(Color.white.opacity(0.9))
            } else {
                Image(systemName: systemImage)
                    .font(.system(size: 26, weight: .semibold))
                    .accessibilityHidden(true)
            }
            title
                .font(.system(size: 26, weight: .bold, design: .rounded))
        }
        .foregroundStyle(Color.white)
        .frame(width: 560, height: 72)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.white.opacity(isFocused ? 0.26 : 0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(
                    isFocused ? Color.white.opacity(0.98) : Color.white.opacity(0.36),
                    lineWidth: isFocused ? 4 : 1.5
                )
        )
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .scaleEffect(isFocused ? 1.018 : 1)
        .focusable(isEnabled, interactions: .activate)
        .focused($tvFocus, equals: focus)
        .focusEffectDisabled()
        .onTapGesture(perform: action)
        .animation(.easeOut(duration: 0.16), value: isFocused)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(identifier)
        .accessibilityValue(isFocused ? "focused" : "not focused")
    }

    /// App Review and curious parents can explore fictional fixtures without
    /// a Plex account. Mirrors the iPhone/iPad entry point.
    private var demoLibraryButton: some View {
        tvOSQuietButton(
            Text("signIn.button.demo", tableName: "Plinx"),
            systemImage: "sparkles.tv",
            showsProgress: isLaunchingDemo,
            isEnabled: !isLaunchingDemo,
            focus: .demo,
            identifier: "signIn.demoButton"
        ) {
            launchDemo()
        }
    }

    private var prominentButtonBackground: some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [
                        Color(red: 0.10, green: 0.49, blue: 0.38),
                        Color(red: 0.025, green: 0.28, blue: 0.30)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.black.opacity(0.10))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color.accentColor.opacity(0.72), lineWidth: 2)
            )
    }

    private var tvOSPortalBackground: some View {
        RoundedRectangle(cornerRadius: 58, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [
                        PlinxBrand.lime,
                        PlinxBrand.teal,
                        PlinxBrand.teal.opacity(0.74),
                        PlinxBrand.charcoal
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 58, style: .continuous)
                    .fill(
                        RadialGradient(
                            colors: [Color.white.opacity(0.18), .clear],
                            center: .topLeading,
                            startRadius: 60,
                            endRadius: 880
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 58, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [
                                Color(red: 0.78, green: 1.0, blue: 0.54),
                                Color.accentColor.opacity(0.84)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 3
                    )
            )
            .shadow(color: Color.accentColor.opacity(0.30), radius: 38, x: 0, y: 18)
    }

    private func qrImage(from string: String) -> UIImage? {
        guard let data = string.data(using: .ascii) else { return nil }

        let filter = CIFilter.qrCodeGenerator()
        filter.setValue(data, forKey: "inputMessage")
        filter.correctionLevel = "M"

        guard let outputImage = filter.outputImage else { return nil }
        let scaled = outputImage.transformed(by: CGAffineTransform(scaleX: 12, y: 12))

        guard let cgImage = ciContext.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    private func plexAuthURL(pin: PlexCloudPin) -> URL? {
        PlexAuthURLBuilder.url(
            clientIdentifier: pin.clientIdentifier,
            code: pin.code,
            productName: PlexProductIdentity.name
        )
    }
}
#endif
