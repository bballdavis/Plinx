import Foundation
@testable import Plinx
import Testing

@MainActor
struct OpenSourceLicenseTests {
    @Test(arguments: [OpenSourceLicense.strimr] + OpenSourceLicense.dependencies)
    func `every license text is bundled`(license: OpenSourceLicense) {
        for file in license.textFiles {
            #expect(Bundle.main.url(forResource: "License-\(file)", withExtension: "txt") != nil, "\(file)")
        }
        #expect(!license.text.isEmpty)
    }

    @Test func `dependency names are unique`() {
        let names = OpenSourceLicense.dependencies.map(\.name)

        #expect(Set(names).count == names.count)
    }

    /// AGENTS.md: every remote Swift package is pinned to an exact version or revision. `project.yml` is checked by
    /// `scripts/build_compliance_bundle.sh`; the local packages' manifests are checked here.
    @Test func `local package manifests pin remote packages exactly`() throws {
        let packages = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // Settings
            .deletingLastPathComponent() // Features
            .deletingLastPathComponent() // CoreTests
            .deletingLastPathComponent() // PlinxApp
            .deletingLastPathComponent() // repository root
            .appendingPathComponent("Packages")
        var remotePackages = 0
        for name in ["PlinxCore", "PlinxUI"] {
            let manifest = try String(
                contentsOf: packages.appendingPathComponent("\(name)/Package.swift"),
                encoding: .utf8
            )
            for line in manifest.split(separator: "\n") where line.contains(".package(url:") {
                remotePackages += 1
                #expect(
                    line.contains("exact:") || line.contains("revision:"),
                    "\(name)/Package.swift: \(line.trimmingCharacters(in: .whitespaces))"
                )
            }
        }
        #expect(remotePackages > 0, "The manifests should be readable from the source tree")
    }
}
