import SwiftUI
import PlinxUI

/// Settings > Accounts and servers, on every platform: the app's accounts with,
/// for the active profile, the activation and status of each server; adding an
/// account; switching and managing profiles; and Log Out, last.
///
/// Every server goes through the same `SafeMediaServices` boundary, so adding
/// one never widens what a child sees beyond the family's rating policy. In the
/// App Review demo the account and profile rows are disabled; Log Out still
/// works.
struct AccountsSettingsView: View {
    @Environment(SessionManager.self) private var sessionManager
    @Environment(ParentalAccessCoordinator.self) private var parentalAccessCoordinator
    #if !os(tvOS)
        @Environment(DownloadManager.self) private var downloadManager
        @State private var removalFlow = AccountRemovalFlow()
    #endif
    @State private var isAddingAccount = false
    @State private var accountPendingRemoval: MediaAccount?
    @State private var reconnectingAccount: MediaAccount?
    @State private var detailServer: ServerIdentity?
    @State private var isPresentingProfileSwitcher = false
    @State private var isManagingProfiles = false
    @State private var isConfirmingSignOut = false
    @State private var isSigningOut = false

    private var isDemo: Bool {
        DemoFixtureBootstrap.isActive
    }

    var body: some View {
        PlinxSettingsPage(section: .accounts) {
            ForEach(sessionManager.accounts) { account in
                Section {
                    accountContent(account)
                } header: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(account.displayName)
                        Text(account.provider == .plex ? "provider.plex" : "provider.jellyfin")
                            .font(.cardMetadata)
                    }
                } footer: {
                    if sessionManager.isAccountUnused(account.id) {
                        Text("settings.accounts.unused")
                    }
                }
                .disabled(isDemo)
            }

            Section {
                Button { isAddingAccount = true } label: {
                    PlinxSettingsRowLabel(Text("settings.accounts.add"), systemImage: "plus.circle")
                }
                .plinxSettingsRowButton(focusID: "settings.accounts.add")
                .accessibilityIdentifier("settings.accounts.add")
            } footer: {
                if isDemo {
                    Text("settings.demo.profile", tableName: "Plinx")
                } else {
                    Text(verbatim: PlinxSettingsCopy.accountsFooter)
                }
            }
            .disabled(isDemo)

            Section {
                Button {
                    isPresentingProfileSwitcher = true
                } label: {
                    PlinxSettingsRowLabel(
                        Text("settings.profile.switch", tableName: "Plinx"),
                        systemImage: "person.2.fill"
                    )
                }
                .plinxSettingsRowButton(focusID: "settings.profile.switch")
                .accessibilityIdentifier("settings.profile.switch")

                manageProfilesRow
            } header: {
                Text("profiles.title")
            } footer: {
                Text("settings.profiles.footer", tableName: "Plinx")
            }
            .disabled(isDemo)

