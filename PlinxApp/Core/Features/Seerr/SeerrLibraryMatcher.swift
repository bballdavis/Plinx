import Foundation

/// Finds a Seerr title in the profile's own libraries: Discover's **Watch** and the Home hero's trending titles.
///
/// Every lookup goes through the servers' `MediaServices`, so the items come from the safety boundary
/// (`SafeMediaServices`) and from the profile's visible libraries only. A title is searched by name on each server and
/// kept only when the item's TMDB ID matches (`MediaMatching`). Seerr's own link to its media server (`mediaInfo`) is
/// never used: it would name a library the profile may not see.
@MainActor
struct SeerrLibraryMatcher {
    let aggregation: AggregationService

    /// The copies of `title` in the profile's visible libraries, by server, that the current policy allows.
    func copies(
        of title: SeerrTitle,
        sessions: [ServerSession],
        hiddenLibraryIDs: [ServerIdentity: Set<String>],
    ) async -> [ServerIdentity: MediaItem] {
        guard !title.name.isEmpty, !sessions.isEmpty else { return [:] }
        let descriptor = Self.descriptor(of: title.ref)
        let kind = Self.kind(of: title.ref)
        let name = title.name
        let result = await aggregation.fanOut(servers: sessions) { services -> MediaItem? in
            let items = try await services.search.search(query: name, kinds: [kind]).compactMap(\.playableItem)
            let hidden = hiddenLibraryIDs[services.identity] ?? []
            let matches = items.filter { $0.type == kind && Self.isSameTitle($0, descriptor: descriptor) }
            for item in matches {
                if try await !Self.isInHiddenLibrary(item, hidden: hidden, services: services) {
                    return item
                }
            }
            return nil
        }
        var copies: [ServerIdentity: MediaItem] = [:]
        for session in sessions {
            // The items come from the filtered services already; they are checked again under the current policy.
            guard case let item?? = result.value[session.identity], ContentSafetyGate.shared.isAllowed(item) else {
                continue
            }
            copies[session.identity] = item
        }
        return copies
    }

    /// The first copy in server order, for a single **Watch**.
    func firstCopy(
        of title: SeerrTitle,
        sessions: [ServerSession],
        hiddenLibraryIDs: [ServerIdentity: Set<String>],
    ) async -> MediaItem? {
        let copies = await copies(of: title, sessions: sessions, hiddenLibraryIDs: hiddenLibraryIDs)
        return sessions.lazy.compactMap { copies[$0.identity] }.first
    }

    static func descriptor(of ref: SeerrTitleRef) -> MediaMatchDescriptor {
        MediaMatchDescriptor(
            kind: ref.kind == .movie ? .movie : .series,
            guid: nil,
            externalIDs: ExternalIDs(tmdb: String(ref.tmdbID)),
        )
    }

    static func kind(of ref: SeerrTitleRef) -> MediaKind {
        ref.kind == .movie ? .movie : .series
    }

    /// Whether a library item is the Seerr title: a movie or a show of the same kind sharing its TMDB ID
    /// (`MediaMatching`). A Plex edition is still the title, so the item's edition is not compared.
    static func isSameTitle(_ item: MediaItem, as ref: SeerrTitleRef) -> Bool {
        item.type == kind(of: ref) && isSameTitle(item, descriptor: descriptor(of: ref))
    }

    private static func isSameTitle(_ item: MediaItem, descriptor: MediaMatchDescriptor) -> Bool {
        let itemDescriptor = item.matchDescriptor
        let withoutEdition = MediaMatchDescriptor(
            kind: itemDescriptor.kind,
            guid: itemDescriptor.guid,
            externalIDs: itemDescriptor.externalIDs,
        )
        return MediaMatching.matches(withoutEdition, descriptor)
    }

    /// Jellyfin items do not carry their library, so it is looked up for the matching copies only. A copy whose
    /// library cannot be resolved is treated as hidden.
    private static func isInHiddenLibrary(
        _ item: MediaItem,
        hidden: Set<String>,
        services: MediaServices,
    ) async throws -> Bool {
        guard !hidden.isEmpty else { return false }
        if let libraryID = item.librarySectionID {
            return hidden.contains(libraryID)
        }
        do {
            return try await services.detail.libraryID(for: item).map(hidden.contains) ?? true
        } catch {
            if Task.isCancelled || error.isCancellation {
                throw error
            }
            return true
        }
    }
}
