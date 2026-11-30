import Foundation

/// Features that are built but not yet shipped to children.
enum PlinxFeatureFlags {
    /// The build a flag is judged for.
    enum BuildConfiguration: Equatable {
        case debug
        case release

        static var current: BuildConfiguration {
            #if DEBUG
            .debug
            #else
            .release
            #endif
        }
    }

    // MARK: - Seerr requests for kids

    /// Whether Release builds show Seerr to children. The owner turned it on for internal TestFlight on 2026-11-29 so
    /// parents can set Seerr up there and test the kid flow on the family's server; a child still sees Seerr only
    /// with a working link of their own (`SeerrKidAccess`). Setting it back to `false` turns Seerr off everywhere
    /// (docs/maintenance/strimr-hard-fork-plan.md, "Turning Seerr on").
    static let seerrKidRequestsInRelease = true

    /// The Debug-only parent switch, Settings › Requests › "Seerr requests (preview)". Off unless a parent turns it on.
    static let seerrPreviewKey = "plinx.debug.seerrKidRequestsPreview"
    /// Where the preview switch is kept. A UI-test launch (`--ui-testing`, Debug builds only) keeps it in a scratch
    /// suite emptied at launch, so a UI test or a Remote-driver walk that turns the switch on never leaves the
    /// simulator's own setting changed for the next run.
    static let seerrPreviewStore: UserDefaults = seerrPreviewStore(arguments: ProcessInfo.processInfo.arguments)

    static let seerrPreviewUITestSuite = "plinx.uiTesting.seerrPreview"

    static func seerrPreviewStore(arguments: [String]) -> UserDefaults {
        #if DEBUG
        if arguments.contains("--ui-testing"), let suite = UserDefaults(suiteName: seerrPreviewUITestSuite) {
            suite.removePersistentDomain(forName: seerrPreviewUITestSuite)
            return suite
        }
        #endif
        return .standard
    }

    /// Turns the preview on for one launch, together with `--ui-testing`: the Seerr UI-test fixture and the live Seerr
    /// test set it. Debug builds only.
    static let seerrEnvironmentKey = "PLINX_SEERR_KID_REQUESTS"

    /// Kid-facing Seerr is on. In Release it is the compile-time `seerrKidRequestsInRelease`, so no shipped build can
    /// show Seerr to a child before it is turned on there.
    ///
    /// Even when it is on, a profile sees Seerr only with a working Seerr link: its own identity or a parent's local
    /// user, a Seerr server of 3.4.0 or later, and a permission review that passed (`SeerrKidAccess`).
    static var seerrKidRequests: Bool {
        #if DEBUG
        seerrKidRequests(
            in: .debug,
            previewEnabled: seerrPreviewStore.bool(forKey: seerrPreviewKey),
            arguments: ProcessInfo.processInfo.arguments,
            environment: ProcessInfo.processInfo.environment
        )
        #else
        seerrKidRequestsInRelease
        #endif
    }

    /// The decision behind `seerrKidRequests`, for a given build.
    static func seerrKidRequests(
        in build: BuildConfiguration,
        previewEnabled: Bool,
        arguments: [String] = [],
        environment: [String: String] = [:]
    ) -> Bool {
        if seerrKidRequestsInRelease {
            return true
        }
        switch build {
        case .release:
            return false
        case .debug:
            return previewEnabled
                || (arguments.contains("--ui-testing") && environment[seerrEnvironmentKey] == "1")
        }
    }

    /// Settings › Requests lists Seerr where its kid flow can run: every Debug build (behind the preview switch) and
    /// Release once kid requests ship there. Until then Seerr is not listed in Release (settings structure,
    /// decision 10A).
    static var seerrParentSettings: Bool {
        seerrParentSettings(in: .current)
    }

    static func seerrParentSettings(in build: BuildConfiguration) -> Bool {
        build == .debug || seerrKidRequestsInRelease
    }

    /// The preview switch is shown only in Debug builds, and only while Release does not ship Seerr to kids.
    static func showsSeerrPreviewSwitch(in build: BuildConfiguration = .current) -> Bool {
        build == .debug && !seerrKidRequestsInRelease
    }
}
