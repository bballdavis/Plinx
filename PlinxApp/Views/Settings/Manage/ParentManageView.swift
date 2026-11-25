import PlinxUI
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// ParentManageView
//
// The Manage section of Settings on iPhone, iPad and Apple TV (settings
// structure, "Manage"; hard-fork plan P6). It is the one entry view, so the
// section can move without touching its pages:
//
//   Manage ─ servers the active profile manages
//     └ server page ─ Find a Title (policy-filtered search) and its libraries
//         ├ library page ─ Scan, Refresh All Metadata, Analyze, Empty Trash
//         └ title page ─ the title's Manage actions, then its seasons or
//                        episodes
//
// Everything stays inside unlocked Settings: no page plays anything or opens a
// kid screen, and leaving Settings relocks the gate. Delete, Unmatch and Empty
// Trash confirm first and then ask for the parent PIN (`ParentPINApprover`,
// one per Manage visit). There are no external links.
// ─────────────────────────────────────────────────────────────────────────────

/// Settings > Manage: the servers the active profile can manage.
struct ParentManageView: View {
    @Environment(ParentalAccessCoordinator.self) private var parentalAccess

    var body: some View {
        ParentManageServerList(parentalAccess: parentalAccess)
    }
}

private struct ParentManageServerList: View {
    @Environment(ServerRegistry.self) private var registry
    @Environment(SessionManager.self) private var sessionManager
    @State private var approver: ParentPINApprover
    @State private var isPresentingProfileSwitcher = false

    init(parentalAccess: ParentalAccessCoordinator) {
        _approver = State(initialValue: ParentPINApprover(access: parentalAccess))
    }

    private var model: ParentManageViewModel {
        ParentManageViewModel(
            candidates: registry.sessions.compactMap { session in
                ParentManageViewModel.candidate(
                    for: session,
                    isOwnedByAccount: registry.plexResource(for: session.identity)?.owned == true,
                    isReachable: Self.isReachable(session.identity)
                )
            },
            isPINSet: approver.isPINSet
        )
    }

    var body: some View {
        let model = model
        PlinxSettingsPage(section: .manage) {
            if model.needsPIN {
                Section {
                    PlinxSettingsLink(
                        Text("manage.pinBanner.action", tableName: "Plinx"),
                        systemImage: "key.fill",
                        identifier: "manage.setPIN"
                    ) {
                        SetPinView()
                    }
                } header: {
                    Text("settings.parental.pin.section", tableName: "Plinx")
                } footer: {
                    Text("manage.pinBanner.message", tableName: "Plinx")
                        .accessibilityIdentifier("manage.pinBanner")
                }
            }

            if model.servers.isEmpty {
                Section {
                    PlinxStateView(
                        .empty,
                        title: LocalizedStringResource("manage.empty.title", table: "Plinx"),
                        message: LocalizedStringResource("manage.empty.message", table: "Plinx"),
                        titleIdentifier: "manage.empty"
                    )
                    .frame(maxWidth: .infinity)
                    if model.suggestsSwitchProfile {
                        Button {
                            isPresentingProfileSwitcher = true
                        } label: {
                            PlinxSettingsRowLabel(
                                Text("settings.profile.switch", tableName: "Plinx"),
                                systemImage: "person.2.fill"
                            )
                        }
                        .plinxSettingsRowButton(focusID: "manage.switchProfile")
                        .accessibilityIdentifier("manage.switchProfile")
                    }
                } header: {
                    Text("manage.servers.section", tableName: "Plinx")
                } footer: {
                    if model.suggestsSwitchProfile {
                        Text("manage.empty.switchProfile", tableName: "Plinx")
                    }
                }
            } else {
                Section {
                    ForEach(model.servers) { server in
                        serverRow(server)
                    }
                } header: {
                    Text("manage.servers.section", tableName: "Plinx")
                } footer: {
                    Text("manage.servers.footer", tableName: "Plinx")
                }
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
    }

    @ViewBuilder
    private func serverRow(_ server: ParentManageViewModel.Server) -> some View {
        let identifier = "manage.server.\(server.identity.id)"
        if server.isAvailable, let services = registry.services(for: server.identity) {
            PlinxSettingsLink(
                Text(verbatim: server.name),
                systemImage: "server.rack",
                value: server.statusText,
                identifier: identifier
            ) {
                ParentManageServerView(serverName: server.name, services: services, approver: approver)
            }
        } else {
            // Listed so the parent knows it exists, but nothing can run while it is not ready.
            PlinxSettingsRowLabel(Text(verbatim: server.name), systemImage: "server.rack", value: server.statusText)
                .foregroundStyle(.textSecondary)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier(identifier)
        }
    }

    private static func isReachable(_ server: ServerIdentity) -> Bool {
        #if os(tvOS)
        true
        #else
        !OfflineCoordinator.shared.isUnreachable(server)
        #endif
    }
}

extension ParentManageViewModel.Server {
    var statusText: Text {
        switch status {
        case .ready: Text("manage.status.ready", tableName: "Plinx")
        case .offline: Text("manage.status.offline", tableName: "Plinx")
        case .connecting: Text("manage.status.connecting", tableName: "Plinx")
        case .needsSignIn: Text("manage.status.needsSignIn", tableName: "Plinx")
        }
    }
}
