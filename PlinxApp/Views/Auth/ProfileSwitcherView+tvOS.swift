#if os(tvOS)
import PlinxUI
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// Plinx profile picker (Apple TV)
//
// The one `ProfileSwitcherView` on tvOS (formerly `PlinxProfileSwitcherTVView`;
// upstream's tvOS picker was not kept). Dark Plinx surfaces, the shared
// focus ring, and a remote-friendly PIN keypad driven by the shared
// `ProfileSwitcherViewModel`. Parental rules: see `PlinxProfileSwitchRules`
// and the iOS picker; the profile-management modal is re-gated the same way.
// ─────────────────────────────────────────────────────────────────────────────

@MainActor
struct ProfileSwitcherView: View {
    private enum PinFocusTarget: Hashable {
        case digit(String)
        case delete
        case cancel
    }

    private enum ManagementSheet: Identifiable {
        case profiles
        case connection(LocalProfile)

        var id: String {
            switch self {
            case .profiles:
                "profiles"
            case let .connection(profile):
                "connection.\(profile.id)"
            }
        }
    }

    @Environment(SessionManager.self) private var sessionManager
    @Environment(ParentalAccessCoordinator.self) private var parentalAccess
    @State private var viewModel: ProfileSwitcherViewModel
    @State private var parentalRequest: PlinxParentalRequest?
    @State private var managementSheet: ManagementSheet?
    @State private var relocksAfterManagement = false
    @State private var isShowingLogoutConfirmation = false
    @State private var isSigningOut = false
    @FocusState private var focusedProfileID: String?
    @FocusState private var isLogoutFocused: Bool
    @FocusState private var pinFocusTarget: PinFocusTarget?
    @Namespace private var profileFocusNamespace
    private let loadsProfilesOnAppear: Bool
    private let onClose: (() -> Void)?

    private let profileColumns = [
        GridItem(.adaptive(minimum: Metrics.cardMinWidth, maximum: Metrics.cardMaxWidth), spacing: Metrics.cardSpacing),
    ]

    /// - Parameters:
    ///   - loadsProfilesOnAppear: `false` keeps fixture choices set by UI-test harnesses.
    ///   - onClose: set when presented from protected Settings.
    init(
        viewModel: ProfileSwitcherViewModel,
        loadsProfilesOnAppear: Bool = true,
        onClose: (() -> Void)? = nil
    ) {
        _viewModel = State(initialValue: viewModel)
        self.loadsProfilesOnAppear = loadsProfilesOnAppear
        self.onClose = onClose
    }

    private var isChoosingHomeUser: Bool {
        if case .chooseHomeUser = viewModel.mode {
            return true
        }
        return false
    }

    var body: some View {
        ZStack {
            PlinxAmbientBackground(intensity: .restrained)

            if let pinChoice = viewModel.pinChoice {
                pinStage(for: pinChoice)
                    .transition(.opacity)
            } else {
                picker
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: viewModel.pinChoice)
        .disabled(isSigningOut)
        .task {
            if loadsProfilesOnAppear {
                await viewModel.load()
            }
            await Task.yield()
            restoreInitialProfileFocus()
        }
        .onChange(of: viewModel.choices) { _, _ in
            restoreInitialProfileFocus()
        }
        .onChange(of: viewModel.pinChoice) { _, choice in
            if choice != nil {
                pinFocusTarget = .digit("1")
            } else {
                focusedProfileID = viewModel.highlightedID ?? preferredProfileID
            }
        }
        .onChange(of: viewModel.profileNeedingConnection) { _, profile in
            guard let profile else { return }
            viewModel.profileNeedingConnection = nil
            presentManagement(.connection(profile))
        }
        .alert(Text("common.actions.logOut", tableName: "Plinx"), isPresented: $isShowingLogoutConfirmation) {
            Button(role: .destructive) {
                isSigningOut = true
                Task {
                    // The one full sign-out, as in Settings.
                    await PlinxSignOut.signOut(sessionManager: sessionManager, parentalAccess: parentalAccess)
                    isSigningOut = false
                }
            } label: {
                Text("common.actions.logOut", tableName: "Plinx")
            }
            Button("common.actions.cancel", role: .cancel) {}
        } message: {
            Text(Self.logoutMessage)
        }
        .taskPresentation(item: $managementSheet, style: .compactModal, onDismiss: managementDidClose) { sheet in
            // Re-gated like Settings: the gate relocks when the app leaves the
            // foreground, and profile management must not outlive it.
            if parentalAccess.isUnlocked {
                switch sheet {
                case .profiles:
                    NavigationStack { ProfilesSettingsView() }
                case let .connection(profile):
                    TaskModalNavigationView {
                        ProfileDetailView(profileID: profile.id, startsWithNewConnection: true)
                    }
                }
            } else {
                ParentalGateView(onAllowed: {})
            }
        }
        .plinxParentalApproval($parentalRequest)
        // Containers, so the screen's identifier does not replace its controls' own.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("profileSwitcher.tv")
        .focusScope(profileFocusNamespace)
    }

    // MARK: - Picker

    /// The page stands on the Apple TV content edge (`LayoutMetrics.tvContentEdgeInset`), which is the safe area, so
    /// it pads only vertically; the scroll view does not clip, so a focused card's scale and glow reach past the edge.
    private var picker: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.sectionSpacing) {
                header

                if let error = viewModel.errorMessage {
                    errorCard(error)
                }

                profilesGrid
            }
            .padding(.vertical, Metrics.verticalPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollClipDisabled()
    }

