import PlinxCore
import PlinxUI
import SwiftUI

/// The Plinx settings screen, protected by a parental gate.
///
/// Everything here is parent-only. One gated container and one access lease
/// hold the whole tree, and the layouts (`PlinxSettingsShells.swift`, the
/// Apple TV split) only arrange the same section pages
/// (`SettingsSectionPage`), listed by `SettingsSection`. Upstream's Settings
/// shells were not kept, so playback speed, external players, trackers and
/// Seerr integrations never appear.
struct PlinxSettingsView: View {
    @Environment(ParentalAccessCoordinator.self) private var parentalAccessCoordinator
    private let bypassGateForTesting: Bool
    private let contentFocusRequest: Int
    private let onRequestShellNavigationFocus: () -> Void
    private let onClose: (() -> Void)?

    /// - Parameters:
    ///   - isUnlocked: Debug UI-test routes only; skips the gate.
    ///   - onClose: closes Settings through the presenting shell, which
    ///     relocks the gate. `nil` shows no close button.
    init(
        isUnlocked: Bool = false,
        contentFocusRequest: Int = 0,
        onRequestShellNavigationFocus: @escaping () -> Void = {},
        onClose: (() -> Void)? = nil
    ) {
        bypassGateForTesting = isUnlocked
        self.contentFocusRequest = contentFocusRequest
        self.onRequestShellNavigationFocus = onRequestShellNavigationFocus
        self.onClose = onClose
    }

    var body: some View {
        if bypassGateForTesting || parentalAccessCoordinator.isUnlocked {
            SettingsBody(
                contentFocusRequest: contentFocusRequest,
                onRequestShellNavigationFocus: onRequestShellNavigationFocus,
                onClose: onClose
            )
        } else {
            ParentalGateView(onAllowed: {})
        }
    }
}

// MARK: - Settings body

private struct SettingsBody: View {
    let contentFocusRequest: Int
    let onRequestShellNavigationFocus: () -> Void
    let onClose: (() -> Void)?

    @Environment(LibraryStore.self) private var libraryStore
    @Environment(ParentalAccessCoordinator.self) private var parentalAccessCoordinator

    @State private var accessLease = PlinxSettingsAccessLease()
    /// Kids and content every time Settings opens (decision 3A).
    @State private var section = SettingsSection.first

    #if os(tvOS)
    @Environment(SettingsManager.self) private var settingsManager
    @Environment(SessionManager.self) private var sessionManager
    @AppStorage(PlinxSafetyPreferences.maxMovieRatingKey)
    private var maxMovieRatingRaw = PlinxSafetyPreferences.defaultMovieRating.rawValue
    @AppStorage(PlinxSafetyPreferences.maxTVRatingKey)
    private var maxTVRatingRaw = PlinxSafetyPreferences.defaultTVRating.rawValue
    @AppStorage(PlinxSafetyPreferences.excludeUnratedKey) private var excludeUnrated = true
    @AppStorage(PlinxNavigationPreference.showSearchInMainNavigationStorageKey)
    private var showSearchInMainNavigation = PlinxNavigationPreference.defaultShowSearchInMainNavigation
    @State private var isPresentingProfileSwitcher = false
    @State private var isConfirmingSignOut = false
    @State private var isSigningOut = false
    @FocusState private var isFirstSettingFocused: Bool
    @State private var contentFocusGeneration = 0
    #else
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    var body: some View {
        platformContent
            .task {
                if libraryStore.libraries.isEmpty {
                    try? await libraryStore.loadLibraries()
                }
            }
            .onAppear {
                accessLease.hold(parentalAccessCoordinator)
            }
    }

