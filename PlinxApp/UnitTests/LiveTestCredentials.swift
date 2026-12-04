import Foundation

/// Resolves opt-in live-test credentials exclusively from the test process
/// environment. Credentials must never be copied into a test bundle or read
/// from persistent simulator defaults.
enum LiveTestCredentials {
    static func value(
        named key: String,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> String? {
        guard let value = environment[key]?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty,
              !value.contains("$(") else {
            return nil
        }
        return value
    }

    static var hasPlexServerAndToken: Bool {
        value(named: "PLINX_PLEX_SERVER_URL") != nil
            && value(named: "PLINX_PLEX_TOKEN") != nil
    }

    /// The live Seerr test's keys (`SeerrLiveTests`): the family's Seerr address, the owner's Plex token (only used to
    /// switch to the kid on plex.tv) and the name of the kid's Plex Home user.
    static var hasSeerrKidCredentials: Bool {
        value(named: "PLINX_SEERR_URL") != nil
            && value(named: "PLINX_PLEX_TOKEN") != nil
            && value(named: "PLINX_SEERR_KID_PROFILE") != nil
    }
}
