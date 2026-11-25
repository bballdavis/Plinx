import Foundation

// ─────────────────────────────────────────────────────────────────────────────
// Seerr identity — who Plinx signs in to Seerr as
// ─────────────────────────────────────────────────────────────────────────────
//
// Plinx signs in to Seerr as the active profile itself, so every request is
// owned by that kid's Seerr user and waits for a parent in Seerr:
//
//   • Seerr on Plex: the profile's own Plex Home token (`POST /auth/plex`),
//     from a Home user other than the account owner that plex.tv marks as
//     not a Home admin (an unknown admin flag counts as an admin).
//   • Seerr on Jellyfin (3.4.0 or later): the profile's own Jellyfin user,
//     through Quick Connect authorized with that user's own token.
//   • Either, as fallback: a Seerr local user a parent created for this kid,
//     its email and password kept in the Keychain for this profile.
//
// There is no fallback to the account owner's token, no Seerr API key and no
// parent session acting for a kid (`userId`): a profile without an identity
// of its own gets no Seerr until a parent links a local user. Jellyfin
// passwords are never collected.
//
// ─────────────────────────────────────────────────────────────────────────────

/// The profile's own Jellyfin user, and the token Plinx already holds for it.
struct SeerrJellyfinIdentity: Equatable {
    let connection: JellyfinConnection
    let token: String
}

/// A Seerr local user a parent created for one profile.
struct SeerrLocalCredential: Codable, Equatable {
    let email: String
    let password: String
}

/// How a profile signs in to Seerr.
enum SeerrSignInMethod: String, Codable, Equatable, Sendable {
    case plexHome
    case jellyfinQuickConnect
    case local
}

/// One way a profile can sign in to Seerr, with what it signs in with.
enum SeerrSignIn: Equatable {
    case plexHome(token: String)
    case jellyfinQuickConnect(SeerrJellyfinIdentity)
    case local(SeerrLocalCredential)

    var method: SeerrSignInMethod {
        switch self {
        case .plexHome: .plexHome
        case .jellyfinQuickConnect: .jellyfinQuickConnect
        case .local: .local
        }
    }
}

/// Everything a profile could sign in to Seerr with. Held in memory only, for one session.
struct SeerrProfileIdentity: Equatable, CustomStringConvertible {
    let profileID: String
    /// The profile's own Plex Home token; never the account owner's.
    var plexHomeToken: String?
    /// The profile's own Jellyfin user, when it has exactly one.
    var jellyfin: SeerrJellyfinIdentity?
    var localCredential: SeerrLocalCredential?

    var hasOwnIdentity: Bool {
        plexHomeToken != nil || jellyfin != nil
    }

    /// The sign-ins to try, in order, against a Seerr server: the profile's own identity on the server's kind of media
    /// server first, then the parent's local user when Seerr allows local sign-in.
    func signIns(for instance: SeerrInstance) -> [SeerrSignIn] {
        var signIns: [SeerrSignIn] = []
        switch instance.mediaServerType {
        case .plex:
            if let plexHomeToken {
                signIns.append(.plexHome(token: plexHomeToken))
            }
        case .jellyfin:
            if let jellyfin {
                signIns.append(.jellyfinQuickConnect(jellyfin))
            }
        case .emby, .notConfigured, .unknown:
            break
        }
        if let localCredential, instance.localLogin {
            signIns.append(.local(localCredential))
        }
        return signIns
    }

    /// Never prints a token or a password.
    var description: String {
        "SeerrProfileIdentity(profile: \(profileID), plexHome: \(plexHomeToken != nil), "
            + "jellyfin: \(jellyfin != nil), local: \(localCredential != nil))"
    }
}

/// Reads a profile's Seerr identity from its links and the stored secrets.
@MainActor
struct SeerrIdentityResolver {
    let accountStore: AccountStore
    let profileStore: ProfileStore
    let localCredentials: SeerrLocalCredentialStore