    @ViewBuilder
    private var platformContent: some View {
        #if os(tvOS)
        tvSettingsContent
            .sheet(isPresented: $isPresentingProfileSwitcher) {
                NavigationStack {
                    ProfileSwitcherView(
                        viewModel: ProfileSwitcherViewModel(sessionManager: sessionManager),
                        onClose: { isPresentingProfileSwitcher = false }
                    )
                }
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
        #else
        if PlinxSettingsLayoutPolicy.usesSidebar(
            isPad: UIDevice.current.userInterfaceIdiom == .pad,
            horizontalSizeClass: horizontalSizeClass
        ) {
            PlinxSettingsSplitShell(
                selection: $section,
                sections: SettingsSection.visible(),
                onClose: onClose
            )
        } else {
            PlinxSettingsPhoneShell(
                selection: $section,
                sections: SettingsSection.visible(),
                onClose: onClose
            )
        }
        #endif
    }

    #if os(tvOS)
    private var youtarrConfigurationStore: YoutarrConfigurationStore {
        DemoFixtureBootstrap.isActive ? DemoPreferences.youtarrStore : YoutarrConfigurationStore()
    }

    private func signOut() {
        guard !isSigningOut else { return }
        isSigningOut = true
        Task {
            await PlinxSignOut.signOut(
                sessionManager: sessionManager,
                parentalAccess: parentalAccessCoordinator
            )
            isSigningOut = false
        }
    }
    #endif

    // MARK: - Apple TV

    #if os(tvOS)
    private var tvSettingsContent: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 34) {
                TvSettingsSection(title: plinxText("settings.content.section")) {
                    tvNavigationLink(
                        title: plinxText("settings.libraries.title"),
                        icon: "square.grid.2x2.fill",
                        destination: VisibleLibrariesView()
                    )
                    .focused($isFirstSettingFocused)
                    .accessibilityIdentifier("settings.libraries")
                    .onMoveCommand { direction in
                        guard direction == .up else { return }
                        contentFocusGeneration &+= 1
                        onRequestShellNavigationFocus()
                    }
                    tvNavigationLink(
                        title: plinxText("settings.homescreen.title"),
                        icon: "house.fill",
                        destination: HomeScreenSettingsView()
                    )
                    tvNavigationLink(
                        title: plinxText("settings.libraryViews.title"),
                        icon: "rectangle.3.group.fill",
                        destination: LibraryViewsSettingsView()
                    )
                    tvNavigationLink(
                        title: plinxText("youtarr.settings.title"),
                        icon: "sparkles.tv",
                        destination: YoutarrSettingsView(configurationStore: youtarrConfigurationStore)
                    )
                    .accessibilityIdentifier("settings.youtarr")
                    TvSettingsToggleRow(
                        title: plinxText("settings.navigation.showSearchInMainNavigation"),
                        icon: "magnifyingglass",
                        isOn: $showSearchInMainNavigation
                    )
                }

                TvSettingsSection(title: plinxText("settings.appearance.section")) {
                    tvNavigationLink(
                        title: plinxText("settings.appearance.title"),
                        icon: "paintpalette.fill",
                        destination: AppearanceSettingsView()
                    )
                }

                TvSettingsSection(
                    title: plinxText("settings.safety.title"),
                    footer: plinxText("settings.safety.excludeUnrated.description")
                ) {
                    NavigationLink {
                        TvRatingChooser(
                            title: plinxText("settings.safety.movie.rating.title"),
                            ratings: PlinxRating.movieRatings.map(\.rawValue),
                            selection: $maxMovieRatingRaw
                        )
                    } label: {
                        TvSettingsRow(
                            title: plinxText("settings.safety.movie.rating.title"),
                            icon: "film.fill",
                            trailingValue: maxMovieRatingRaw,
                            showsChevron: true
                        )
                    }
                    .buttonStyle(PlinkButtonStyle())
                    .focusEffectDisabled()
                    .accessibilityIdentifier("settings.rating.movie")

                    NavigationLink {
                        TvRatingChooser(
                            title: plinxText("settings.safety.tv.rating.title"),
                            ratings: PlinxRating.tvRatings.map(\.rawValue),
                            selection: $maxTVRatingRaw
                        )
                    } label: {
                        TvSettingsRow(
                            title: plinxText("settings.safety.tv.rating.title"),
                            icon: "tv.fill",
                            trailingValue: maxTVRatingRaw,
                            showsChevron: true
                        )
                    }
                    .buttonStyle(PlinkButtonStyle())
                    .focusEffectDisabled()
                    .accessibilityIdentifier("settings.rating.tv")

                    TvSettingsToggleRow(
                        title: plinxText("settings.safety.excludeUnrated.title"),
                        icon: "nosign",
                        isOn: $excludeUnrated
                    )
                }

                TvSettingsSection(
                    title: plinxText("settings.safety.audio.section"),
                    footer: plinxText("settings.safety.maxVolume.description")
                ) {
                    TvVolumeSettingsRow(
                        value: settingsManager.playback.maxVolumePercent,
                        onDecrease: {
                            settingsManager.setMaxVolumePercent(
                                max(settingsManager.playback.maxVolumePercent - 5, 0)
                            )
                        },
                        onIncrease: {
                            settingsManager.setMaxVolumePercent(
                                min(settingsManager.playback.maxVolumePercent + 5, 100)
                            )
                        }
                    )
                }

                TvSettingsSection(
                    title: Text(verbatim: PlinxSettingsCopy.playerSection),
                    footer: Text(verbatim: PlinxSettingsCopy.playerFooter)
                ) {
                    tvNavigationLink(
                        title: Text("settings.playback.title"),
                        icon: "play.rectangle.fill",
                        destination: PlinxPlaybackSettingsView()
                    )
                    .accessibilityIdentifier("settings.playback")
                    tvNavigationLink(
                        title: Text("settings.playback.audio.title"),
                        icon: "speaker.wave.3.fill",
                        destination: PlinxAudioSettingsView()
                    )
                    .accessibilityIdentifier("settings.audio")
                    tvNavigationLink(
                        title: Text("settings.playback.subtitles.title"),
                        icon: "captions.bubble.fill",
                        destination: PlinxSubtitleSettingsView()
                    )
                    .accessibilityIdentifier("settings.subtitles")
                }

                TvSettingsSection(title: plinxText("settings.parentalPIN.title")) {
                    tvNavigationLink(
                        title: plinxText("settings.parentalPIN.title"),
                        icon: "key.fill",
                        destination: SetPinView()
                    )
                    .accessibilityIdentifier("settings.parentalPIN")
                }

                TvSettingsSection(
                    title: Text(verbatim: PlinxSettingsCopy.accountsSection),
                    footer: DemoFixtureBootstrap.isActive
                        ? plinxText("settings.demo.profile")
                        : Text(verbatim: PlinxSettingsCopy.accountsFooter)
                ) {
                    tvNavigationLink(
                        title: Text("settings.accounts.title"),
                        icon: "server.rack",
                        destination: PlinxAccountsSettingsView()
                    )
                    .accessibilityIdentifier("settings.accounts")

                    Button {
                        isPresentingProfileSwitcher = true
                    } label: {
                        TvSettingsRow(
                            title: plinxText("settings.profile.switch"),
                            icon: "person.2.fill",
                            showsChevron: true
                        )
                    }
                    .buttonStyle(PlinkButtonStyle())
                    .focusEffectDisabled()
                    .accessibilityIdentifier("settings.profile.switch")
                }
                .disabled(DemoFixtureBootstrap.isActive)

                TvSettingsSection(
                    title: plinxText("settings.about.title"),
                    footer: plinxText("settings.about.description")
                ) {
                    tvExternalLink(
                        title: plinxText("settings.about.strimr"),
                        icon: "chevron.left.forwardslash.chevron.right",
                        url: OpenSourceLicense.strimr.url
                    )
                    tvExternalLink(
                        title: plinxText("settings.about.plinx"),
                        icon: "chevron.left.forwardslash.chevron.right",
                        url: PlinxSettingsLinks.plinxSource
                    )
                    tvNavigationLink(
                        title: Text("settings.licenses.title"),
                        icon: "doc.text.fill",
                        destination: PlinxLicensesSettingsView()
                    )
                    .accessibilityIdentifier("settings.licenses")
                    tvExternalLink(
                        title: plinxText("settings.about.privacy"),
                        icon: "hand.raised.fill",
                        url: PlinxSettingsLinks.privacyPolicy
                    )
                    tvExternalLink(
                        title: plinxText("settings.about.support"),
                        icon: "questionmark.circle.fill",
                        url: PlinxSettingsLinks.support
                    )
                }

                TvSettingsSection(title: plinxText("common.actions.logOut")) {
                    Button(role: .destructive) {
                        isConfirmingSignOut = true
                    } label: {
                        TvSettingsRow(
                            title: plinxText("common.actions.logOut"),
                            icon: "rectangle.portrait.and.arrow.right",
                            roleColor: .red
                        )
                    }
                    .buttonStyle(PlinkButtonStyle())
                    .focusEffectDisabled()
                    .disabled(isSigningOut)
                    .accessibilityIdentifier("settings.logOut")
                }
            }
            .padding(.horizontal, 42)
            .padding(.top, 10)
            .padding(.bottom, 50)
        }
        .background(Color.appBackground)
        .plinxSettingsChrome(handlesExit: false)
        .onChange(of: contentFocusRequest) { _, _ in
            contentFocusGeneration &+= 1
            let generation = contentFocusGeneration
            isFirstSettingFocused = false
            Task { @MainActor in
                await Task.yield()
                guard generation == contentFocusGeneration else { return }
                isFirstSettingFocused = true
            }
        }
        .onAppear {
            isFirstSettingFocused = true
        }
    }

    private func tvNavigationLink<Destination: View>(
        title: Text,
        icon: String,
        destination: Destination
    ) -> some View {
        NavigationLink(destination: destination) {
            TvSettingsRow(title: title, icon: icon, showsChevron: true)
        }
        .buttonStyle(PlinkButtonStyle())
        .focusEffectDisabled()
    }

    private func tvExternalLink(
        title: Text,
        icon: String,
        url: URL
    ) -> some View {
        Link(destination: url) {
            TvSettingsRow(title: title, icon: icon, showsChevron: true)
        }
        .buttonStyle(PlinkButtonStyle())
        .focusEffectDisabled()
    }
    #endif
}

