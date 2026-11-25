import PlinxUI
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// Settings › Requests › Seerr (parent only, behind the parental gate)
//
// The family's Seerr address, what Seerr's settings mean for kids, each
// profile's link and permissions, request limits, Seerr local users, and the
// one link to Seerr's request approvals. Nothing here is kid-facing: kids reach
// Seerr only through Discover, and only while `PlinxFeatureFlags.seerrKidRequests`
// is on and their profile has a working link.
// ─────────────────────────────────────────────────────────────────────────────

/// The Seerr group of Settings › Requests: the link to the Seerr page and, in Debug builds, the preview switch.
struct SeerrRequestsSettingsSection: View {
    @Environment(SeerrStore.self) private var seerrStore
    @Environment(SessionManager.self) private var sessionManager
    @Environment(SettingsManager.self) private var settingsManager
    @AppStorage(PlinxFeatureFlags.seerrPreviewKey, store: .standard) private var isPreviewOn = false

    var body: some View {
        Section {
            PlinxSettingsLink(
                Text("seerr.parent.title", tableName: "Plinx"),
                systemImage: "film.stack",
                value: serverValue,
                identifier: "settings.seerr"
            ) {
                SeerrSettingsView(store: seerrStore, directory: sessionManager)
            }

            if PlinxFeatureFlags.showsSeerrPreviewSwitch() {
                PlinxSettingsToggle(
                    Text("seerr.parent.preview.title", tableName: "Plinx"),
                    systemImage: "testtube.2",
                    isOn: $isPreviewOn,
                    description: Text("seerr.parent.preview.description", tableName: "Plinx"),
                    identifier: "settings.seerr.preview"
                )
            }
        } footer: {
            Text("seerr.parent.footer", tableName: "Plinx")
        }
        .onChange(of: isPreviewOn) { _, isOn in
            guard !isOn else { return }
            // Kid Seerr is off again: the sanitizer turns the stored switch off and the active profile's session ends.
            PlinxSettingsSanitizer.disableUnsupportedExternalDiscovery(settingsManager)
            sessionManager.seerr.endCurrent()
        }
    }

    private var serverValue: Text {
        if let host = seerrStore.baseURL?.host() {
            Text(verbatim: host)
        } else {
            Text("seerr.parent.server.notSet", tableName: "Plinx")
        }
    }
}

/// The Seerr page: server, notices, profiles, approvals.
struct SeerrSettingsView: View {
    @State private var model: SeerrSettingsModel
    @State private var isConfirmingRemoval = false
    @State private var isSaving = false

    init(store: SeerrStore, directory: SeerrProfileDirectory) {
        _model = State(initialValue: SeerrSettingsModel(store: store, directory: directory))
    }

    var body: some View {
        PlinxSettingsPage(Text("seerr.parent.title", tableName: "Plinx"), identifier: "settings.seerr.screen") {
            serverSection
            if model.baseURL != nil {
                statusSection
            }
            if !model.notices.isEmpty {
                noticesSection
            }
            if model.instance != nil {
                profilesSection
            }
            if let approvalsURL = model.approvalsURL, model.instance != nil {
                Section {
                    PlinxSettingsAddressRow(
                        Text("seerr.parent.approvals", tableName: "Plinx"),
                        systemImage: "checkmark.circle",
                        url: approvalsURL,
                        identifier: "seerr.settings.approvals"
                    )
                } footer: {
                    Text("seerr.parent.approvals.footer", tableName: "Plinx")
                }
            }
            if model.baseURL != nil {
                removeSection
            }
        }
        .task {
            // Coming back from a profile's page re-runs only checks that a disappearance interrupted.
            guard model.needsRefresh else { return }
            await model.refresh()
        }
        .alert(
            Text("seerr.parent.server.remove.confirm.title", tableName: "Plinx"),
            isPresented: $isConfirmingRemoval
        ) {
            Button(role: .destructive) {
                model.removeServer()
            } label: {
                Text("seerr.parent.server.remove.confirm.action", tableName: "Plinx")
            }
            .accessibilityIdentifier("seerr.settings.remove.confirm")
            Button("common.actions.cancel", role: .cancel) {}
        } message: {
            Text("seerr.parent.server.remove.confirm.message", tableName: "Plinx")
        }
    }

