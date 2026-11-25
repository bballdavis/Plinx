import SwiftUI
import PlinxUI

/// Parent-only configuration for Youtarr. This view is reachable only from
/// `PlinxSettingsView`, whose contents are protected by the parental gate.
struct YoutarrSettingsView: View {
    private let configurationStore: YoutarrConfigurationStore
    private let clientFactory: (YoutarrConfiguration) -> YoutarrClient

    @State private var baseURL = ""
    @State private var apiKey = ""
    @State private var hasSavedAPIKey = false
    @State private var isAdditionalHeaderEnabled = false
    @State private var additionalHeaderName = ""
    @State private var additionalHeaderValue = ""
    @State private var hasSavedAdditionalHeader = false
    @State private var isWorking = false
    @State private var statusMessage: String?
    @State private var capabilities: YoutarrCapabilities?
    @State private var connectionTask: Task<Void, Never>?
    @State private var isConfigured = false
    /// Removing the connection asks first (settings structure, destructive actions).
    @State private var isConfirmingRemoval = false
    @AppStorage(YoutarrExplorePreference.storageKey)
    private var isExploreEnabled = YoutarrExplorePreference.defaultEnabled

    init(
        configurationStore: YoutarrConfigurationStore = YoutarrConfigurationStore(),
        clientFactory: @escaping (YoutarrConfiguration) -> YoutarrClient = { YoutarrClient(configuration: $0) }
    ) {
        self.configurationStore = configurationStore
        self.clientFactory = clientFactory
    }

