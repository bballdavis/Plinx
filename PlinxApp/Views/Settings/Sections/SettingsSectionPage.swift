import PlinxCore
import PlinxUI
import SwiftUI

/// The first page of a Settings section. Every layout renders these; only
/// the shell around them differs (`PlinxSettingsShells.swift`).
struct SettingsSectionPage: View {
    let section: SettingsSection

    var body: some View {
        switch section {
        case .kids:
            KidsContentSettingsPage()
        case .playback:
            PlaybackAudioSettingsPage()
        case .subtitles:
            PlinxSubtitleSettingsView()
        case .appearance:
            AppearanceSettingsView()
        case .downloads:
            #if os(tvOS)
            EmptyView()
            #else
            DownloadsStorageSettingsPage()
            #endif
        case .accounts:
            AccountsServersSettingsPage()
        case .requests:
            RequestsSettingsPage()
        case .manage:
            // Not listed until Manage is built (`SettingsSection.isManageAvailable`).
            EmptyView()
        case .parental:
            ParentalControlsSettingsPage()
        case .about:
            AboutSettingsPage()
        }
    }
}

extension PlinxSettingsPage {
    /// The first page of `section`, titled and identified by the section.
    init(section: SettingsSection, @ViewBuilder content: () -> Content) {
        self.init(Text(section.title), identifier: section.pageIdentifier, content: content)
    }
}

// MARK: - 1. Kids and content

struct KidsContentSettingsPage: View {
    @AppStorage(PlinxSafetyPreferences.maxMovieRatingKey)
    private var maxMovieRatingRaw = PlinxSafetyPreferences.defaultMovieRating.rawValue
    @AppStorage(PlinxSafetyPreferences.maxTVRatingKey)
    private var maxTVRatingRaw = PlinxSafetyPreferences.defaultTVRating.rawValue
    @AppStorage(PlinxSafetyPreferences.excludeUnratedKey) private var excludeUnrated = true
    @AppStorage(PlinxNavigationPreference.showSearchInMainNavigationStorageKey)
    private var showSearchInMainNavigation = PlinxNavigationPreference.defaultShowSearchInMainNavigation

    var body: some View {
        PlinxSettingsPage(section: .kids) {
            Section {
                PlinxSettingsChoice(
                    Text("settings.safety.movie.rating.title", tableName: "Plinx"),
                    systemImage: "film.fill",
                    selection: $maxMovieRatingRaw,
                    options: PlinxRating.movieRatings.map(\.rawValue)
                ) { rating in
                    Text(verbatim: rating)
                }
                .accessibilityIdentifier("settings.rating.movie")

                PlinxSettingsChoice(
                    Text("settings.safety.tv.rating.title", tableName: "Plinx"),
                    systemImage: "tv.fill",
                    selection: $maxTVRatingRaw,
                    options: PlinxRating.tvRatings.map(\.rawValue)
                ) { rating in
                    Text(verbatim: rating)
                }
                .accessibilityIdentifier("settings.rating.tv")

                PlinxSettingsToggle(
                    Text("settings.safety.excludeUnrated.title", tableName: "Plinx"),
                    systemImage: "nosign",
                    isOn: $excludeUnrated
                )
                .accessibilityIdentifier("settings.rating.excludeUnrated")
            } header: {
                Text("settings.safety.title", tableName: "Plinx")
            } footer: {
                Text("settings.safety.excludeUnrated.description", tableName: "Plinx")
            }

            Section {
                PlinxSettingsLink(
                    Text("settings.libraries.title", tableName: "Plinx"),
                    systemImage: "square.grid.2x2.fill",
                    identifier: "settings.libraries"
                ) {
                    VisibleLibrariesView()
                }
                PlinxSettingsLink(
                    Text("settings.libraryViews.title", tableName: "Plinx"),
                    systemImage: "rectangle.3.group.fill",
                    identifier: "settings.libraryViews"
                ) {
                    LibraryViewsSettingsView()
                }
            } header: {
                Text("settings.kids.libraries.section", tableName: "Plinx")
            }

            Section {
                PlinxSettingsLink(
                    Text("settings.homescreen.title", tableName: "Plinx"),
                    systemImage: "house.fill",
                    identifier: "settings.home"
                ) {
                    HomeScreenSettingsView()
                }
            } header: {
                Text("settings.kids.home.section", tableName: "Plinx")
            }

            Section {
                PlinxSettingsToggle(
                    Text("settings.navigation.showSearchInMainNavigation", tableName: "Plinx"),
                    systemImage: "magnifyingglass",
                    isOn: $showSearchInMainNavigation
                )
                .accessibilityIdentifier("settings.navigation.showSearch")
            } header: {
                Text("settings.kids.navigation.section", tableName: "Plinx")
            }
        }
    }
}

// MARK: - 2. Playback and audio

struct PlaybackAudioSettingsPage: View {
    @Environment(SettingsManager.self) private var settingsManager