    // MARK: Server

    private var serverSection: some View {
        Section {
            #if os(tvOS)
            PlinxTVTextEntry(
                text: $model.address,
                placeholder: "seerr.parent.server.placeholder".plinxLocalized,
                showsSurface: true
            )
            .plinxSettingsTextEntry()
            .accessibilityIdentifier("seerr.settings.address")
            #else
            TextField(text: $model.address, prompt: Text("seerr.parent.server.placeholder", tableName: "Plinx")) {
                Text("seerr.parent.server.address", tableName: "Plinx")
            }
            .textInputAutocapitalization(.never)
            .keyboardType(.URL)
            .autocorrectionDisabled()
            .submitLabel(.done)
            .onSubmit(saveAddress)
            .accessibilityIdentifier("seerr.settings.address")
            #endif

            Button(action: saveAddress) {
                Text("seerr.parent.server.save", tableName: "Plinx")
            }
            .plinxSettingsRowButton(focusID: "seerr.settings.save")
            .disabled(isSaving || model.address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityIdentifier("seerr.settings.save")

            if model.addressIsInvalid {
                Label {
                    Text("seerr.parent.server.invalid", tableName: "Plinx")
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.warning)
                }
                .accessibilityIdentifier("seerr.settings.address.invalid")
            }
        } header: {
            Text("seerr.parent.server.section", tableName: "Plinx")
        } footer: {
            Text("seerr.parent.server.footer", tableName: "Plinx")
        }
    }

    private func saveAddress() {
        guard !isSaving else { return }
        isSaving = true
        Task {
            await model.saveAddress()
            isSaving = false
        }
    }

    @ViewBuilder
    private var statusSection: some View {
        Section {
            switch model.server {
            case .notSet:
                EmptyView()
            case .checking:
                HStack(spacing: PlinxSettingsMetrics.rowSpacing) {
                    ProgressView()
                    Text("seerr.parent.server.checking", tableName: "Plinx")
                }
                .accessibilityIdentifier("seerr.settings.checking")
            case .unreachable:
                Label {
                    Text("seerr.parent.server.unreachable", tableName: "Plinx")
                } icon: {
                    Image(systemName: "wifi.exclamationmark")
                        .foregroundStyle(.warning)
                }
                .accessibilityIdentifier("seerr.settings.unreachable")
            case let .checked(instance):
                LabeledContent {
                    Text(verbatim: SeerrParentCopy.version(instance))
                } label: {
                    PlinxSettingsRowLabel(
                        Text("seerr.parent.server.version", tableName: "Plinx"),
                        systemImage: instance.isSupportedVersion ? "checkmark.seal.fill" : "xmark.seal.fill"
                    )
                }
                .accessibilityIdentifier("seerr.settings.version")
                LabeledContent {
                    Text(verbatim: SeerrParentCopy.mediaServer(instance.mediaServerType))
                } label: {
                    PlinxSettingsRowLabel(
                        Text("seerr.parent.server.mediaServer", tableName: "Plinx"),
                        systemImage: "server.rack"
                    )
                }
            }

            if model.server != .checking {
                Button {
                    Task { await model.refresh() }
                } label: {
                    Text("seerr.parent.server.check", tableName: "Plinx")
                }
                .plinxSettingsRowButton(focusID: "seerr.settings.check")
                .accessibilityIdentifier("seerr.settings.check")
            }
        } header: {
            Text("seerr.parent.server.status", tableName: "Plinx")
        }
    }

