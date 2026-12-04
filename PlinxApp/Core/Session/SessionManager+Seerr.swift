import Foundation

extension SessionManager {
    /// Who a profile signs in to Seerr as: its own Plex Home token or Jellyfin user, and the local user a parent linked.
    /// Never the account owner's token (see `SeerrIdentityResolver`).
    func seerrIdentity(for profile: PlinxProfile) -> SeerrProfileIdentity {
        SeerrIdentityResolver(
            accountStore: accountStore,
            profileStore: profileStore,
            localCredentials: seerr.localCredentials,
        ).identity(for: profile)
    }

    /// The active profile's session on the family's Seerr server, `nil` without an active profile. It signs in on
    /// first use (`SeerrProfileSession.signIn()`), and ends when the profile switches, its links change, or the family
    /// logs out.
    func seerrSession(baseURL: URL) -> SeerrProfileSession? {
        guard let activeProfile, status == .ready else { return nil }
        return seerr.session(
            profileID: activeProfile.id,
            identity: seerrIdentity(for: activeProfile),
            baseURL: baseURL,
        )
    }
}