    var body: some View {
        PlinxSettingsPage(section: .playback) {
            Section {
                PlinxMaximumVolumeRow()
            } header: {
                Text("settings.playback.limits.section", tableName: "Plinx")
            } footer: {
                Text("settings.safety.maxVolume.description", tableName: "Plinx")
            }

            Section {
                PlinxSettingsLink(
                    Text("settings.playback.title"),
                    systemImage: "play.rectangle.fill",
                    identifier: "settings.playback"
                ) {
                    PlinxPlaybackSettingsView()
                }
                PlinxSettingsLink(
                    Text("settings.playback.audio.title"),
                    systemImage: "speaker.wave.3.fill",
                    identifier: "settings.audio"
                ) {
                    PlinxAudioSettingsView()
                }
            } footer: {
                Text(verbatim: PlinxSettingsCopy.playerFooter)
            }
        }
    }
}

/// The volume cap: a slider on iPhone and iPad, minus and plus on Apple TV.
struct PlinxMaximumVolumeRow: View {
    @Environment(SettingsManager.self) private var settingsManager

    private static let step = 5

    private var percent: Int {
        settingsManager.playback.maxVolumePercent
    }

    private var sliderBinding: Binding<Double> {
        Binding(
            get: { Double(percent) },
            set: { settingsManager.setMaxVolumePercent(Int($0.rounded())) }
        )
    }

    var body: some View {
        #if os(tvOS)
        HStack(spacing: PlinxSettingsMetrics.rowSpacing) {
            PlinxSettingsRowLabel(
                Text("settings.safety.maxVolume.title", tableName: "Plinx"),
                systemImage: "speaker.wave.2.fill",
                value: Text(verbatim: "\(percent)%")
            )
            Button {
                settingsManager.setMaxVolumePercent(max(percent - Self.step, 0))
            } label: {
                Image(systemName: "minus")
            }
            .plinxSettingsListButton()
            .fixedSize()
            .accessibilityLabel(Text("settings.safety.maxVolume.decrease", tableName: "Plinx"))
            .accessibilityIdentifier("settings.maxVolume.decrease")

            Button {
                settingsManager.setMaxVolumePercent(min(percent + Self.step, 100))
            } label: {
                Image(systemName: "plus")
            }
            .plinxSettingsListButton()
            .fixedSize()
            .accessibilityLabel(Text("settings.safety.maxVolume.increase", tableName: "Plinx"))
            .accessibilityIdentifier("settings.maxVolume.increase")
        }
        #else
        VStack(alignment: .leading, spacing: PlinxSettingsMetrics.rowSpacing) {
            PlinxSettingsRowLabel(
                Text("settings.safety.maxVolume.title", tableName: "Plinx"),
                systemImage: "speaker.wave.2.fill",
                value: Text(verbatim: "\(percent)%").monospacedDigit()
            )
            Slider(value: sliderBinding, in: 0 ... 100, step: Double(Self.step))
                .accessibilityLabel(Text("settings.safety.maxVolume.title", tableName: "Plinx"))
                .accessibilityIdentifier("settings.maxVolume")
        }
        .padding(.vertical, 4)
        #endif
    }
}

// MARK: - 5. Downloads and storage

#if !os(tvOS)
struct DownloadsStorageSettingsPage: View {
    @Environment(SettingsManager.self) private var settingsManager

    var body: some View {
        PlinxSettingsPage(section: .downloads) {
            Section {
                PlinxSettingsToggle(
                    Text("settings.downloads.wifiOnly", tableName: "Plinx"),
                    isOn: Binding(
                        get: { settingsManager.downloads.wifiOnly },
                        set: { settingsManager.setDownloadWiFiOnly($0) }
                    )
                )
                .accessibilityIdentifier("settings.downloads.wifiOnly")

                PlinxSettingsChoice(
                    Text("settings.downloads.quality", tableName: "Plinx"),
                    selection: Binding(
                        get: { settingsManager.downloads.qualityPreset },
                        set: { settingsManager.setDownloadQualityPreset($0) }
                    ),
                    options: TranscodeQualityPreset.displayOrder
                ) { preset in
                    Text(verbatim: preset.title)
                }
                .accessibilityIdentifier("settings.downloads.quality")
            } header: {
                Text("settings.downloads.title", tableName: "Plinx")
            } footer: {
                Text("settings.downloads.quality.description", tableName: "Plinx")
            }

            Section {
                PlinxSettingsLink(
                    Text("settings.storage.title"),
                    systemImage: "internaldrive.fill",
                    identifier: "settings.storage"
                ) {
                    SettingsStorageView()
                        .navigationBarTitleDisplayMode(.large)
                        .background(Color.appBackground.ignoresSafeArea())
                        .plinxSettingsChrome()
                }
            }
        }
    }
}
#endif

// MARK: - 6. Accounts and servers

