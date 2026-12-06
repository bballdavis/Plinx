import Foundation
@testable import Plinx
import Testing

@MainActor
struct OpenSourceLicenseTests {
    @Test(arguments: [OpenSourceLicense.strimr, OpenSourceLicense.sampleArtwork, OpenSourceLicense.ratingArtwork]
        + OpenSourceLicense.dependencies)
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
            for declaration in Self.remotePackageDeclarations(in: manifest) {
                remotePackages += 1
                #expect(Self.isPinnedExactly(declaration), "\(name)/Package.swift: \(declaration)")
            }
        }
        #expect(remotePackages > 0, "The manifests should be readable from the source tree")
    }

    /// A declaration written over several lines, or with a nested requirement, is still found and checked.
    @Test func `the pin check reads whole package declarations`() {
        let manifest = """
        dependencies: [
            .package(path: "../PlinxCore"),
            .package(url: "https://example.com/one", exact: "1.0.0"),
            .package(
                url: "https://example.com/two",
                from: "1.1.0"
            ),
            .package(url: "https://example.com/three", .upToNextMajor(from: "2.0.0")),
            .package(
                name: "four",
                url: "https://example.com/four",
                revision: "0123456789abcdef0123456789abcdef01234567"
            ),
        ]
        """
        let declarations = Self.remotePackageDeclarations(in: manifest)

        #expect(declarations.count == 4)
        #expect(declarations.map(Self.isPinnedExactly) == [true, false, false, true])
    }

    /// Every `.package(...)` call that names a `url:`, whole, however it is wrapped. Requirements such as
    /// `.upToNextMajor(from:)` nest one level of parentheses.
    static func remotePackageDeclarations(in manifest: String) -> [String] {
        let pattern = #"\.package\((?:[^()]|\([^()]*\))*\)"#
        guard let expression = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(manifest.startIndex..., in: manifest)
        return expression.matches(in: manifest, range: range).compactMap { match in
            Range(match.range, in: manifest).map { String(manifest[$0]) }
        }
        .filter { $0.contains("url:") }
    }

    static func isPinnedExactly(_ declaration: String) -> Bool {
        declaration.contains("exact:") || declaration.contains("revision:")
    }
}
