import PlinxCore
import PlinxUI
import SwiftUI

/// The first page of a Settings section. Every layout renders these; only
/// the shell around them differs (`PlinxSettingsShells.swift`, and the Apple TV
/// split in Platform/tvOS/Settings).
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
            AccountsSettingsView()
        case .requests:
            RequestsSettingsPage()
        case .manage:
            ParentManageView()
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
    @Environment(SettingsManager.self) private var settingsManager
    @Environment(LibraryStore.self) private var libraryStore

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
                    options: PlinxRating.movieRatings.map(\.rawValue),
                    identifier: "settings.rating.movie",
                    optionIdentifier: { "settings.rating.choice.\($0)" },
                    pageIdentifier: "settings.rating.screen"
                ) { rating in
                    Text(verbatim: rating)
                }

                PlinxSettingsChoice(
                    Text("settings.safety.tv.rating.title", tableName: "Plinx"),
                    systemImage: "tv.fill",
                    selection: $maxTVRatingRaw,
                    options: PlinxRating.tvRatings.map(\.rawValue),
                    identifier: "settings.rating.tv",
                    optionIdentifier: { "settings.rating.choice.\($0)" },
                    pageIdentifier: "settings.rating.screen"
                ) { rating in
                    Text(verbatim: rating)
                }

                PlinxSettingsToggle(
                    Text("settings.safety.excludeUnrated.title", tableName: "Plinx"),
                    systemImage: "nosign",
                    isOn: $excludeUnrated,
                    identifier: "settings.rating.excludeUnrated"
                )
            } header: {
                Text("settings.kids.ratings.section", tableName: "Plinx")
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text("settings.kids.ratings.footer", tableName: "Plinx")
                    Text("settings.safety.excludeUnrated.description", tableName: "Plinx")
                    Text(.everyProfile)
                }
            }

            Section {
                PlinxSettingsLink(
                    Text("settings.kids.libraries.section", tableName: "Plinx"),
                    systemImage: "square.grid.2x2.fill",
                    value: LibrariesSettingsSummary(settingsManager: settingsManager, libraryStore: libraryStore).text,
                    identifier: "settings.libraries"
                ) {
                    LibrariesSettingsView()
                }
            } header: {
                Text("settings.kids.libraries.section", tableName: "Plinx")
            } footer: {
                Text("settings.libraries.description", tableName: "Plinx")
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

            // The Apple TV shell always shows Search (`RootTabView.visibleTabs`), so the choice exists only on iPhone
            // and iPad.
            #if !os(tvOS)
            Section {
                PlinxSettingsToggle(
                    Text("settings.navigation.showSearchInMainNavigation", tableName: "Plinx"),
                    systemImage: "magnifyingglass",
                    isOn: $showSearchInMainNavigation,
                    identifier: "settings.navigation.showSearch"
                )
            } header: {
                Text("settings.kids.navigation.section", tableName: "Plinx")
            } footer: {
                Text(.everyProfile)
            }
            #endif
        }
    }
}