    var body: some View {
        PlinxSettingsPage(
            Text("youtarr.settings.title", tableName: "Plinx"),
            identifier: "settings.youtarr.screen"
        ) {
            Section {
                #if os(tvOS)
                PlinxTVTextEntry(
                    text: $baseURL,
                    placeholder: YoutarrStrings.value("youtarr.settings.baseURL"),
                    showsSurface: true
                )
                .plinxSettingsTextEntry()
                .accessibilityIdentifier("youtarr.settings.baseURL.field")
                #else
                TextField(text: $baseURL) {
                    Text("youtarr.settings.baseURL", tableName: "Plinx")
                }
                    .textInputAutocapitalization(.never)
                    .keyboardType(.URL)
                    .autocorrectionDisabled()
                #endif

                #if os(tvOS)
                PlinxTVTextEntry(
                    text: $apiKey,
                    placeholder: hasSavedAPIKey
                        ? "••••••••"
                        : YoutarrStrings.value("youtarr.settings.apiKey"),
                    isSecure: true,
                    showsSurface: true
                )
                .plinxSettingsTextEntry()
                .accessibilityIdentifier("youtarr.settings.apiKey.field")
                #else
                SecureField(
                    text: $apiKey,
                    prompt: Text(
                        hasSavedAPIKey ? "••••••••" : YoutarrStrings.value("youtarr.settings.apiKey")
                    )
                ) {
                    Text("youtarr.settings.apiKey", tableName: "Plinx")
                }
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityLabel(Text("youtarr.settings.apiKey", tableName: "Plinx"))
                #endif
            } header: {
                Text("youtarr.settings.connection", tableName: "Plinx")
            } footer: {
                Text("youtarr.settings.address.help", tableName: "Plinx")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                Toggle(isOn: $isAdditionalHeaderEnabled) {
                    Text("youtarr.settings.additionalHeader.enabled", tableName: "Plinx")
                }
                #if os(tvOS)
                .plinxSettingsSingleSurfaceRow()
                #endif

                if isAdditionalHeaderEnabled {
                    #if os(tvOS)
                    PlinxTVTextEntry(
                        text: $additionalHeaderName,
                        placeholder: YoutarrStrings.value("youtarr.settings.additionalHeader.name"),
                        showsSurface: true
                    )
                    .plinxSettingsTextEntry()
                    #else
                    TextField(text: $additionalHeaderName) {
                        Text("youtarr.settings.additionalHeader.name", tableName: "Plinx")
                    }
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    #endif

                    #if os(tvOS)
                    PlinxTVTextEntry(
                        text: $additionalHeaderValue,
                        placeholder: hasSavedAdditionalHeader
                            ? "••••••••"
                            : YoutarrStrings.value("youtarr.settings.additionalHeader.value"),
                        isSecure: true,
                        showsSurface: true
                    )
                    .plinxSettingsTextEntry()
                    #else
                    SecureField(
                        text: $additionalHeaderValue,
                        prompt: Text(
                            hasSavedAdditionalHeader
                                ? "••••••••"
                                : YoutarrStrings.value("youtarr.settings.additionalHeader.value")
                        )
                    ) {
                        Text("youtarr.settings.additionalHeader.value", tableName: "Plinx")
                    }
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .accessibilityLabel(
                            Text("youtarr.settings.additionalHeader.value", tableName: "Plinx")
                        )
                    #endif
                }
            } header: {
                Text("youtarr.settings.additionalHeader.section", tableName: "Plinx")
            } footer: {
                Text("youtarr.settings.additionalHeader.help", tableName: "Plinx")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                Button(action: save) {
                    Text("youtarr.settings.save", tableName: "Plinx")
                }
                #if os(tvOS)
                .plinxSettingsListButton()
                .plinxSettingsSingleSurfaceRow()
                #endif
                .disabled(isWorking)

                Button(action: testConnection) {
                    Text("youtarr.settings.test", tableName: "Plinx")
                }
                #if os(tvOS)
                .plinxSettingsListButton()
                .plinxSettingsSingleSurfaceRow()
                #endif
                .disabled(isWorking)

                if isWorking {
                    HStack {
                        ProgressView()
                        Text("youtarr.settings.testing", tableName: "Plinx")
                    }
                }

                if let statusMessage {
                    Text(statusMessage)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Toggle(isOn: $isExploreEnabled) {
                    Label {
                        Text("youtarr.settings.explore.enabled", tableName: "Plinx")
                    } icon: {
                        Image(systemName: "sparkles")
                    }
                }
                #if os(tvOS)
                .plinxSettingsSingleSurfaceRow()
                #endif
                .disabled(!isConfigured)
                .accessibilityIdentifier("youtarr.settings.explore.enabled")
            } header: {
                Text("youtarr.settings.explore.section", tableName: "Plinx")
            } footer: {
                Text(
                    isConfigured
                        ? "youtarr.settings.explore.help"
                        : "youtarr.settings.explore.configureFirst",
                    tableName: "Plinx"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            if let capabilities {
                Section {
                    if let serverVersion = capabilities.serverVersion, !serverVersion.isEmpty {
                        summaryRow("youtarr.settings.serverVersion", value: serverVersion)
                    }
                    summaryRow("youtarr.settings.apiVersion", value: capabilities.apiVersion)
                    summaryRow("youtarr.settings.role", value: roleDescription(capabilities.role))
                    summaryRow("youtarr.settings.scopes", value: String(capabilities.scopes.count))
                    summaryRow(
                        "youtarr.settings.catalog",
                        value: YoutarrStrings.value(capabilities.features.catalog ? "youtarr.availability.available" : "youtarr.availability.unavailable")
                    )
                } header: {
                    Text("youtarr.settings.summary", tableName: "Plinx")
                }
            }

            Section {
                Button(role: .destructive) {
                    isConfirmingRemoval = true
                } label: {
                    Text("youtarr.settings.remove", tableName: "Plinx")
                }
                    #if os(tvOS)
                    .plinxSettingsListButton()
                    .plinxSettingsSingleSurfaceRow()
                    #endif
                    .disabled(isWorking || baseURL.isEmpty)
                    .accessibilityIdentifier("youtarr.settings.remove")
            } footer: {
                Text("youtarr.settings.remove.help", tableName: "Plinx")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .task {
            baseURL = configurationStore.storedBaseURL ?? ""
            isConfigured = configurationStore.isConfigured()
            hasSavedAPIKey = configurationStore.hasStoredAPIKey()
            hasSavedAdditionalHeader = configurationStore.hasStoredAdditionalHeader()
            isAdditionalHeaderEnabled = hasSavedAdditionalHeader
            additionalHeaderName = (try? configurationStore.storedAdditionalHeaderName()) ?? ""
        }
        .onDisappear {
            cancelConnectionTest()
        }
        .alert(
            Text("youtarr.settings.remove.confirm.title", tableName: "Plinx"),
            isPresented: $isConfirmingRemoval
        ) {
            Button(role: .destructive) {
                removeConfiguration()
            } label: {
                Text("youtarr.settings.remove.confirm.action", tableName: "Plinx")
            }
            .accessibilityIdentifier("youtarr.settings.remove.confirm")
            Button("common.actions.cancel", role: .cancel) {}
        } message: {
            Text("youtarr.settings.remove.confirm.message", tableName: "Plinx")
        }
    }

    private func save() {
        do {
            _ = try configurationStore.save(
                baseURL: baseURL,
                apiKey: apiKey,
                additionalHeaderEnabled: isAdditionalHeaderEnabled,
                additionalHeaderName: additionalHeaderName,
                additionalHeaderValue: additionalHeaderValue
            )
            baseURL = configurationStore.storedBaseURL ?? baseURL
            isConfigured = configurationStore.isConfigured()
            hasSavedAPIKey = configurationStore.hasStoredAPIKey()
            hasSavedAdditionalHeader = configurationStore.hasStoredAdditionalHeader()
            additionalHeaderName = (try? configurationStore.storedAdditionalHeaderName()) ?? ""
            apiKey = ""
            additionalHeaderValue = ""
            if !isAdditionalHeaderEnabled {
                additionalHeaderName = ""
            }
            capabilities = nil
            statusMessage = YoutarrStrings.value("youtarr.status.saved")
        } catch let error as LocalizedError {
            statusMessage = error.errorDescription ?? YoutarrStrings.value("youtarr.error.save")
        } catch {
            statusMessage = YoutarrStrings.value("youtarr.error.save")
        }
    }

    private func testConnection() {
        connectionTask?.cancel()
        isWorking = true
        statusMessage = nil
        capabilities = nil
        connectionTask = Task { @MainActor in
            defer {
                isWorking = false
                connectionTask = nil
            }
            do {
                let configuration = try configurationStore.draft(
                    baseURL: baseURL,
                    apiKey: apiKey,
                    additionalHeaderEnabled: isAdditionalHeaderEnabled,
                    additionalHeaderName: additionalHeaderName,
                    additionalHeaderValue: additionalHeaderValue
                )
                let diagnostic = try await clientFactory(configuration).connectionDiagnostic()
                try Task.checkCancellation()
                capabilities = diagnostic.capabilities
                statusMessage = YoutarrStrings.value(diagnostic.statusMessageKey)
            } catch is CancellationError {
                // View dismissal and replacement tests are intentionally silent.
            } catch let error as LocalizedError {
                statusMessage = error.errorDescription ?? YoutarrStrings.value("youtarr.error.test")
            } catch {
                statusMessage = YoutarrStrings.value("youtarr.error.test")
            }
        }
    }

    private func cancelConnectionTest() {
        connectionTask?.cancel()
        connectionTask = nil
        isWorking = false
    }

    private func removeConfiguration() {
        do {
            try configurationStore.clear()
            isExploreEnabled = false
            isConfigured = false
            baseURL = ""
            apiKey = ""
            hasSavedAPIKey = false
            isAdditionalHeaderEnabled = false
            additionalHeaderName = ""
            additionalHeaderValue = ""
            hasSavedAdditionalHeader = false
            capabilities = nil
            statusMessage = YoutarrStrings.value("youtarr.status.removed")
        } catch {
            statusMessage = YoutarrStrings.value("youtarr.error.remove")
        }
    }

    private func roleDescription(_ role: YoutarrRole) -> String {
        switch role {
        case .view: return YoutarrStrings.value("youtarr.role.view")
        case .request: return YoutarrStrings.value("youtarr.role.request")
        case .delete: return YoutarrStrings.value("youtarr.role.delete")
        case .admin: return YoutarrStrings.value("youtarr.role.admin")
        case .unknown: return YoutarrStrings.value("youtarr.role.unknown")
        }
    }

    @ViewBuilder
    private func summaryRow(_ title: String, value: String) -> some View {
        LabeledContent(content: {
            Text(value)
        }, label: {
            Text(LocalizedStringKey(title), tableName: "Plinx")
        })
    }
}
