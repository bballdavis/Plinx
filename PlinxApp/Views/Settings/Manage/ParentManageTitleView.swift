import PlinxUI
import SwiftUI

/// Manage > a title (decision 7A): the title's Manage actions on a page inside Settings, with no playback. The
/// actions are `MediaQuickActions.manageActions(for:)`, run by `MediaManageController` and presented by
/// `mediaManagePresentation`, with toasts for results. Unmatch and Delete from Server confirm, then ask for the
/// parent PIN; without a PIN they stay listed but disabled. A show lists its seasons and a season its episodes,
/// each opening its own Manage page.
struct ParentManageTitleView: View {
    let services: MediaServices
    let approver: ParentPINApprover
    @State private var item: MediaItem
    @State private var controller = MediaManageController()
    @State private var children: [MediaItem] = []
    @State private var isDeleted = false

    init(item: MediaItem, services: MediaServices, approver: ParentPINApprover) {
        _item = State(initialValue: item)
        self.services = services
        self.approver = approver
    }

    private var quickActions: MediaQuickActions {
        MediaQuickActions(services: services, approver: approver)
    }

    var body: some View {
        let quickActions = quickActions
        let actions = quickActions.manageActions(for: item)
        PlinxSettingsPage(Text(verbatim: item.title), identifier: "manage.title.page") {
            Section {
                ParentManageTitleHeader(item: item, services: services)
            }

            if isDeleted {
                Section {
                    Label {
                        Text("manage.title.deleted", tableName: "Plinx")
                    } icon: {
                        Image(systemName: "trash")
                    }
                    .foregroundStyle(.textSecondary)
                    .accessibilityIdentifier("manage.title.deleted")
                }
            } else {
                Section {
                    if actions.isEmpty {
                        Text("manage.title.noActions", tableName: "Plinx")
                            .foregroundStyle(.textSecondary)
                    }
                    ForEach(actions, id: \.self) { action in
                        actionRow(action, quickActions: quickActions)
                    }
                } header: {
                    Text("manage.title.actions.section", tableName: "Plinx")
                } footer: {
                    if actions.contains(where: { MediaQuickActions.destructiveAction(for: $0) != nil }) {
                        Text(approver.isPINSet ? "manage.title.pinFooter" : "manage.title.pinNeeded", tableName: "Plinx")
                    }
                }

                if !children.isEmpty {
                    Section {
                        ForEach(children) { child in
                            PlinxSettingsCustomLink(
                                Text(verbatim: child.title),
                                identifier: "manage.child.\(child.id)"
                            ) {
                                ParentManageTitleView(item: child, services: services, approver: approver)
                            } label: {
                                ParentManageTitleRow(item: child, services: services)
                            }
                        }
                    } header: {
                        Text(item.type == .series ? "manage.title.seasons" : "manage.title.episodes", tableName: "Plinx")
                    }
                }
            }
        }
        .mediaManagePresentation(
            controller,
            quickActions: quickActions,
            onEdited: { Task { await reload() } },
            onDeleted: { isDeleted = true },
            // A new or removed match changes the title, and Unmatch is offered only while it is matched.
            onAccepted: { Task { await reload() } }
        )
        .task {
            await loadChildren()
        }
    }

    private func actionRow(_ action: MediaQuickAction, quickActions: MediaQuickActions) -> some View {
        let needsPIN = MediaQuickActions.destructiveAction(for: action) != nil
        return Button(role: action.role) {
            controller.perform(action, on: item, quickActions: quickActions)
        } label: {
            PlinxSettingsRowLabel(
                Text(verbatim: action.title),
                systemImage: action.systemImage,
                value: needsPIN ? Text("manage.pin.badge", tableName: "Plinx") : nil
            )
        }
        .plinxSettingsRowButton(focusID: "manage.title.action.\(action)")
        .disabled(controller.isPerforming || (needsPIN && !approver.isPINSet))
        .accessibilityIdentifier("manage.title.action.\(action)")
    }

    /// The server applies most edits in the background; a fresh copy shows what already changed.
    private func reload() async {
        guard let fresh = try? await services.detail.mediaItem(id: item.id) else { return }
        item = fresh
    }

    private func loadChildren() async {
        do {
            switch item.type {
            case .series:
                children = try await services.detail.seasons(for: item)
            case .season:
                children = try await services.detail.episodes(for: item, seriesID: item.parentRatingKey)
            default:
                children = []
            }
        } catch {
            children = []
        }
    }
}

/// The poster, title and facts at the top of a title's Manage page.
private struct ParentManageTitleHeader: View {
    let item: MediaItem
    let services: MediaServices

    var body: some View {
        HStack(alignment: .top, spacing: PlinxSettingsMetrics.rowSpacing) {
            ItemArtworkView(services: services, kind: .thumb, media: .playable(item))
                .frame(width: posterSize.width, height: posterSize.height)
                .clipShape(RoundedRectangle(cornerRadius: Radius.badge, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: item.title)
                    .font(.sectionTitle)
                    .foregroundStyle(.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let show = item.grandparentTitle ?? item.parentTitle, item.type == .episode || item.type == .season {
                    Text(verbatim: show)
                        .foregroundStyle(.textSecondary)
                }
                Text(verbatim: ParentManageTitleRow.facts(for: item))
                    .font(.cardMetadata)
                    .foregroundStyle(.textSecondary)
                Text(verbatim: services.serverName)
                    .font(.cardMetadata)
                    .foregroundStyle(.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("manage.title.header")
    }

    private var posterSize: CGSize {
        #if os(tvOS)
        CGSize(width: 120, height: 180)
        #else
        CGSize(width: 72, height: 108)
        #endif
    }
}