// MARK: - 2. Playback and audio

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
            .buttonStyle(PlinxSettingsActionButtonStyle())
            .focusEffectDisabled()
            .disabled(percent <= 0)
            .accessibilityLabel(Text("settings.safety.maxVolume.decrease", tableName: "Plinx"))
            .accessibilityIdentifier("settings.maxVolume.decrease")
            .plinxSettingsFocus("settings.maxVolume.decrease", isDefault: true)

            Button {
                settingsManager.setMaxVolumePercent(min(percent + Self.step, 100))
            } label: {
                Image(systemName: "plus")
            }
            .buttonStyle(PlinxSettingsActionButtonStyle())
            .focusEffectDisabled()
            .disabled(percent >= 100)
            .accessibilityLabel(Text("settings.safety.maxVolume.increase", tableName: "Plinx"))
            .accessibilityIdentifier("settings.maxVolume.increase")
            .plinxSettingsFocus("settings.maxVolume.increase", exitsLeft: false)
        }
        // Minus and plus take the focus; the row stands on the plate of the rows around it.
        .plinxSettingsControlRow()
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
    @Environment(DownloadManager.self) private var downloadManager
    @Environment(OfflineCoordinator.self) private var offlineCoordinator
    @State private var sizes = OfflineStorageSizes()
    @State private var isConfirmingCacheClear = false
    @State private var isConfirmingOtherDownloadsDeletion = false

    var body: some View {
        PlinxSettingsPage(section: .downloads) {
            Section {
                PlinxSettingsToggle(
                    Text("settings.downloads.wifiOnly", tableName: "Plinx"),
                    systemImage: "wifi",
                    isOn: Binding(
                        get: { settingsManager.downloads.wifiOnly },
                        set: { settingsManager.setDownloadWiFiOnly($0) }
                    ),
                    description: Text("settings.downloads.wifiOnly.footer", tableName: "Plinx"),
                    identifier: "settings.downloads.wifiOnly"
                )

                PlinxSettingsChoice(
                    Text("settings.downloads.quality", tableName: "Plinx"),
                    systemImage: "dial.medium.fill",
                    selection: Binding(
                        get: { settingsManager.downloads.qualityPreset },
                        set: { settingsManager.setDownloadQualityPreset($0) }
                    ),
                    options: TranscodeQualityPreset.displayOrder,
                    identifier: "settings.downloads.quality"
                ) { preset in
                    Text(verbatim: preset.title)
                }
            } header: {
                Text("settings.downloads.title", tableName: "Plinx")
            } footer: {
                Text("settings.downloads.quality.description", tableName: "Plinx")
            }

            Section {
                LabeledContent(
                    "settings.storage.downloads",
                    value: formatted(downloadManager.storageSummary.downloadsBytes)
                )
                LabeledContent("settings.storage.pinned", value: formatted(sizes.pinnedBytes))
                LabeledContent("settings.storage.cache", value: formatted(sizes.cacheBytes))

                PlinxSettingsChoice(
                    Text("settings.storage.cacheLimit"),
                    selection: Binding(
                        get: { settingsManager.downloads.offlineCacheLimitMB },
                        set: { settingsManager.setOfflineCacheLimit(megabytes: $0) }
                    ),
                    options: OfflineCacheLimit.allCases.map(\.rawValue)
                ) { megabytes in
                    Text(verbatim: OfflineCacheLimit(rawValue: megabytes)?.title ?? "")
                }

                Button("settings.storage.clearCache", role: .destructive) {
                    isConfirmingCacheClear = true
                }
                .accessibilityIdentifier("settings.storage.clearCache")
            } header: {
                Text("settings.storage.title")
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text("settings.storage.pinned.footer")
                    Text("settings.storage.cache.footer")
                }
            }

            if !otherDownloads.isEmpty {
                Section {
                    LabeledContent(
                        "offline.downloads.others",
                        value: "\(otherDownloads.count) • \(formatted(otherDownloadsBytes))"
                    )
                    Button("settings.storage.deleteOtherDownloads", role: .destructive) {
                        isConfirmingOtherDownloadsDeletion = true
                    }
                } footer: {
                    Text("offline.downloads.others.footer")
                }
            }

            Section {
                PlinxSettingsLink(
                    Text("settings.downloads.manage"),
                    systemImage: "square.and.pencil",
                    identifier: "settings.downloads.manage"
                ) {
                    PlinxDownloadsManageView(isInSettings: true)
                }
            } footer: {
                Text(.everyProfile)
            }
        }
        .task { refreshSizes() }
        .confirmationDialog(
            "settings.storage.clearCache",
            isPresented: $isConfirmingCacheClear,
            titleVisibility: .visible
        ) {
            Button("settings.storage.clearCache", role: .destructive) {
                offlineCoordinator.clearCache()
                refreshSizes()
            }
            Button("common.actions.cancel", role: .cancel) {}
        } message: {
            Text("settings.storage.clearCache.message")
        }
        .confirmationDialog(
            "settings.storage.deleteOtherDownloads",
            isPresented: $isConfirmingOtherDownloadsDeletion,
            titleVisibility: .visible
        ) {
            Button("common.actions.delete", role: .destructive) {
                Task {
                    await downloadManager.deleteOtherDownloads()
                    refreshSizes()
                }
            }
            Button("common.actions.cancel", role: .cancel) {}
        }
    }

    /// Downloads of other profiles or accounts; only meaningful while someone is signed in.
    private var otherDownloads: [DownloadItem] {
        downloadManager.activeOwnerIDs.isEmpty ? [] : downloadManager.otherItems
    }

    private var otherDownloadsBytes: Int64 {
        otherDownloads.reduce(0) { $0 + ($1.metadata.fileSize ?? $1.totalBytes) }
    }

    private func refreshSizes() {
        sizes = offlineCoordinator.storageSizes()
    }

    private func formatted(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
#endif

// MARK: - 7. Requests

/// The services a family uses to ask for new things to watch.
enum RequestsSettingsGroup: CaseIterable, Equatable {
    case youtarr
    case seerr

    /// Seerr is listed where its kid flow can run (`PlinxFeatureFlags.seerrParentSettings`): Debug builds, and
    /// Release once Seerr ships there (decision 10A). The sample library never lists it, since its settings would be
    /// the family's.
    static var isSeerrListed: Bool {
        PlinxFeatureFlags.seerrParentSettings && !DemoFixtureBootstrap.isActive
    }

    static func visible(seerrListed: Bool = isSeerrListed) -> [RequestsSettingsGroup] {
        seerrListed ? allCases : [.youtarr]
    }
}

struct RequestsSettingsPage: View {
    private var youtarrConfigurationStore: YoutarrConfigurationStore {
        DemoFixtureBootstrap.isActive ? DemoPreferences.youtarrStore : YoutarrConfigurationStore()
    }

    var body: some View {
        PlinxSettingsPage(section: .requests) {
            ForEach(RequestsSettingsGroup.visible(), id: \.self) { group in
                switch group {
                case .youtarr:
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
                case .seerr:
                    SeerrRequestsSettingsSection()
                }
            }
        }
    }
}

// MARK: - 9. Parental controls

struct ParentalControlsSettingsPage: View {
    @Environment(ParentalAccessCoordinator.self) private var parentalAccessCoordinator
    #if !os(tvOS)
    @AppStorage("plinx.babyLockEnabled") private var babyLockEnabled = false
    #endif

    var body: some View {
        PlinxSettingsPage(section: .parental) {
            Section {
                PlinxSettingsLink(
                    Text("settings.parentalPIN.title", tableName: "Plinx"),
                    systemImage: "key.fill",
                    value: Text(
                        parentalAccessCoordinator.hasPIN ? "common.status.on" : "common.status.off",
                        tableName: "Plinx"
                    ),
                    identifier: "settings.parentalPIN"
                ) {
                    SetPinView()
                }
            } header: {
                Text("settings.parental.pin.section", tableName: "Plinx")
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text("settings.parental.pin.footer", tableName: "Plinx")
                    Text(.device)
                }
            }

            #if !os(tvOS)
            Section {
                PlinxSettingsToggle(
                    Text("settings.safety.touchlock.title", tableName: "Plinx"),
                    systemImage: "lock.fill",
                    isOn: $babyLockEnabled,
                    identifier: "settings.touchLock"
                )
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
                LabeledContent {
                    Text(verbatim: PlinxAppVersion.current.displayText)
                } label: {
                    PlinxSettingsRowLabel(Text("settings.about.version", tableName: "Plinx"), systemImage: "info.circle")
                }
                .accessibilityIdentifier("settings.about.version")
            }

            Section {
                PlinxSettingsLink(
                    Text("settings.licenses.title"),
                    systemImage: "doc.text.fill",
                    identifier: "settings.licenses"
                ) {
                    PlinxLicensesSettingsView()
                }
                PlinxSettingsAddressRow(
                    Text("settings.about.plinx", tableName: "Plinx"),
                    systemImage: "chevron.left.forwardslash.chevron.right",
                    url: PlinxSettingsLinks.plinxSource,
                    identifier: "settings.about.plinx"
                )
                PlinxSettingsAddressRow(
                    Text("settings.about.strimr", tableName: "Plinx"),
                    systemImage: "chevron.left.forwardslash.chevron.right",
                    url: OpenSourceLicense.strimr.url,
                    identifier: "settings.about.strimr"
                )
                PlinxSettingsLink(
                    Text("settings.about.sampleCredits", tableName: "Plinx"),
                    systemImage: "photo.on.rectangle.angled",
                    identifier: "settings.about.sampleCredits"
                ) {
                    PlinxLicenseDetailView(license: .sampleArtwork)
                }
                PlinxSettingsAddressRow(
                    Text("settings.about.privacy", tableName: "Plinx"),
                    systemImage: "hand.raised.fill",
                    url: PlinxSettingsLinks.privacyPolicy,
                    identifier: "settings.about.privacy"
                )
                PlinxSettingsAddressRow(
                    Text("settings.about.support", tableName: "Plinx"),
                    systemImage: "questionmark.circle.fill",
                    url: PlinxSettingsLinks.support,
                    identifier: "settings.about.support"
                )
            } header: {
                Text("settings.about.title", tableName: "Plinx")
            } footer: {
                Text("settings.about.description", tableName: "Plinx")
            }
        }
    }
}