            Section {
                Button(role: .destructive) {
                    isConfirmingSignOut = true
                } label: {
                    HStack {
                        PlinxSettingsRowLabel(
                            Text("common.actions.logOut", tableName: "Plinx"),
                            systemImage: "rectangle.portrait.and.arrow.right"
                        )
                        if isSigningOut {
                            ProgressView()
                        }
                    }
                    .foregroundStyle(.destructive)
                }
                .plinxSettingsRowButton(focusID: "settings.logOut")
                .disabled(isSigningOut)
                .accessibilityIdentifier("settings.logOut")
            }
        }
        .disabled(isSigningOut)
        #if os(tvOS)
        .taskPresentation(item: detailServerTarget, style: .compactModal) { target in
            TaskModalNavigationView {
                ServerDetailView(server: target.server)
            }
        }
        .taskPresentation(isPresented: $isManagingProfiles, style: .compactModal) {
            NavigationStack { ProfilesSettingsView() }
        }
        #else
        .navigationDestination(item: $detailServer) { server in
            ServerDetailView(server: server)
                .background(Color.appBackground.ignoresSafeArea())
                .plinxSettingsChrome()
        }
        #endif
        .taskPresentation(isPresented: $isAddingAccount, style: .fullScreen) {
            AccountSetupView(purpose: .settings, sessionManager: sessionManager) {
                isAddingAccount = false
            }
        }
        .taskPresentation(item: $reconnectingAccount, style: .fullScreen) { account in
            NavigationStack {
                ReconnectAccountView(account: account) { reconnectingAccount = nil }
            }
        }
        .sheet(isPresented: $isPresentingProfileSwitcher) {
            NavigationStack {
                ProfileSwitcherView(
                    viewModel: ProfileSwitcherViewModel(sessionManager: sessionManager),
                    onClose: { isPresentingProfileSwitcher = false }
                )
            }
        }
        .alert(
            "settings.accounts.remove.title",
            isPresented: Binding(
                get: { accountPendingRemoval != nil },
                set: {
                    if !$0 {
                        accountPendingRemoval = nil
                    }
                },
            ),
            presenting: accountPendingRemoval,
        ) { account in
            Button("settings.accounts.remove", role: .destructive) { remove(account) }
            Button("common.actions.cancel", role: .cancel) {}
        } message: { account in
            Text("settings.accounts.remove.message \(account.displayName)")
        }
        .alert(
            Text("common.actions.logOut", tableName: "Plinx"),
            isPresented: $isConfirmingSignOut
        ) {
            Button(role: .destructive) {
                signOut()
            } label: {
                Text("common.actions.logOut", tableName: "Plinx")
            }
            Button("common.actions.cancel", role: .cancel) {}
        } message: {
            Text(verbatim: ProfileSwitcherView.logoutMessage)
        }
        #if !os(tvOS)
        .accountRemovalPrompt(removalFlow)
        #endif
    }

    /// Opens profile management directly, inside the Settings stack on iPhone
    /// and iPad and as a modal on Apple TV, as the profile picker does.
    @ViewBuilder
    private var manageProfilesRow: some View {
        #if os(tvOS)
        Button {
            isManagingProfiles = true
        } label: {
            PlinxSettingsRowLabel(
                Text("settings.profiles.manage", tableName: "Plinx"),
                systemImage: "person.crop.circle.badge.plus",
                showsChevron: true
            )
        }
        .plinxSettingsRowButton(focusID: "settings.profiles.manage")
        .accessibilityIdentifier("settings.profiles.manage")
        #else
        PlinxSettingsLink(
            Text("settings.profiles.manage", tableName: "Plinx"),
            systemImage: "person.crop.circle.badge.plus",
            identifier: "settings.profiles.manage"
        ) {
            ProfilesSettingsView()
                .background(Color.appBackground.ignoresSafeArea())
                .plinxSettingsChrome()
        }
        #endif
    }

    @ViewBuilder
    private func accountContent(_ account: MediaAccount) -> some View {
        let sessions = sessionManager.registry.sessions(accountID: account.id)
        if sessions.isEmpty {
            Text(isLinkedToActiveProfile(account) ? "settings.accounts.noServers" : "settings.accounts.notLinked")
                .foregroundStyle(.textSecondary)
        }
        ForEach(sessions) { session in
            serverRow(session)
            if session.status == .needsReauthentication {
                Button("settings.accounts.reconnect") { reconnectingAccount = account }
                    .plinxSettingsRowButton(focusID: "settings.accounts.reconnect.\(session.identity.stableKey)")
            }
        }
        if sessionManager.registry.linkStatuses[account.id] == .needsReauthentication, sessions.isEmpty {
            Button("settings.accounts.reconnect") { reconnectingAccount = account }
                .plinxSettingsRowButton(focusID: "settings.accounts.reconnect.\(account.id)")
        }
        Button(role: .destructive) { accountPendingRemoval = account } label: {
            Text("settings.accounts.remove")
                .foregroundStyle(.destructive)
        }
        .plinxSettingsRowButton(focusID: "settings.accounts.remove.\(account.id)")
        .accessibilityIdentifier("settings.accounts.remove.\(account.id)")
    }

    @ViewBuilder
    private func serverRow(_ session: ServerSession) -> some View {
        #if os(tvOS)
        // Activation and the address live in the server's detail page.
        Button { detailServer = session.identity } label: {
            HStack(spacing: PlinxSettingsMetrics.rowSpacing) {
                ServerSessionRow(session: session)
                Spacer(minLength: PlinxSettingsMetrics.rowSpacing)
                Image(systemName: "chevron.right")
                    .font(.cardMetadata.weight(.bold))
                    .foregroundStyle(.textTertiary)
            }
        }
        .plinxSettingsRowButton(focusID: "settings.accounts.server.\(session.identity.stableKey)")
        .accessibilityIdentifier("settings.accounts.server.\(session.identity.stableKey)")
        #else
        // Separate controls rather than a NavigationLink, which would swallow taps on the toggle.
        HStack(spacing: PlinxSettingsMetrics.rowSpacing) {
            Button { detailServer = session.identity } label: {
                ServerSessionRow(session: session)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settings.accounts.server.\(session.identity.stableKey)")

            Toggle("settings.server.enabled", isOn: Binding(
                get: { session.isEnabled },
                set: { sessionManager.registry.setEnabled($0, server: session.identity) },
            ))
            .labelsHidden()

            Button { detailServer = session.identity } label: {
                Image(systemName: "info.circle")
                    .imageScale(.large)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text("settings.server.details"))
        }
        #endif
    }

    #if os(tvOS)
        /// A server's detail page opens as a modal on Apple TV, outside the settings columns.
        private struct ServerDetailTarget: Identifiable {
            let server: ServerIdentity
            var id: String { server.stableKey }
        }

        private var detailServerTarget: Binding<ServerDetailTarget?> {
            Binding(
                get: { detailServer.map(ServerDetailTarget.init(server:)) },
                set: { detailServer = $0?.server }
            )
        }
    #endif

    private func isLinkedToActiveProfile(_ account: MediaAccount) -> Bool {
        guard let profile = sessionManager.activeProfile else { return false }
        return sessionManager.links(for: profile).contains { $0.accountID == account.id }
    }

    private func remove(_ account: MediaAccount) {
        #if os(tvOS)
            sessionManager.removeAccount(account.id)
        #else
            Task {
                await removalFlow.begin(
                    accountID: account.id,
                    sessionManager: sessionManager,
                    downloadManager: downloadManager,
                )
            }
        #endif
    }

    private func signOut() {
        guard !isSigningOut else { return }
        isSigningOut = true
        Task {
            #if os(tvOS)
            await PlinxSignOut.signOut(
                sessionManager: sessionManager,
                parentalAccess: parentalAccessCoordinator
            )
            #else
            await PlinxSignOut.signOut(
                sessionManager: sessionManager,
                downloadManager: downloadManager,
                parentalAccess: parentalAccessCoordinator
            )
            #endif
            isSigningOut = false
        }
    }
}