struct AccountsServersSettingsPage: View {
    @Environment(SessionManager.self) private var sessionManager
    @Environment(ParentalAccessCoordinator.self) private var parentalAccessCoordinator
    #if !os(tvOS)
    @Environment(DownloadManager.self) private var downloadManager
    #endif

    @State private var isPresentingProfileSwitcher = false
    @State private var isConfirmingSignOut = false
    @State private var isSigningOut = false

    var body: some View {
        PlinxSettingsPage(section: .accounts) {
            Section {
                PlinxSettingsLink(
                    Text("settings.accounts.title"),
                    systemImage: "server.rack",
                    identifier: "settings.accounts"
                ) {
                    PlinxAccountsSettingsView()
                }

                Button {
                    isPresentingProfileSwitcher = true
                } label: {
                    PlinxSettingsRowLabel(
                        Text("settings.profile.switch", tableName: "Plinx"),
                        systemImage: "person.2.fill"
                    )
                }
                #if os(tvOS)
                .plinxSettingsListButton()
                #endif
                .accessibilityIdentifier("settings.profile.switch")
            } footer: {
                if DemoFixtureBootstrap.isActive {
                    Text("settings.demo.profile", tableName: "Plinx")
                } else {
                    Text(verbatim: PlinxSettingsCopy.accountsFooter)
                }
            }
            .disabled(DemoFixtureBootstrap.isActive)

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
                }
                #if os(tvOS)
                .plinxSettingsListButton()
                #endif
                .disabled(isSigningOut)
                .accessibilityIdentifier("settings.logOut")
            }
        }
        .disabled(isSigningOut)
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

// MARK: - 7. Requests

struct RequestsSettingsPage: View {
    private var youtarrConfigurationStore: YoutarrConfigurationStore {
        DemoFixtureBootstrap.isActive ? DemoPreferences.youtarrStore : YoutarrConfigurationStore()
    }

    var body: some View {
        PlinxSettingsPage(section: .requests) {
            Section {
                PlinxSettingsLink(
                    Text("youtarr.settings.title", tableName: "Plinx"),
                    systemImage: "sparkles.tv",
                    identifier: "settings.youtarr"
                ) {
                    YoutarrSettingsView(configurationStore: youtarrConfigurationStore)
                }
            } footer: {
                Text("settings.requests.youtarr.footer", tableName: "Plinx")
            }
        }
    }
}

// MARK: - 9. Parental controls

struct ParentalControlsSettingsPage: View {
    #if !os(tvOS)
    @AppStorage("plinx.babyLockEnabled") private var babyLockEnabled = false
    #endif

    var body: some View {
        PlinxSettingsPage(section: .parental) {
            Section {
                PlinxSettingsLink(
                    Text("settings.parentalPIN.title", tableName: "Plinx"),
                    systemImage: "key.fill",
                    identifier: "settings.parentalPIN"
                ) {
                    SetPinView()
                }
            } footer: {
                Text("settings.parental.pin.footer", tableName: "Plinx")
            }

            #if !os(tvOS)
            Section {
                PlinxSettingsToggle(
                    Text("settings.safety.touchlock.title", tableName: "Plinx"),
                    systemImage: "lock.fill",
                    isOn: $babyLockEnabled
                )
                .accessibilityIdentifier("settings.touchLock")
            } header: {
                Text("settings.safety.touchlock.section", tableName: "Plinx")
            } footer: {
                Text("settings.safety.touchlock.description", tableName: "Plinx")
            }
            #endif
        }
    }
}

// MARK: - 10. About and legal

struct AboutSettingsPage: View {
    var body: some View {
        PlinxSettingsPage(section: .about) {
            Section {
                PlinxSettingsLink(
                    Text("settings.licenses.title"),
                    systemImage: "doc.text.fill",
                    identifier: "settings.licenses"
                ) {
                    PlinxLicensesSettingsView()
                }
                externalLink("settings.about.plinx", systemImage: "chevron.left.forwardslash.chevron.right", url: PlinxSettingsLinks.plinxSource)
                externalLink("settings.about.strimr", systemImage: "chevron.left.forwardslash.chevron.right", url: OpenSourceLicense.strimr.url)
                externalLink("settings.about.privacy", systemImage: "hand.raised.fill", url: PlinxSettingsLinks.privacyPolicy)
                externalLink("settings.about.support", systemImage: "questionmark.circle.fill", url: PlinxSettingsLinks.support)
            } header: {
                Text("settings.about.title", tableName: "Plinx")
            } footer: {
                Text("settings.about.description", tableName: "Plinx")
            }
        }
    }

    private func externalLink(_ key: LocalizedStringKey, systemImage: String, url: URL) -> some View {
        Link(destination: url) {
            PlinxSettingsRowLabel(Text(key, tableName: "Plinx"), systemImage: systemImage)
        }
        .foregroundStyle(.textPrimary)
    }
}
