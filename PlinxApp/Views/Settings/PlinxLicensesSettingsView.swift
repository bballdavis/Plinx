import PlinxUI
import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// Open-source notices (parent-only)
//
// Plinx and the Strimr code it absorbed are GPL-3.0; the third-party list and
// license texts are upstream's (`OpenSourceLicense`, bundled `License-*.txt`).
// The sample library's open-movie artwork is credited here too (`sampleArtwork`),
// and so is the OpenMoji popcorn that marks an audience score (`ratingArtwork`).
// Only reachable inside parent-gated Settings, so the source links on iPhone
// and iPad never appear in kid-facing UI.
// ─────────────────────────────────────────────────────────────────────────────

struct PlinxLicensesSettingsView: View {
    var body: some View {
        PlinxSettingsPage(Text("settings.licenses.title"), identifier: "settings.licenses.screen") {
            Section {
                row(Self.plinx)
                row(.strimr)
                row(.sampleArtwork)
                row(.ratingArtwork)
            }

            Section {
                ForEach(OpenSourceLicense.dependencies) { license in
                    row(license)
                }
            } header: {
                Text("settings.licenses.dependencies")
            }
        }
    }

    private func row(_ license: OpenSourceLicense) -> some View {
        PlinxSettingsLink(
            Text(verbatim: license.name),
            value: Text(verbatim: license.license),
            identifier: "settings.licenses.\(license.name)"
        ) {
            PlinxLicenseDetailView(license: license)
        }
    }

    static let plinx = OpenSourceLicense(
        name: "Plinx",
        license: "GPL-3.0",
        url: PlinxSettingsLinks.plinxSource,
        textFiles: ["GPL-3.0"]
    )
}

/// One notice's link and text. Also opened from About for the sample library's credits.
struct PlinxLicenseDetailView: View {
    let license: OpenSourceLicense
    private let paragraphs: [String]

    init(license: OpenSourceLicense) {
        self.license = license
        paragraphs = license.text
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    var body: some View {
        #if os(tvOS)
        // Each paragraph takes focus so the remote can scroll the whole text.
        PlinxSettingsPage(Text(verbatim: license.name), identifier: "settings.licenses.detail") {
            Section {
                ForEach(Array(paragraphs.enumerated()), id: \.offset) { index, paragraph in
                    PlinxLicenseParagraph(text: paragraph)
                        .plinxSettingsFocus("license.paragraph.\(index)")
                }
            } header: {
                Text(verbatim: PlinxSettingsAddressRow.displayAddress(license.url))
            }
        }
        #else
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Link(destination: license.url) {
                    Label("settings.licenses.source", systemImage: "arrow.up.right.square")
                }
                Text(verbatim: paragraphs.joined(separator: "\n\n"))
                    .font(.system(.footnote, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }
        .navigationTitle(Text(verbatim: license.name))
        .navigationBarTitleDisplayMode(.inline)
        .background(Color.appBackground.ignoresSafeArea())
        .plinxSettingsChrome()
        .plinxNavigationBarNeverMinimizes()
        #endif
    }
}

#if os(tvOS)
private struct PlinxLicenseParagraph: View {
    let text: String

    var body: some View {
        Button {} label: {
            Text(verbatim: text)
                .font(.cardMetadata.monospaced())
                .foregroundStyle(.textSupporting)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 12)
        }
        .plinxSettingsListButton()
    }
}
#endif