// MARK: - Copy and links

/// Settings copy added with the multi-account port (Plinx strings table).
enum PlinxSettingsCopy {
    static var accountsSection: String {
        String(
            localized: "settings.accounts.plinx.section",
            defaultValue: "Accounts and Profiles",
            table: "Plinx"
        )
    }

    static var accountsFooter: String {
        String(
            localized: "settings.accounts.plinx.footer",
            defaultValue: "Add a Plex account or a Jellyfin server and choose which servers this profile uses. Every server follows the same content ratings.",
            table: "Plinx"
        )
    }

    static var playerSection: String {
        String(localized: "settings.player.plinx.section", defaultValue: "Player", table: "Plinx")
    }

    static var playerFooter: String {
        String(
            localized: "settings.player.plinx.footer",
            defaultValue: "Videos always play in Plinx, at normal speed.",
            table: "Plinx"
        )
    }

    static var bedtimeSection: String {
        String(
            localized: "settings.playback.plinx.bedtime.section",
            defaultValue: "Bedtime and Autoplay",
            table: "Plinx"
        )
    }

    static var bedtimeFooter: String {
        String(
            localized: "settings.playback.plinx.bedtime.footer",
            defaultValue: "The sleep timer starts with every video and pauses playback when it runs out. Set Play next episode to Off to stop after each episode.",
            table: "Plinx"
        )
    }
}

