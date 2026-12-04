import PlinxUI
import SwiftUI

/// Hosts `AccountSetupFlow`: welcome (first launch), provider choice, sign-in, Plex Home user, server choice and,
/// at first launch, the optional "add another account" step. Every step uses the Plinx onboarding screens
/// (`SignInView` for welcome, provider choice and Plex sign-in, `ProfileSwitcherView`, `SelectServerView`);
/// Jellyfin sign-in uses `JellyfinAuthenticationView`.
struct AccountSetupView: View {
    @State private var flow: AccountSetupFlow
    private let onFinished: () -> Void

    init(purpose: AccountSetupFlow.Purpose, sessionManager: SessionManager, onFinished: @escaping () -> Void = {}) {
        _flow = State(initialValue: AccountSetupFlow(purpose: purpose, sessionManager: sessionManager))
        self.onFinished = onFinished
    }

    var body: some View {
        NavigationStack(path: $flow.path) {
            root
                .safeAreaInset(edge: .bottom) {
                    if flow.canFinishFromProviderChoice {
                        Button {
                            Task { await flow.finish() }
                        } label: {
                            Text("common.actions.continue")
                        }
                        .buttonStyle(PlinxButtonStyle(.primary))
                        .frame(maxWidth: 460)
                        .padding()
                        .accessibilityIdentifier("accountSetup.finish")
                    }
                }
                .navigationDestination(for: AccountSetupFlow.Step.self, destination: destination)
        }
        .onChange(of: flow.isFinished) { _, isFinished in
            if isFinished {
                onFinished()
            }
        }
        .onDisappear {
            if !flow.isFinished, flow.purpose != .firstLaunch {
                flow.cancel()
            }
        }
    }

    @ViewBuilder
    private var root: some View {
        if flow.startsWithWelcome {
            SignInView(
                viewModel: plexSignInViewModel(),
                mode: .welcome(onContinue: flow.continueToProviderChoice)
            )
        } else {
            providerChoice(onCancel: flow.purpose == .firstLaunch ? nil : { flow.cancel() })
        }
    }

    /// Plex and Jellyfin as equal options. On iPhone and iPad choosing Plex signs in on this screen; on Apple TV it
    /// opens the QR code step.
    private func providerChoice(onCancel: (() -> Void)?) -> some View {
        SignInView(
            viewModel: plexSignInViewModel(),
            mode: .chooseProvider(onChoose: flow.choose, onCancel: onCancel),
            allowsSampleLibrary: flow.purpose == .firstLaunch && !flow.canFinishFromProviderChoice
        )
    }

    private func plexSignInViewModel() -> SignInViewModel {
        SignInViewModel(onToken: { token in
            try await flow.plexSignedIn(token: token)
        })
    }

    @ViewBuilder
    private func destination(_ step: AccountSetupFlow.Step) -> some View {
        switch step {
        case .providerChoice:
            providerChoice(onCancel: nil)
        case .plexSignIn:
            SignInView(viewModel: plexSignInViewModel())
        case .jellyfin:
            JellyfinAuthenticationView(viewModel: JellyfinAuthenticationViewModel { session, connection in
                try flow.jellyfinSignedIn(session: session, connection: connection)
            })
        case let .plexHomeUser(accountID):
            ProfileSwitcherView(viewModel: ProfileSwitcherViewModel(
                sessionManager: flow.sessionManager,
                mode: .chooseHomeUser(accountID: accountID) { uuid, token in
                    await flow.plexHomeUserChosen(accountID: accountID, userUUID: uuid, token: token)
                },
            ))
        case let .plexServers(accountID, userUUID):
            SelectServerView(viewModel: ServerSelectionViewModel(
                loadServers: { try await flow.sessionManager.plexServers(accountID: accountID, userUUID: userUUID) },
                onContinue: { disabled in
                    flow.plexServersChosen(accountID: accountID, userUUID: userUUID, disabledServerIDs: disabled)
                },
                exploreSampleLibrary: flow.offersSampleLibrary(replacing: accountID)
                    ? { await flow.replaceWithSampleLibrary(accountID: accountID) }
                    : nil,
            ))
        case .addAnotherAccount:
            AddAnotherAccountView(
                onAddAccount: flow.addAnotherAccount,
                onContinue: { Task { await flow.finish() } },
            )
        }
    }
}

/// Optional last step of the first launch, on the Plinx quiet shell.
struct AddAnotherAccountView: View {
    let onAddAccount: () -> Void
    let onContinue: () -> Void

    var body: some View {
        ZStack {
            PlinxAmbientBackground(intensity: .hero)

            VStack(spacing: 24) {
                Spacer()
                Image(systemName: "person.2.badge.plus")
                    .font(.system(size: 56, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                    .accessibilityHidden(true)
                Text("onboarding.addAnother.title")
                    .font(.system(size: PlinxBrandLayoutMetrics.signInCompactTitleSize, weight: .heavy))
                    .foregroundStyle(.textPrimary)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text(Self.subtitle)
                    .font(.system(.title3, design: .rounded, weight: .semibold))
                    .foregroundStyle(Color.textSupporting)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 560)
                Button(action: onContinue) {
                    Text("common.actions.continue")
                }
                .buttonStyle(PlinxButtonStyle(.primary))
                .frame(maxWidth: 420)
                .accessibilityIdentifier("accountSetup.addAnother.continue")
                Button(action: onAddAccount) {
                    Text(Self.addButtonTitle)
                        .multilineTextAlignment(.center)
                }
                .buttonStyle(PlinxButtonStyle(.secondary))
                .frame(maxWidth: 420)
                .accessibilityIdentifier("accountSetup.addAnother.add")
                Spacer()
            }
            .padding(32)
        }
        #if !os(tvOS)
        .toolbar(.hidden, for: .navigationBar)
        #endif
        .navigationBarBackButtonHidden()
    }

    static var subtitle: String {
        String(
            localized: "onboarding.addAnother.plinx.subtitle",
            defaultValue: "Plinx can show several Plex accounts and Jellyfin servers together, filtered by the same parental controls. You can also do this later in Settings.",
            table: "Plinx"
        )
    }

    static var addButtonTitle: String {
        String(
            localized: "onboarding.addAnother.plinx.button",
            defaultValue: "Add a Plex account or Jellyfin server",
            table: "Plinx"
        )
    }
}