/// A source, privacy or support address. iPhone and iPad open it; Apple TV has
/// no browser, so it shows the address as text instead of a link that does
/// nothing. Only ever shown inside parent-gated Settings.
struct PlinxSettingsAddressRow: View {
    private let title: Text
    private let systemImage: String
    private let url: URL
    private let identifier: String

    init(_ title: Text, systemImage: String, url: URL, identifier: String) {
        self.title = title
        self.systemImage = systemImage
        self.url = url
        self.identifier = identifier
    }

    var body: some View {
        #if os(tvOS)
        VStack(alignment: .leading, spacing: 6) {
            PlinxSettingsRowLabel(title, systemImage: systemImage)
            Text(verbatim: PlinxSettingsAddressRow.displayAddress(url))
                .font(.facts)
                .foregroundStyle(.textSecondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
        #else
        Link(destination: url) {
            PlinxSettingsRowLabel(title, systemImage: systemImage)
        }
        .foregroundStyle(.textPrimary)
        .accessibilityIdentifier(identifier)
        #endif
    }

    /// The address without its scheme, as a parent would type it.
    static func displayAddress(_ url: URL) -> String {
        var text = url.absoluteString
        for scheme in ["https://", "http://"] where text.hasPrefix(scheme) {
            text.removeFirst(scheme.count)
        }
        return text
    }
}

/// The app version and build, for About and legal.
struct PlinxAppVersion: Equatable {
    let version: String
    let build: String

    static var current: PlinxAppVersion {
        let info = Bundle.main.infoDictionary ?? [:]
        return PlinxAppVersion(
            version: info["CFBundleShortVersionString"] as? String ?? "—",
            build: info["CFBundleVersion"] as? String ?? "—"
        )
    }

    var displayText: String {
        "\(version) (\(build))"
    }
}
