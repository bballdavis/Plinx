import Foundation

struct LibraryCatalogResult: Equatable {
    let library: Library
    let items: [MediaDisplayItem]
}

@MainActor
protocol LibraryCatalogLoading {
    func recentItems(for library: Library, limit: Int) async throws -> LibraryCatalogResult
}

/// How much of a library's catalog the Recommended tab needs.
enum LibraryDiscoveryScope: Equatable {
    /// Only the recently added list, for the single fallback row.
    case recentOnly
    /// Every list behind the Plex Other Videos rows.
    case extended
}

@MainActor
protocol LibraryDiscoveryLoading {
    /// Loads the lists behind a library's Plinx recommendation rows. Returns
    /// `nil` when the library cannot be queried at all; a list that fails on
    /// its own is left `nil` inside the snapshot.
    func discoverySnapshot(for library: Library, scope: LibraryDiscoveryScope) async -> LibraryDiscoverySnapshot?
}

/// The most recently added titles of one library, newest first, and the
/// lists behind its Plinx recommendation rows.
///
/// Reads through the library's `MediaServices`, so `SafeMediaServices` has
/// already dropped every title the parent's policy blocks. The gate is asked
/// again here because these titles are shown to children as they are.
@MainActor
final class LibraryCatalogLoader: LibraryCatalogLoading, LibraryDiscoveryLoading {
    /// Recently added items scanned for the channel, category and Watch Again rows.
    static let discoveryPoolSize = 200
    /// Size of the recently added sample the fallback row is drawn from.
    static let fallbackCandidateLimit = LibraryDiscoveryProjection.rowLimit * 2

    private let services: MediaServices
    private let gate: ContentSafetyGate

    init(services: MediaServices, gate: ContentSafetyGate = .shared) {
        self.services = services
        self.gate = gate
    }

    func recentItems(for library: Library, limit: Int) async throws -> LibraryCatalogResult {
        let candidates = try await newestItems(in: library, limit: max(limit, 1))
        return LibraryCatalogResult(library: library, items: Array(allowedPlayable(candidates).prefix(limit)))
    }

    func discoverySnapshot(for library: Library, scope: LibraryDiscoveryScope) async -> LibraryDiscoverySnapshot? {
        let browsePath = LibraryDiscoveryProjection.browsePath(for: library)
        var snapshot = LibraryDiscoverySnapshot(
            browsePath: browsePath,
            typeQuery: browsePath == nil ? nil : plexTypeQuery(for: library)
        )

        switch scope {
        case .recentOnly:
            // Every provider: Plex reads the same section query the row's
            // "see all" page uses; Jellyfin sorts by date added.
            guard let result = try? await recentItems(for: library, limit: Self.fallbackCandidateLimit) else {
                return nil
            }
            snapshot.recent = result.items
        case .extended:
            guard let browsePath = snapshot.browsePath,
                  let advanced = services.library as? any PlexAdvancedLibraryService
            else {
                return nil
            }
            let typeQuery = snapshot.typeQuery
            async let recent = try? sectionItems(
                advanced, path: browsePath, query: .recentlyAdded, typeQuery: typeQuery, limit: Self.discoveryPoolSize
            )
            async let newest = try? sectionItems(
                advanced, path: browsePath, query: .newest, typeQuery: typeQuery, limit: LibraryDiscoveryProjection.rowLimit
            )
            async let unwatched = try? sectionItems(
                advanced, path: browsePath, query: .unwatched, typeQuery: typeQuery, limit: LibraryDiscoveryProjection.rowLimit
            )
            snapshot.recent = await recent
            snapshot.newest = await newest
            snapshot.unwatched = await unwatched
        }

        return snapshot
    }

    /// One Plex section listing, with the query its "see all" page pages through.
    private func sectionItems(
        _ advanced: any PlexAdvancedLibraryService,
        path: String,
        query: LibraryDiscoveryQuery,
        typeQuery: String?,
        limit: Int
    ) async throws -> [MediaDisplayItem] {
        let page = try await advanced.advancedBrowse(
            path: path,
            queryItems: query.queryItems(typeQuery: typeQuery),
            startIndex: 0,
            limit: limit,
        )
        let media = page.items.compactMap { item -> MediaDisplayItem? in
            guard case let .media(media) = item else { return nil }
            return media
        }
        return allowedPlayable(media)
    }

    /// Playable titles only, each once, that the gate allows.
    private func allowedPlayable(_ candidates: [MediaDisplayItem]) -> [MediaDisplayItem] {
        var seen: Set<String> = []
        return candidates.filter { item in
            guard item.playableItem != nil else { return false }
            guard seen.insert(item.id).inserted else { return false }
            return gate.isAllowed(item)
        }
    }

    private func newestItems(in library: Library, limit: Int) async throws -> [MediaDisplayItem] {
        if let advanced = services.library as? any PlexAdvancedLibraryService,
           let browsePath = library.plexBrowsePath
        {
            let page = try await advanced.advancedBrowse(
                path: browsePath,
                queryItems: LibraryDiscoveryQuery.recentlyAdded.queryItems(typeQuery: plexTypeQuery(for: library)),
                startIndex: 0,
                limit: limit,
            )
            return page.items.compactMap { item -> MediaDisplayItem? in
                guard case let .media(media) = item else { return nil }
                return media
            }
        }

        if let browse = services.library as? any AdvancedLibraryBrowseService {
            var query = LibraryBrowseQuery()
            query.sort = .dateAdded
            query.sortDirection = .descending
            return try await browse.browseItems(
                in: library,
                parentID: nil,
                query: query,
                startIndex: 0,
                limit: limit,
            ).items
        }

        // Providers without a sortable listing: their own order.
        return try await services.library.items(in: library, parentID: nil, startIndex: 0, limit: limit).items
    }

    /// None-agent libraries (YouTube, Home Videos) mix item types, so they are not narrowed.
    private func plexTypeQuery(for library: Library) -> String? {
        if library.isNoneAgentLibrary { return nil }
        if library.isShared { return PlexSharedLibrary.videoTypes }
        switch library.type {
        case .movie: return "1"
        case .series: return "2"
        default: return nil
        }
    }
}