    func identity(for profile: PlinxProfile) -> SeerrProfileIdentity {
        let links = profileStore.links(for: profile)
        return SeerrProfileIdentity(
            profileID: profile.id,
            plexHomeToken: plexHomeToken(for: profile, links: links),
            jellyfin: jellyfinIdentity(links: links),
            localCredential: localCredentials.credential(forProfile: profile.id),
        )
    }

    /// The Home token of a Plex Home user the profile is linked to, other than the account owner, whose Home admin flag
    /// is known to be false, on the profile's watchlist account first. Only a Home token counts: there is no fallback to the account token.
    private func plexHomeToken(for profile: PlinxProfile, links: [ProfileLink]) -> String? {
        let candidates = links.filter { link in
            guard case let .plexHome(uuid) = link.user,
                  case let .plex(account)? = accountStore.account(id: link.accountID),
                  // A plex.tv account is its owner's: the owner is a parent.
                  uuid != account.id,
                  let homeUser = profileStore.plexHomeUsers(accountID: link.accountID).first(where: { $0.uuid == uuid })
            else { return false }
            // Only a Home user plex.tv says is not an admin: an unknown flag (an older cache) counts as an admin.
            return homeUser.admin == false
        }
        let preferredAccount = profileStore.watchlistAccountID(for: profile, accounts: accountStore.accounts)
        guard let link = candidates.first(where: { $0.accountID == preferredAccount }) ?? candidates.first,
              let token = accountStore.homeToken(accountID: link.accountID, userUUID: link.user.userID),
              !token.isEmpty
        else { return nil }
        // A Home token equal to the account's own token is the owner's, however it was stored.
        if let accountToken = try? accountStore.token(forAccountID: link.accountID), accountToken == token {
            return nil
        }
        return token
    }

    /// The profile's Jellyfin user, when it has exactly one: with several, which server Seerr uses is not known, and
    /// a Quick Connect code must never be approved on another server.
    private func jellyfinIdentity(links: [ProfileLink]) -> SeerrJellyfinIdentity? {
        let identities = links.compactMap { link -> SeerrJellyfinIdentity? in
            guard case let .jellyfin(userID) = link.user,
                  case let .jellyfin(account)? = accountStore.account(id: link.accountID),
                  account.connection.userID == userID,
                  let token = try? accountStore.token(forAccountID: link.accountID),
                  !token.isEmpty
            else { return nil }
            return SeerrJellyfinIdentity(connection: account.connection, token: token)
        }
        return identities.count == 1 ? identities.first : nil
    }
}

/// The Seerr local users parents created for profiles, by profile, in one Keychain item. Deleted with the profile and on
/// Log Out.
@MainActor
final class SeerrLocalCredentialStore {
    static let storageKey = "plinx.seerr.localUsers"

    private let secureStore: any SecureStore

    init(secureStore: any SecureStore = Keychain(service: Bundle.main.bundleIdentifier ?? "com.bballdavis.plinx")) {
        self.secureStore = secureStore
    }

    func credential(forProfile profileID: String) -> SeerrLocalCredential? {
        load()[profileID]
    }

    func setCredential(_ credential: SeerrLocalCredential, forProfile profileID: String) throws {
        var credentials = load()
        credentials[profileID] = credential
        try save(credentials)
    }

    func remove(profileIDs: [String]) {
        var credentials = load()
        let before = credentials.count
        for profileID in profileIDs {
            credentials[profileID] = nil
        }
        guard credentials.count != before else { return }
        try? save(credentials)
    }

    func removeAll() {
        try? secureStore.deleteValue(forKey: Self.storageKey)
    }

    private func load() -> [String: SeerrLocalCredential] {
        guard let value = try? secureStore.string(forKey: Self.storageKey),
              let credentials = try? JSONDecoder().decode([String: SeerrLocalCredential].self, from: Data(value.utf8))
        else { return [:] }
        return credentials
    }

    private func save(_ credentials: [String: SeerrLocalCredential]) throws {
        guard !credentials.isEmpty else {
            try secureStore.deleteValue(forKey: Self.storageKey)
            return
        }
        let data = try JSONEncoder().encode(credentials)
        try secureStore.setString(String(decoding: data, as: UTF8.self), forKey: Self.storageKey)
    }
}
