import Foundation

struct OpenSourceLicense: Identifiable, Hashable {
    let name: String
    let license: String
    let url: URL
    /// Names of the `License-<name>.txt` bundle resources, shown one after another.
    let textFiles: [String]

    var id: String {
        name
    }

    var text: String {
        textFiles
            .compactMap { file in
                Bundle.main.url(forResource: "License-\(file)", withExtension: "txt")
                    .flatMap { try? String(contentsOf: $0, encoding: .utf8) }
            }
            .joined(separator: "\n\n")
    }
}

extension OpenSourceLicense {
    /// Strimr, the GPL-3.0 project whose code Plinx absorbed, credited in the licenses list and About.
    static let strimr = OpenSourceLicense(
        name: "Strimr",
        license: "GPL-3.0",
        url: URL(string: "https://github.com/wunax/strimr")!,
        textFiles: ["GPL-3.0"],
    )

    /// The open movies whose key art the sample library shows, credited in the licenses list and in About
    /// (Sample Library Credits) as their Creative Commons Attribution licenses require.
    static let sampleArtwork = OpenSourceLicense(
        name: "Blender open movies",
        license: "CC BY",
        url: URL(string: "https://studio.blender.org/films/")!,
        textFiles: ["Blender-open-movies"],
    )

    /// OpenMoji's popcorn emoji, used unchanged as the mark of a Rotten Tomatoes audience score (`rating.rt.audience`),
    /// credited in the licenses list as its Creative Commons Attribution-ShareAlike license requires.
    static let ratingArtwork = OpenSourceLicense(
        name: "OpenMoji",
        license: "CC BY-SA 4.0",
        url: URL(string: "https://openmoji.org")!,
        textFiles: ["OpenMoji"],
    )

    /// Every third-party component linked into the shipped app targets: the
    /// packages in `project.yml` and the products they pull in. Test-only
    /// packages, unlinked products (AetherEngineSMB's SMBClient) and
    /// trait-gated ones that stay off (AetherEngine's LibTrueHD) are not here.
    static let dependencies: [OpenSourceLicense] = [
        OpenSourceLicense(
            name: "AetherEngine",
            license: "LGPL-3.0",
            url: URL(string: "https://github.com/wunax/AetherEngine")!,
            textFiles: ["AetherEngine"],
        ),
        OpenSourceLicense(
            name: "combine-schedulers",
            license: "MIT",
            url: URL(string: "https://github.com/pointfreeco/combine-schedulers")!,
            textFiles: ["combine-schedulers"],
        ),
        OpenSourceLicense(
            name: "dav1d",
            license: "BSD-2-Clause",
            url: URL(string: "https://code.videolan.org/videolan/dav1d")!,
            textFiles: ["dav1d"],
        ),
        OpenSourceLicense(
            name: "FFmpeg",
            license: "LGPL-2.1",
            url: URL(string: "https://github.com/superuser404notfound/FFmpegBuild")!,
            textFiles: ["LGPL-2.1"],
        ),
        OpenSourceLicense(
            name: "Fontconfig",
            license: "MIT",
            url: URL(string: "https://gitlab.freedesktop.org/fontconfig/fontconfig")!,
            textFiles: ["fontconfig"],
        ),
        OpenSourceLicense(
            name: "FreeType",
            license: "FTL",
            url: URL(string: "https://freetype.org")!,
            textFiles: ["freetype"],
        ),
        OpenSourceLicense(
            name: "FriBidi",
            license: "LGPL-2.1",
            url: URL(string: "https://github.com/fribidi/fribidi")!,
            textFiles: ["LGPL-2.1"],
        ),
        OpenSourceLicense(
            name: "GRDB.swift",
            license: "MIT",
            url: URL(string: "https://github.com/groue/GRDB.swift")!,
            textFiles: ["GRDB"],
        ),
        OpenSourceLicense(
            name: "HarfBuzz",
            license: "Old MIT",
            url: URL(string: "https://github.com/harfbuzz/harfbuzz")!,
            textFiles: ["harfbuzz"],
        ),
        OpenSourceLicense(
            name: "libass",
            license: "ISC",
            url: URL(string: "https://github.com/libass/libass")!,
            textFiles: ["libass"],
        ),
        OpenSourceLicense(
            name: "LibDovi",
            license: "MIT",
            url: URL(string: "https://github.com/superuser404notfound/LibDovi")!,
            textFiles: ["LibDovi"],
        ),
        OpenSourceLicense(
            name: "libpng",
            license: "libpng-2.0",
            url: URL(string: "https://github.com/pnggroup/libpng")!,
            textFiles: ["libpng"],
        ),
        OpenSourceLicense(
            name: "libzvbi",
            license: "LGPL-2.1, MIT",
            url: URL(string: "https://github.com/zapping-vbi/zvbi")!,
            textFiles: ["LGPL-2.1", "libzvbi-ure"],
        ),
        OpenSourceLicense(
            name: "swift-ass-renderer",
            license: "MIT",
            url: URL(string: "https://github.com/wunax/swift-ass-renderer")!,
            textFiles: ["swift-ass-renderer"],
        ),
        OpenSourceLicense(
            name: "swift-concurrency-extras",
            license: "MIT",
            url: URL(string: "https://github.com/pointfreeco/swift-concurrency-extras")!,
            textFiles: ["swift-concurrency-extras"],
        ),
        OpenSourceLicense(
            name: "swift-issue-reporting",
            license: "MIT",
            url: URL(string: "https://github.com/pointfreeco/swift-issue-reporting")!,
            textFiles: ["swift-issue-reporting"],
        ),
        OpenSourceLicense(
            name: "swift-libass",
            license: "MIT",
            url: URL(string: "https://github.com/mihai8804858/swift-libass")!,
            textFiles: ["swift-libass"],
        ),
        OpenSourceLicense(
            name: "zimg",
            license: "WTFPL",
            url: URL(string: "https://github.com/sekrit-twc/zimg")!,
            textFiles: ["zimg"],
        ),
    ]
}