/// Legal and support destinations, shown only inside parent-gated Settings.
enum PlinxSettingsLinks {
    static let plinxSource = URL(string: "https://github.com/bballdavis/Plinx")!
    static let privacyPolicy = URL(string: "https://bballdavis.github.io/Plinx/docs/user/privacy-policy")!
    static let support = URL(string: "https://github.com/bballdavis/Plinx/issues")!
}

// MARK: - Apple TV rows

#if os(tvOS)
/// A Plinx-table string for the Apple TV rows below.
private func plinxText(_ key: LocalizedStringKey) -> Text {
    Text(key, tableName: "Plinx")
}

private struct TvSettingsSection<Content: View>: View {
    let title: Text
    var footer: Text?
    @ViewBuilder let content: () -> Content

    init(
        title: Text,
        footer: Text? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.footer = footer
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            title
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.92))
                .padding(.leading, 18)

            VStack(spacing: 12) {
                content()
            }

            if let footer {
                footer
                    .font(.system(size: 22))
                    .foregroundStyle(.white.opacity(0.64))
                    .padding(.horizontal, 18)
            }
        }
    }
}

private struct TvSettingsRow: View {
    let title: Text
    let icon: String
    var trailingValue: String?
    var showsChevron = false
    var roleColor: Color = .white

    @Environment(\.isFocused) private var isFocused