    private var noticesSection: some View {
        Section {
            ForEach(model.notices, id: \.self) { notice in
                Label {
                    Text(verbatim: SeerrParentCopy.notice(notice))
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: SeerrParentCopy.noticeSymbol(notice))
                        .foregroundStyle(.warning)
                }
                .accessibilityIdentifier("seerr.settings.notice.\(SeerrParentCopy.noticeIdentifier(notice))")
            }
        } header: {
            Text("seerr.parent.notices.section", tableName: "Plinx")
        }
    }

    // MARK: Profiles

    private var profilesSection: some View {
        Section {
            if model.profiles.isEmpty {
                Text("seerr.parent.profiles.empty", tableName: "Plinx")
                    .foregroundStyle(.textSecondary)
            }
            ForEach(model.profiles) { profile in
                PlinxSettingsCustomLink(
                    Text(verbatim: profile.name),
                    identifier: "seerr.settings.profile.\(profile.id)"
                ) {
                    SeerrProfileSettingsView(model: model, profileID: profile.id)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: profile.name)
                            .foregroundStyle(.textPrimary)
                        Text(verbatim: SeerrParentCopy.summary(profile.status))
                            .font(.cardMetadata)
                            .foregroundStyle(.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        } header: {
            Text("seerr.parent.profiles.section", tableName: "Plinx")
        } footer: {
            Text("seerr.parent.profiles.footer", tableName: "Plinx")
        }
    }

    private var removeSection: some View {
        Section {
            Button(role: .destructive) {
                isConfirmingRemoval = true
            } label: {
                Text("seerr.parent.server.remove", tableName: "Plinx")
            }
            .plinxSettingsRowButton(focusID: "seerr.settings.remove")
            .accessibilityIdentifier("seerr.settings.remove")
        } footer: {
            Text("seerr.parent.server.remove.footer", tableName: "Plinx")
        }
    }
}

/// One profile's Seerr link: the Seerr user, its permissions and "Allow anyway", request limits and the Seerr local
/// user a parent can link.
struct SeerrProfileSettingsView: View {
    let model: SeerrSettingsModel
    let profileID: String

    @State private var email = ""
    @State private var password = ""
    @State private var localUserMessage: String?
    @State private var isWorking = false

    private var profile: SeerrSettingsModel.ProfileLink? {
        model.profiles.first { $0.id == profileID }
    }

    var body: some View {
        PlinxSettingsPage(
            Text(verbatim: profile?.name ?? ""),
            identifier: "seerr.settings.profile.screen"
        ) {
            if let profile {
                statusSection(profile)
                if let linked = profile.status.linkedUser {
                    permissionsSection(linked, status: profile.status)
                }
                if case .linked = profile.status, let quota = profile.quota {
                    quotaSection(quota)
                }
                localUserSection(profile)
            }
        }
        .onAppear {
            email = profile?.localUserEmail ?? ""
        }
    }

    private func statusSection(_ profile: SeerrSettingsModel.ProfileLink) -> some View {
        Section {
            Text(verbatim: SeerrParentCopy.summary(profile.status))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("seerr.settings.profile.status")
            if let detail = SeerrParentCopy.detail(profile.status) {
                Text(verbatim: detail)
                    .font(.cardMetadata)
                    .foregroundStyle(.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if profile.status != .checking {
                Button {
                    Task { await model.recheck(profileID: profileID) }
                } label: {
                    Text("seerr.parent.server.check", tableName: "Plinx")
                }
                .plinxSettingsRowButton(focusID: "seerr.settings.profile.check")
                .accessibilityIdentifier("seerr.settings.profile.check")
            }
        } header: {
            Text("seerr.parent.profile.link.section", tableName: "Plinx")
        }
    }

    private func permissionsSection(_ linked: SeerrLinkedUser, status: SeerrProfileLinkStatus) -> some View {
        Section {
            ForEach(SeerrParentCopy.permissionLines(linked, status: status), id: \.self) { line in
                Text(verbatim: line)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if case .blocked = status, !linked.review.isAdministrator {
                Button {
                    Task { await model.allowAnyway(profileID: profileID) }
                } label: {
                    Text("seerr.parent.permissions.allow", tableName: "Plinx")
                }
                .plinxSettingsRowButton(focusID: "seerr.settings.profile.allow")
                .accessibilityIdentifier("seerr.settings.profile.allow")
            }
            if case .linked = status, linked.isAllowedAnyway {
                Button(role: .destructive) {
                    Task { await model.stopAllowing(profileID: profileID) }
                } label: {
                    Text("seerr.parent.permissions.stopAllowing", tableName: "Plinx")
                }
                .plinxSettingsRowButton(focusID: "seerr.settings.profile.stopAllowing")
                .accessibilityIdentifier("seerr.settings.profile.stopAllowing")
            }
        } header: {
            Text("seerr.parent.permissions.section", tableName: "Plinx")
        } footer: {
            Text("seerr.parent.permissions.footer", tableName: "Plinx")
        }
    }

    private func quotaSection(_ quota: SeerrUserQuota) -> some View {
        Section {
            LabeledContent {
                Text(verbatim: SeerrParentCopy.quota(quota.movie))
            } label: {
                PlinxSettingsRowLabel(Text("seerr.parent.quota.movies", tableName: "Plinx"), systemImage: "film")
            }
            LabeledContent {
                Text(verbatim: SeerrParentCopy.quota(quota.tv))
            } label: {
                PlinxSettingsRowLabel(Text("seerr.parent.quota.shows", tableName: "Plinx"), systemImage: "tv")
            }
        } header: {
            Text("seerr.parent.quota.section", tableName: "Plinx")
        } footer: {
            Text(
                LocalizedStringKey(
                    SeerrParentCopy.hasLimit(quota) ? "seerr.parent.quota.footer" : "seerr.parent.quota.suggestion"
                ),
                tableName: "Plinx"
            )
        }
    }

    private func localUserSection(_ profile: SeerrSettingsModel.ProfileLink) -> some View {
        Section {
            #if os(tvOS)
            PlinxTVTextEntry(
                text: $email,
                placeholder: "seerr.parent.local.email".plinxLocalized,
                showsSurface: true
            )
            .plinxSettingsTextEntry()
            .accessibilityIdentifier("seerr.settings.local.email")
            PlinxTVTextEntry(
                text: $password,
                placeholder: profile.localUserEmail == nil ? "seerr.parent.local.password".plinxLocalized : "••••••••",
                isSecure: true,
                showsSurface: true
            )
            .plinxSettingsTextEntry()
            .accessibilityIdentifier("seerr.settings.local.password")
            #else
            TextField(text: $email, prompt: Text("seerr.parent.local.email", tableName: "Plinx")) {
                Text("seerr.parent.local.email", tableName: "Plinx")
            }
            .textInputAutocapitalization(.never)
            .keyboardType(.emailAddress)
            .textContentType(.username)
            .autocorrectionDisabled()
            .accessibilityIdentifier("seerr.settings.local.email")
            SecureField(
                text: $password,
                prompt: Text(
                    LocalizedStringKey(
                        profile.localUserEmail == nil ? "seerr.parent.local.password" : "seerr.parent.local.saved"
                    ),
                    tableName: "Plinx"
                )
            ) {
                Text("seerr.parent.local.password", tableName: "Plinx")
            }
            .textContentType(.password)
            .accessibilityIdentifier("seerr.settings.local.password")
            #endif

            Button {
                saveLocalUser()
            } label: {
                Text("seerr.parent.local.save", tableName: "Plinx")
            }
            .plinxSettingsRowButton(focusID: "seerr.settings.local.save")
            .disabled(isWorking)
            .accessibilityIdentifier("seerr.settings.local.save")

            if profile.localUserEmail != nil {
                Button(role: .destructive) {
                    removeLocalUser()
                } label: {
                    Text("seerr.parent.local.remove", tableName: "Plinx")
                }
                .plinxSettingsRowButton(focusID: "seerr.settings.local.remove")
                .disabled(isWorking)
                .accessibilityIdentifier("seerr.settings.local.remove")
            }

            if let localUserMessage {
                Text(verbatim: localUserMessage)
                    .foregroundStyle(.textSecondary)
            }
        } header: {
            Text("seerr.parent.local.section", tableName: "Plinx")
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                Text("seerr.parent.local.footer", tableName: "Plinx")
                if model.instance?.localLogin == false {
                    Text("seerr.parent.notice.localSignInOff", tableName: "Plinx")
                }
            }
        }
    }

    private func saveLocalUser() {
        isWorking = true
        let email = email
        let password = password
        Task {
            do {
                try await model.saveLocalUser(profileID: profileID, email: email, password: password)
                self.password = ""
                localUserMessage = "seerr.parent.local.status.saved".plinxLocalized
            } catch SeerrSettingsModel.LocalUserError.missingFields {
                localUserMessage = "seerr.parent.local.status.missing".plinxLocalized
            } catch {
                localUserMessage = "seerr.parent.local.status.failed".plinxLocalized
            }
            isWorking = false
        }
    }

    private func removeLocalUser() {
        isWorking = true
        Task {
            await model.removeLocalUser(profileID: profileID)
            email = ""
            password = ""
            localUserMessage = "seerr.parent.local.status.removed".plinxLocalized
            isWorking = false
        }
    }
}

// MARK: - Parent copy

/// Plain words for what Seerr answered. Parent settings only.
enum SeerrParentCopy {
    static func version(_ instance: SeerrInstance) -> String {
        let version = instance.version ?? "seerr.parent.server.versionUnknown".plinxLocalized
        let verdict = instance.isSupportedVersion
            ? "seerr.parent.server.supported".plinxLocalized
            : "seerr.parent.server.unsupported".plinxLocalized
        return "\(version) · \(verdict)"
    }

    static func mediaServer(_ type: SeerrMediaServerType) -> String {
        switch type {
        case .plex: "seerr.parent.mediaServer.plex".plinxLocalized
        case .jellyfin: "seerr.parent.mediaServer.jellyfin".plinxLocalized
        case .emby: "seerr.parent.mediaServer.emby".plinxLocalized
        case .notConfigured: "seerr.parent.mediaServer.none".plinxLocalized
        case .unknown: "seerr.parent.mediaServer.unknown".plinxLocalized
        }
    }

    static func notice(_ notice: SeerrServerNotice) -> String {
        switch notice {
        case let .unsupportedVersion(version):
            String(format: "seerr.parent.notice.unsupportedVersion".plinxLocalized, version)
        case .unreadableVersion:
            "seerr.parent.notice.unreadableVersion".plinxLocalized
        case .mediaServerUnsupported:
            "seerr.parent.notice.mediaServerUnsupported".plinxLocalized
        case .imageCachingOff:
            "seerr.parent.notice.imageCachingOff".plinxLocalized
        case .localSignInOff:
            "seerr.parent.notice.localSignInOff".plinxLocalized
        case .newPlexSignInOff:
            "seerr.parent.notice.newPlexSignInOff".plinxLocalized
        }
    }

    static func noticeSymbol(_ notice: SeerrServerNotice) -> String {
        switch notice {
        case .unsupportedVersion, .unreadableVersion: "xmark.octagon.fill"
        case .mediaServerUnsupported: "server.rack"
        case .imageCachingOff: "photo"
        case .localSignInOff: "key.fill"
        case .newPlexSignInOff: "person.crop.circle.badge.plus"
        }
    }

    static func noticeIdentifier(_ notice: SeerrServerNotice) -> String {
        switch notice {
        case .unsupportedVersion: "unsupportedVersion"
        case .unreadableVersion: "unreadableVersion"
        case .mediaServerUnsupported: "mediaServerUnsupported"
        case .imageCachingOff: "imageCachingOff"
        case .localSignInOff: "localSignInOff"
        case .newPlexSignInOff: "newPlexSignInOff"
        }
    }

    static func method(_ method: SeerrSignInMethod) -> String {
        switch method {
        case .plexHome: "seerr.parent.method.plexHome".plinxLocalized
        case .jellyfinQuickConnect: "seerr.parent.method.jellyfinQuickConnect".plinxLocalized
        case .local: "seerr.parent.method.local".plinxLocalized
        }
    }

    /// One line per profile row.
    static func summary(_ status: SeerrProfileLinkStatus) -> String {
        switch status {
        case .checking: "seerr.parent.link.checking".plinxLocalized
        case .serverNotSet: "seerr.parent.link.serverNotSet".plinxLocalized
        case .serverUnreachable: "seerr.parent.link.serverUnreachable".plinxLocalized
        case .serverUnsupported: "seerr.parent.link.serverUnsupported".plinxLocalized
        case .noIdentity: "seerr.parent.link.noIdentity".plinxLocalized
        case .localSignInOff: "seerr.parent.link.localSignInOff".plinxLocalized
        case .refused: "seerr.parent.link.refused".plinxLocalized
        case .jellyfinAdministrator: "seerr.parent.link.jellyfinAdministrator".plinxLocalized
        case .unreadablePermissions: "seerr.parent.link.unreadablePermissions".plinxLocalized
        case .unavailable: "seerr.parent.link.unavailable".plinxLocalized
        case let .linked(linked):
            String(format: "seerr.parent.link.linked".plinxLocalized, linked.name, method(linked.method))
        case let .blocked(linked):
            String(format: "seerr.parent.link.blocked".plinxLocalized, linked.name, method(linked.method))
        }
    }

    /// What the parent can do about it, when there is something.
    static func detail(_ status: SeerrProfileLinkStatus) -> String? {
        switch status {
        case .noIdentity: "seerr.parent.link.noIdentity.detail".plinxLocalized
        case .localSignInOff: "seerr.parent.notice.localSignInOff".plinxLocalized
        case .refused: "seerr.parent.link.refused.detail".plinxLocalized
        case .linked, .blocked, .checking, .serverNotSet, .serverUnreachable, .serverUnsupported,
             .jellyfinAdministrator, .unreadablePermissions, .unavailable:
            nil
        }
    }

    /// The permission review in plain words: why a user is blocked, what a parent allowed, and what only warns.
    static func permissionLines(_ linked: SeerrLinkedUser, status: SeerrProfileLinkStatus) -> [String] {
        let review = linked.review
        if review.isAdministrator {
            return ["seerr.parent.permissions.admin".plinxLocalized]
        }
        var lines: [String] = []
        if !review.risky.isEmpty {
            let names = review.risky.map(permissionName).joined(separator: ", ")
            if case .blocked = status {
                lines.append(String(format: "seerr.parent.permissions.blocked".plinxLocalized, names))
            } else {
                lines.append(String(format: "seerr.parent.permissions.allowed".plinxLocalized, names))
            }
        }
        for permission in review.warned {
            lines.append(warning(permission))
        }
        if !review.canRequest {
            lines.append("seerr.parent.permissions.noRequest".plinxLocalized)
        }
        if lines.isEmpty {
            lines.append("seerr.parent.permissions.requestOnly".plinxLocalized)
        }
        return lines
    }

    static func permissionName(_ permission: SeerrPermission) -> String {
        switch permission {
        case .manageSettings: "seerr.parent.permission.manageSettings".plinxLocalized
        case .manageUsers: "seerr.parent.permission.manageUsers".plinxLocalized
        case .manageRequests: "seerr.parent.permission.manageRequests".plinxLocalized
        case .autoApprove: "seerr.parent.permission.autoApprove".plinxLocalized
        case .autoApproveMovie: "seerr.parent.permission.autoApproveMovie".plinxLocalized
        case .autoApproveTV: "seerr.parent.permission.autoApproveTV".plinxLocalized
        case .autoApprove4K: "seerr.parent.permission.autoApprove4K".plinxLocalized
        case .autoApprove4KMovie: "seerr.parent.permission.autoApprove4KMovie".plinxLocalized
        case .autoApprove4KTV: "seerr.parent.permission.autoApprove4KTV".plinxLocalized
        case .autoRequest: "seerr.parent.permission.autoRequest".plinxLocalized
        case .autoRequestMovie: "seerr.parent.permission.autoRequestMovie".plinxLocalized
        case .autoRequestTV: "seerr.parent.permission.autoRequestTV".plinxLocalized
        default: String(describing: permission)
        }
    }

    private static func warning(_ permission: SeerrPermission) -> String {
        switch permission {
        case .requestView: "seerr.parent.permissions.warning.requestView".plinxLocalized
        case .requestAdvanced: "seerr.parent.permissions.warning.advanced".plinxLocalized
        default: "seerr.parent.permissions.warning.4k".plinxLocalized
        }
    }

    static func hasLimit(_ quota: SeerrUserQuota) -> Bool {
        [quota.movie, quota.tv].contains { ($0.limit ?? 0) > 0 }
    }

    static func quota(_ restriction: SeerrQuotaRestriction) -> String {
        guard let limit = restriction.limit, limit > 0 else {
            return "seerr.parent.quota.none".plinxLocalized
        }
        let remaining = restriction.remaining ?? max(limit - (restriction.used ?? 0), 0)
        return String(
            format: "seerr.parent.quota.limited".plinxLocalized,
            remaining,
            limit,
            restriction.days ?? 7
        )
    }
}

extension SeerrProfileLinkStatus {
    /// The Seerr user of a linked or blocked profile.
    var linkedUser: SeerrLinkedUser? {
        switch self {
        case let .linked(linked), let .blocked(linked):
            linked
        default:
            nil
        }
    }
}