    private var header: some View {
        HStack(alignment: .top, spacing: Metrics.headerButtonSpacing) {
            VStack(alignment: .leading, spacing: Metrics.titleSpacing) {
                Text("auth.profile.header.title")
                    .font(.heroTitle)
                    .foregroundStyle(.textPrimary)
                    .accessibilityAddTraits(.isHeader)

                Text(isChoosingHomeUser ? Self.homeUserSubtitle : Self.pickerSubtitle)
                    .font(.bodyText)
                    .foregroundStyle(.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: Metrics.subtitleMaxWidth, alignment: .leading)
            }

            Spacer(minLength: Metrics.headerButtonSpacing)

            // While adding an account, Menu returns to the previous setup step.
            HStack(spacing: Metrics.headerButtonSpacing) {
                if !isChoosingHomeUser {
                    if PlinxProfileSwitchRules.showsManageProfiles(mode: viewModel.mode) {
                        headerButton(
                            titleKey: "profiles.manage",
                            systemImage: "person.2.badge.gearshape",
                            identifier: "profileSwitcher.manage",
                            usesPlinxTable: false,
                            action: { presentManagement(.profiles) }
                        )
                    }
                    if let onClose {
                        headerButton(
                            titleKey: "common.actions.close",
                            systemImage: "xmark",
                            identifier: "profileSwitcher.close",
                            action: onClose
                        )
                    } else if viewModel.canCancel {
                        headerButton(
                            titleKey: "common.actions.cancel",
                            systemImage: "xmark",
                            identifier: "profileSwitcher.cancel",
                            action: { viewModel.cancel() }
                        )
                    }
                    logoutButton
                }
            }
            .focusSection()
        }
    }