    var body: some View {
        HStack(spacing: 20) {
            Image(systemName: icon)
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(isFocused ? .white : roleColor)
                .frame(width: 42)

            title
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(.white)

            Spacer(minLength: 20)

            if let trailingValue {
                Text(trailingValue)
                    .font(.system(size: 26, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.78))
            }

            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
        .padding(.horizontal, 22)
        .frame(minHeight: 78)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white.opacity(0.08))
        )
        .plinxFocusSurface(
            isSelected: false,
            isFocused: isFocused,
            style: .tvSettings(cornerRadius: 18)
        )
    }
}

private struct TvSettingsToggleRow: View {
    let title: Text
    let icon: String
    @Binding var isOn: Bool

    var body: some View {
        let localizedValue = String(
            localized: isOn ? "common.status.on" : "common.status.off",
            table: "Plinx"
        )

        Button {
            isOn.toggle()
        } label: {
            TvSettingsRow(
                title: title,
                icon: icon,
                trailingValue: localizedValue
            )
        }
        .buttonStyle(PlinkButtonStyle())
        .focusEffectDisabled()
        .accessibilityValue(localizedValue)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

private struct TvVolumeSettingsRow: View {
    let value: Int
    let onDecrease: () -> Void
    let onIncrease: () -> Void

    var body: some View {
        HStack(spacing: 22) {
            TvSettingsRow(
                title: plinxText("settings.safety.maxVolume.title"),
                icon: "speaker.wave.2.fill",
                trailingValue: "\(value)%"
            )

            Button(action: onDecrease) {
                Image(systemName: "minus")
                    .font(.system(size: 28, weight: .bold))
                    .frame(width: 72, height: 64)
            }
            .buttonStyle(TvSettingsAdjustmentButtonStyle())
            .focusEffectDisabled()
            .accessibilityLabel(Text("settings.safety.maxVolume.decrease", tableName: "Plinx"))

            Button(action: onIncrease) {
                Image(systemName: "plus")
                    .font(.system(size: 28, weight: .bold))
                    .frame(width: 72, height: 64)
            }
            .buttonStyle(TvSettingsAdjustmentButtonStyle())
            .focusEffectDisabled()
            .accessibilityLabel(Text("settings.safety.maxVolume.increase", tableName: "Plinx"))
        }
        .padding(.trailing, 14)
    }
}

private struct TvSettingsAdjustmentButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        TvSettingsAdjustmentButtonBody(configuration: configuration)
    }
}

private struct TvSettingsAdjustmentButtonBody: View {
    let configuration: TvSettingsAdjustmentButtonStyle.Configuration
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        configuration.label
            .foregroundStyle(.white)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.white.opacity(0.08))
            )
            .plinxFocusSurface(
                isSelected: false,
                isFocused: isFocused,
                style: .tvSettings(cornerRadius: 18)
            )
    }
}

private struct TvRatingChooser: View {
    let title: Text
    let ratings: [String]
    @Binding var selection: String
    @FocusState private var focusedRating: String?

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                title
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, 12)

                ForEach(ratings, id: \.self) { rating in
                    Button {
                        selection = rating
                    } label: {
                        TvRatingChoiceRow(rating: rating, isSelected: selection == rating)
                    }
                    .buttonStyle(PlinkButtonStyle())
                    .focusEffectDisabled()
                    .focused($focusedRating, equals: rating)
                    .accessibilityIdentifier("settings.rating.choice.\(rating)")
                }
            }
            .padding(42)
        }
        .background(Color.appBackground.ignoresSafeArea())
        .accessibilityIdentifier("settings.rating.screen")
        .plinxSettingsChrome()
        .onAppear {
            focusedRating = ratings.contains(selection) ? selection : ratings.first
        }
    }
}

private struct TvRatingChoiceRow: View {
    let rating: String
    let isSelected: Bool

    @Environment(\.isFocused) private var isFocused

    var body: some View {
        HStack {
            Text(rating)
                .font(.system(size: 30, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
            Spacer()
            if isSelected {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(Color.accentColor)
            }
        }
        .padding(.horizontal, 24)
        .frame(minHeight: 76)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.white.opacity(0.07)))
        .plinxFocusSurface(
            isSelected: isSelected,
            isFocused: isFocused,
            style: .tvSettings(cornerRadius: 20)
        )
    }
}
#endif