/// A server of the active profile: its name and status; activation and address live in its detail page.
struct ServerSessionRow: View {
    @Environment(SessionManager.self) private var sessionManager
    let session: ServerSession

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(session.name)
            ServerStatusText(
                session: session,
                connectionKind: sessionManager.registry.plexConnectionKind(for: session.identity),
            )
            .font(.cardMetadata)
        }
    }
}

/// Signs in again to an account whose token was revoked; only its servers are reloaded.
struct ReconnectAccountView: View {
    @Environment(SessionManager.self) private var sessionManager
    let account: MediaAccount
    let onDone: () -> Void

    var body: some View {
        Group {
            switch account {
            case .plex:
                SignInView(viewModel: SignInViewModel(onToken: { token in
                    let addition = try await sessionManager.addPlexAccount(token: token)
                    sessionManager.registry.reload(accountID: addition.account.id)
                    onDone()
                }))
            case let .jellyfin(jellyfin):
                JellyfinAuthenticationView(viewModel: JellyfinAuthenticationViewModel(
                    serverURL: jellyfin.connection.baseURL.absoluteString,
                ) { session, connection in
                    try sessionManager.addJellyfinAccount(authenticatedSession: session, connection: connection)
                    sessionManager.registry.reload(accountID: account.id)
                    onDone()
                })
            }
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("common.actions.cancel", action: onDone)
            }
        }
    }
}