    /// A supporting action in the header: the Plinx secondary button, which exposes `plinxSecondary`.
    private func headerButton(
        titleKey: String,
        systemImage: String,
        identifier: String,
        usesPlinxTable: Bool = true,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label {
                if usesPlinxTable {
                    Text(LocalizedStringKey(titleKey), tableName: "Plinx")
                } else {
                    Text(LocalizedStringKey(titleKey))
                }
            } icon: {
                Image(systemName: systemImage)
            }
        }
        .buttonStyle(.plinx(.secondary, width: .fit))
        .onMoveCommand { direction in
            guard direction == .down else { return }
            focusedProfileID = preferredProfileID
        }
        .accessibilityIdentifier(identifier)
    }

    /// The Plinx destructive button, which exposes `plinxDestructive`.
    private var logoutButton: some View {
        Button {
            parentalAccess.requireParent($parentalRequest) {
                isShowingLogoutConfirmation = true
            }
        } label: {
            Label {
                Text("common.actions.logOut", tableName: "Plinx")
            } icon: {
                Image(systemName: "rectangle.portrait.and.arrow.right")
            }
        }
        .buttonStyle(.plinx(.destructive, width: .fit))
        .focused($isLogoutFocused)
        .onMoveCommand { direction in
            guard direction == .down else { return }
            focusedProfileID = preferredProfileID
        }
        .accessibilityIdentifier("profileSwitcher.logout")
    }

    private var profilesGrid: some View {
        LazyVGrid(columns: profileColumns, alignment: .leading, spacing: Metrics.cardSpacing) {
            if viewModel.choices.isEmpty {
                loadingState
            }

            ForEach(viewModel.choices) { choice in
                profileButton(for: choice)
            }
        }
    }

    @ViewBuilder
    private var loadingState: some View {
        if viewModel.isLoading {
            PlinxBrandedLoadingView(
                context: .content,
                titleKey: LocalizedStringResource("auth.profile.loading")
            )
            .frame(maxWidth: .infinity, minHeight: 240)
        } else if viewModel.errorMessage == nil {
            Text("auth.profile.empty")
                .font(.bodyText)
                .foregroundStyle(.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// The iPhone and iPad card on Apple TV: a round avatar over the name and one support line on an opaque plate.
    /// The active profile keeps an accent outline and a checkmark, so selection shows without focus; focus is the
    /// Plinx focus surface on the whole card (gradient ring, glow and a restrained scale).
    private func profileButton(for choice: ProfileChoice) -> some View {
        let isSelected = choice.isActive
        let detail = choice.detail ?? ""
        let cardShape = RoundedRectangle(cornerRadius: Radius.overlay, style: .continuous)

        return Button {
            choose(choice)
        } label: {
            VStack(spacing: LayoutMetrics.cardLabelSpacing) {
                avatar(for: choice)
                    .frame(width: Metrics.avatarSize, height: Metrics.avatarSize)

                VStack(spacing: Metrics.cardLabelLineSpacing) {
                    Text(choice.name)
                        .font(.rowTitle)
                        .foregroundStyle(.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    // An empty Text takes no line height, so a card without a support line reserves it with a space
                    // and every card in the grid keeps one height.
                    Text(verbatim: detail.isEmpty ? " " : detail)
                        .font(.cardMetadata)
                        .foregroundStyle(.textSecondary)
                        .lineLimit(1)
                        .opacity(detail.isEmpty ? 0 : 1)
                        .accessibilityHidden(detail.isEmpty)
                }
            }
            .padding(.horizontal, Metrics.cardPadding)
            .padding(.vertical, Metrics.cardPadding)
            .frame(maxWidth: .infinity)
            .background(cardShape.fill(.surfaceSolid))
            .overlay(
                cardShape.strokeBorder(
                    isSelected ? Color.accentColor : Color.strokeHairline,
                    lineWidth: isSelected ? 2.5 : 1
                )
            )
            .overlay(alignment: .topTrailing) {
                profileStatusBadge(isSelected: isSelected, isProtected: choice.requiresPIN)
            }
            .contentShape(cardShape)
        }
        .focused($focusedProfileID, equals: choice.id)
        .prefersDefaultFocus(choice.id == preferredProfileID, in: profileFocusNamespace)
        .onMoveCommand { direction in
            guard direction == .up, !isChoosingHomeUser else { return }
            isLogoutFocused = true
        }
        .plinxTVFocusButton(style: .tvButton(cornerRadius: Radius.overlay))
        .disabled(viewModel.switchingID != nil)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        // The lock badge is decorative; VoiceOver hears the PIN in the hint, as on iPhone and iPad.
        .accessibilityHint(
            choice.requiresPIN ? Text("auth.profile.pin.title") : Text(verbatim: "")
        )
        .accessibilityIdentifier("profileSwitcher.profile.\(choice.id)")
        .plinxDesignSemantic(
            isSelected ? "activeProfilePlinxSurface" : "profilePlinxSurface"
        )
    }

    private func avatar(for choice: ProfileChoice) -> some View {
        ZStack {
            if let url = choice.avatarURL {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    placeholderAvatar(for: choice)
                }
            } else {
                placeholderAvatar(for: choice)
            }
        }
        .clipShape(Circle())
        .overlay {
            if viewModel.switchingID == choice.id || viewModel.enteringID == choice.id {
                Circle()
                    .fill(.overlayScrim)
                ProgressView().tint(Color.accentColor)
            }
        }
    }

    private func placeholderAvatar(for choice: ProfileChoice) -> some View {
        LinearGradient(
            colors: [choice.tint.opacity(0.95), choice.tint.opacity(0.55)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .overlay(
            // Sized from the avatar, as on iPhone and iPad.
            Text(verbatim: choice.initials)
                .font(.system(size: Metrics.avatarSize * 0.36, weight: .heavy, design: .rounded))
                .foregroundStyle(PlinxBrand.shell.opacity(0.85))
        )
    }

    /// The lock and checkmark glyphs of a profile's badge, as on iPhone and iPad: `IconSize.badge` in a fixed circle.
    static let lockBadgeFont: Font = .system(size: IconSize.badge, weight: .bold)
    static let selectedBadgeFont: Font = .system(size: IconSize.badge, weight: .heavy)

    @ViewBuilder
    private func profileStatusBadge(isSelected: Bool, isProtected: Bool) -> some View {
        if isProtected {
            Image(systemName: "lock.fill")
                .font(Self.lockBadgeFont)
                .foregroundStyle(.textSupporting)
                .frame(width: Metrics.badgeSize, height: Metrics.badgeSize)
                .background(Circle().fill(.badgeBackground))
                .padding(Metrics.badgeInset)
                .accessibilityHidden(true)
        } else if isSelected {
            Image(systemName: "checkmark")
                .font(Self.selectedBadgeFont)
                .foregroundStyle(PlinxBrand.shell)
                .frame(width: Metrics.badgeSize, height: Metrics.badgeSize)
                .background(Circle().fill(Color.accentColor))
                .padding(Metrics.badgeInset)
                .accessibilityHidden(true)
        }
    }

    private func errorCard(_ message: String) -> some View {
        HStack(spacing: Metrics.headerButtonSpacing) {
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .font(.rowTitle)
                .foregroundStyle(.textPrimary)

            Spacer()

            Button {
                Task { await viewModel.load() }
            } label: {
                Label("common.actions.retry", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.plinx(.secondary, width: .fit))
            .accessibilityIdentifier("profileSwitcher.retry")
        }
        .padding(Metrics.cardPadding)
        .background(
            RoundedRectangle(cornerRadius: Radius.glass, style: .continuous)
                .fill(.surfaceSolid)
        )
    }

    // MARK: - PIN keypad

    private func pinStage(for choice: ProfileChoice) -> some View {
        VStack(alignment: .center, spacing: Metrics.pinStageSpacing) {
            // The title leads; the prompt (or the error) reads under it in the body role.
            VStack(spacing: Metrics.titleSpacing) {
                Text("auth.profile.pin.title")
                    .font(.heroTitle)
                    .foregroundStyle(.textPrimary)
                    .accessibilityAddTraits(.isHeader)

                Text(viewModel.errorMessage ?? String(localized: "auth.profile.pin.prompt \(choice.name)"))
                    .font(.bodyText)
                    .foregroundStyle(.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: Metrics.subtitleMaxWidth)
            }

            pinDisplay
            keypad

            // The Plinx secondary button, which exposes `plinxSecondary`.
            Button {
                viewModel.cancelPIN()
            } label: {
                Text("common.actions.cancel")
            }
            .buttonStyle(.plinx(.secondary))
            .focused($pinFocusTarget, equals: .cancel)
            .accessibilityIdentifier("profileSwitcher.pin.cancel")
        }
        .padding(.vertical, Metrics.verticalPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { pinFocusTarget = .digit("1") }
        .onExitCommand(perform: viewModel.cancelPIN)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("profileSwitcher.pin.sheet")
    }

    private var pinDisplay: some View {
        HStack(spacing: Metrics.pinCellSpacing) {
            ForEach(0 ..< 4, id: \.self) { index in
                RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                    .fill(.surfaceSolid)
                    .frame(width: Metrics.pinCellSize.width, height: Metrics.pinCellSize.height)
                    .overlay {
                        Text(index < viewModel.pin.count ? "•" : "")
                            .font(.tileTitle)
                            .foregroundStyle(.textPrimary)
                    }
            }
        }
        .modifier(PlinxPINShake(trigger: viewModel.rejectedPINCount))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("auth.profile.pin.title"))
        .accessibilityValue(viewModel.pin.isEmpty ? "Empty" : String(repeating: "•", count: viewModel.pin.count))
        .accessibilityIdentifier("profileSwitcher.pin.display")
    }

    private let keypadColumns = Array(
        repeating: GridItem(.fixed(Metrics.keySize.width), spacing: Metrics.keySpacing),
        count: 3
    )

    private var keypad: some View {
        LazyVGrid(columns: keypadColumns, spacing: Metrics.keySpacing) {
            ForEach(["1", "2", "3", "4", "5", "6", "7", "8", "9"], id: \.self) {
                keypadDigitButton($0)
            }

            Color.clear.frame(width: Metrics.keySize.width, height: Metrics.keySize.height)
            keypadDigitButton("0")
            keypadDeleteButton
        }
    }

    /// A key draws its own body, so it takes the Apple TV button focus (`PlinxFocusSurfaceStyle.tvButton`).
    private func keypadKey(_ label: some View) -> some View {
        label
            .foregroundStyle(.textPrimary)
            .frame(width: Metrics.keySize.width, height: Metrics.keySize.height)
            .background(
                RoundedRectangle(cornerRadius: Radius.row, style: .continuous)
                    .fill(.surfaceSolid)
            )
    }

    private func keypadDigitButton(_ digit: String) -> some View {
        Button {
            viewModel.appendPINDigit(digit)
        } label: {
            keypadKey(Text(digit).font(.tileTitle).monospacedDigit())
        }
        .focused($pinFocusTarget, equals: .digit(digit))
        .plinxTVFocusButton(style: .tvButton(cornerRadius: Radius.row))
        .disabled(viewModel.switchingID != nil)
        .accessibilityIdentifier("profileSwitcher.pin.key.\(digit)")
    }

    private var keypadDeleteButton: some View {
        Button {
            viewModel.deletePINDigit()
        } label: {
            keypadKey(
                Image(systemName: "delete.left.fill")
                    .font(.system(size: IconSize.control, weight: .bold))
            )
        }
        .focused($pinFocusTarget, equals: .delete)
        .plinxTVFocusButton(style: .tvButton(cornerRadius: Radius.row))
        .disabled(viewModel.pin.isEmpty)
        .accessibilityIdentifier("profileSwitcher.pin.delete")
    }

    // MARK: - Focus

    private var preferredProfileID: String? {
        guard !viewModel.choices.isEmpty else { return nil }
        return (viewModel.choices.first(where: \.isActive) ?? viewModel.choices.first)?.id
    }

    private func restoreInitialProfileFocus() {
        guard focusedProfileID == nil, !isLogoutFocused, viewModel.pinChoice == nil else { return }
        focusedProfileID = preferredProfileID
    }

    // MARK: - Actions

    private func choose(_ choice: ProfileChoice) {
        guard viewModel.switchingID == nil, !isSigningOut else { return }
        if PlinxProfileSwitchRules.requiresParentalApproval(
            choosing: choice,
            mode: viewModel.mode,
            sessionManager: sessionManager
        ) {
            parentalAccess.requireParent($parentalRequest) {
                viewModel.choose(choice)
            }
        } else {
            viewModel.choose(choice)
        }
    }

    private func presentManagement(_ sheet: ManagementSheet) {
        let wasUnlocked = parentalAccess.isUnlocked
        parentalAccess.requireParent($parentalRequest, relocksAfterAction: false) {
            relocksAfterManagement = !wasUnlocked
            managementSheet = sheet
        }
    }

    private func managementDidClose() {
        viewModel.refreshChoices()
        if relocksAfterManagement {
            relocksAfterManagement = false
            parentalAccess.lock()
        }
    }
}

/// Apple TV layout of the profile picker that no PlinxUI token names. The page's leading and trailing edge is the
/// safe area (`LayoutMetrics.tvContentEdgeInset`), so none of these is a horizontal page inset.
private enum Metrics {
    /// Above the title and below the last row of cards.
    static let verticalPadding: CGFloat = 60
    /// Title to subtitle, and the PIN stage's title to its prompt.
    static let titleSpacing: CGFloat = 12
    /// Header to the error card and the cards.
    static let sectionSpacing: CGFloat = 48
    /// The subtitle and the PIN prompt keep a readable line length.
    static let subtitleMaxWidth: CGFloat = 1000
    static let headerButtonSpacing: CGFloat = 20

    static let cardMinWidth: CGFloat = 280
    static let cardMaxWidth: CGFloat = 320
    /// Room for a focused card's scale and glow.
    static let cardSpacing: CGFloat = 40
    static let cardPadding: CGFloat = 24
    static let cardLabelLineSpacing: CGFloat = 4
    static let avatarSize: CGFloat = 168
    static let badgeSize: CGFloat = 34
    static let badgeInset: CGFloat = 14

    static let pinStageSpacing: CGFloat = 32
    static let pinCellSize = CGSize(width: 82, height: 64)
    static let pinCellSpacing: CGFloat = 14
    static let keySize = CGSize(width: 128, height: 62)
    static let keySpacing: CGFloat = 12
}

/// Short horizontal shake after a rejected PIN.
private struct PlinxPINShake: ViewModifier {
    let trigger: Int
    @State private var offset: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .offset(x: offset)
            .onChange(of: trigger) { _, _ in
                withAnimation(.spring(response: 0.12, dampingFraction: 0.2)) {
                    offset = 18
                }
                withAnimation(.spring(response: 0.3, dampingFraction: 0.5).delay(0.12)) {
                    offset = 0
                }
            }
    }
}
#endif
