import Foundation

/// The catalog lists a library's Plinx recommendation rows are built from. A
/// `nil` list means that request failed or was not made; its row is left out.
///
/// Every list was read through the library's `MediaServices` and checked with
/// the content gate again by `LibraryCatalogLoader`.
struct LibraryDiscoverySnapshot: Equatable {
    /// The Plex section listing the server-backed rows were loaded from, which
    /// their "see all" page pages through. `nil` for providers without one
    /// (Jellyfin): their Recently Added row then lists only what it holds.
    let browsePath: String?
    /// Plex `type` filter shared by every request for this library.
    let typeQuery: String?
    /// Most recently added items, newest first.
    var recent: [MediaDisplayItem]?
    /// Items ordered by release date, newest first.
    var newest: [MediaDisplayItem]?
    /// Unplayed items, most recently added first.
    var unwatched: [MediaDisplayItem]?

    /// At least one list reached the server, even if it came back empty.
    var hasAnyList: Bool {
        recent != nil || newest != nil || unwatched != nil
    }

    init(
        browsePath: String? = nil,
        typeQuery: String? = nil,
        recent: [MediaDisplayItem]? = nil,
        newest: [MediaDisplayItem]? = nil,
        unwatched: [MediaDisplayItem]? = nil
    ) {
        self.browsePath = browsePath
        self.typeQuery = typeQuery
        self.recent = recent
        self.newest = newest
        self.unwatched = unwatched
    }
}

/// The Plex section queries behind the server-backed recommendation rows. A row
/// is requested with the same query its "see all" page pages through, so a row
/// with items can never open an empty page.
enum LibraryDiscoveryQuery: CaseIterable {
    case recentlyAdded
    case newest
    case unwatched

    private var sortAndFilter: [URLQueryItem] {
        switch self {
        case .recentlyAdded:
            [URLQueryItem(name: "sort", value: "addedAt:desc")]
        case .newest:
            [URLQueryItem(name: "sort", value: "originallyAvailableAt:desc")]
        case .unwatched:
            [
                URLQueryItem(name: "unwatched", value: "1"),
                URLQueryItem(name: "sort", value: "addedAt:desc"),
            ]
        }
    }

    /// Query of the section listing: titles only, since collections are not
    /// added, released, or watched media.
    func queryItems(typeQuery: String?) -> [URLQueryItem] {
        var items = sortAndFilter
        items.append(URLQueryItem(name: "includeCollections", value: "0"))
        if let typeQuery {
            items.append(URLQueryItem(name: "type", value: typeQuery))
        }
        return items
    }

    /// Hub key of the row's "see all" page: the section listing and its query.
    func hubKey(path: String, typeQuery: String?) -> String {
        var components = URLComponents()
        components.path = path
        components.queryItems = queryItems(typeQuery: typeQuery)
        return components.string ?? path
    }
}

/// Pure projection from a library's catalog lists into recommendation rows.
///
/// Plex returns a row or two, or none, for Other Videos libraries (YouTube,
/// home videos) because they carry no agent metadata. Plinx fills the page from
/// what those items do carry: when they were added and released, whether they
/// have been watched, their channel (Plex studio), and their category (Plex
/// genre). Every other library only gets the Recently Added fallback.
enum LibraryDiscoveryProjection {
    static let hubIDPrefix = "plinx.discovery."
    static let recentlyAddedHubID = hubIDPrefix + "recentlyAdded"
    static let newestHubID = hubIDPrefix + "newest"
    static let unwatchedHubID = hubIDPrefix + "unwatched"
    static let watchAgainHubID = hubIDPrefix + "watchAgain"
    static let channelHubIDPrefix = hubIDPrefix + "channel."
    static let genreHubIDPrefix = hubIDPrefix + "genre."

    /// Items shown in a row whose "see all" page loads the rest from the server.
    static let rowLimit = 24
    /// Items kept in a row whose "see all" page shows the row itself.
    static let localRowLimit = 60
    static let maximumChannelRows = 4
    static let maximumGenreRows = 3
    /// Smallest channel or category group worth its own row.
    static let minimumGroupSize = 4
    /// Leading items compared when deciding that two rows repeat each other.
    static let duplicateComparisonLength = 8

    /// Plex Other Videos libraries get the full set of Plinx rows. The
    /// library needs a section to query; Plex's shared library has none.
    /// Movie and TV libraries, and every Jellyfin library, keep the server's
    /// own recommendations plus the Recently Added fallback.
    static func usesExtendedRows(for library: Library) -> Bool {
        HomeLibraryGrouping.isOtherVideo(library)
            && library.server.provider == .plex
            && library.sectionId != nil
    }

    /// The Plex section listing the server-backed rows page through, or `nil`
    /// when the library cannot be queried that way.
    static func browsePath(for library: Library) -> String? {
        guard library.server.provider == .plex, library.sectionId != nil else { return nil }
        return library.plexBrowsePath
    }

    static func isDiscoveryHub(_ hub: Hub) -> Bool {
        hub.id.hasPrefix(hubIDPrefix)
    }

    static func hubs(
        for library: Library,
        snapshot: LibraryDiscoverySnapshot,
        existing: [Hub]
    ) -> [Hub] {
        var rows: [Hub] = []

        if let recent = snapshot.recent, !existing.contains(where: isRecentlyAddedHub) {
            let items = LibraryRecommendationFallbackPolicy.discoveryItems(
                from: recent,
                excluding: existing.filter(LibraryRecommendationFallbackPolicy.isContinuationHub),
                limit: rowLimit
            )
            rows.append(
                serverBackedHub(
                    id: recentlyAddedHubID,
                    title: String(localized: "home.recentlyAdded.prefix", table: "Plinx"),
                    query: .recentlyAdded,
                    library: library,
                    snapshot: snapshot,
                    items: items
                )
            )
        }

        guard usesExtendedRows(for: library) else {
            return distinct(rows, after: existing)
        }

        if let newest = snapshot.newest {
            rows.append(
                serverBackedHub(
                    id: newestHubID,
                    title: String(localized: "library.discovery.newest", table: "Plinx"),
                    query: .newest,
                    library: library,
                    snapshot: snapshot,
                    items: Array(deduplicated(newest).prefix(rowLimit))
                )
            )
        }

        if let unwatched = snapshot.unwatched {
            rows.append(
                serverBackedHub(
                    id: unwatchedHubID,
                    title: String(localized: "library.discovery.unwatched", table: "Plinx"),
                    query: .unwatched,
                    library: library,
                    snapshot: snapshot,
                    items: Array(deduplicated(unwatched).prefix(rowLimit))
                )
            )
        }

        let pool = deduplicated(snapshot.recent ?? [])
        rows.append(contentsOf: channelHubs(from: pool, library: library))
        if let watchAgain = watchAgainHub(from: pool, library: library) {
            rows.append(watchAgain)
        }
        rows.append(contentsOf: genreHubs(from: pool, library: library))

        return distinct(rows, after: existing)
    }

    // MARK: - Rows

    /// A row whose "see all" page pages its section query. Without a section
    /// listing (Jellyfin) the row is local and lists only its own items.
    private static func serverBackedHub(
        id: String,
        title: String,
        query: LibraryDiscoveryQuery,
        library: Library,
        snapshot: LibraryDiscoverySnapshot,
        items: [MediaDisplayItem]
    ) -> Hub {
        guard let browsePath = snapshot.browsePath else {
            return localHub(id: id, title: title, library: library, items: items)
        }
        return Hub(
            id: id,
            key: query.hubKey(path: browsePath, typeQuery: snapshot.typeQuery),
            hubKey: nil,
            title: title,
            size: items.count,
            more: true,
            items: items,
            server: library.server
        )
    }

    /// A row Plinx assembled itself. It has no key, so its "see all" page
    /// pages the items it already holds.
    private static func localHub(id: String, title: String, library: Library, items: [MediaDisplayItem]) -> Hub {
        Hub(
            id: id,
            key: "",
            hubKey: nil,
            title: title,
            size: items.count,
            more: false,
            items: items,
            server: library.server
        )
    }

    private static func channelHubs(from pool: [MediaDisplayItem], library: Library) -> [Hub] {
        let groups = grouped(pool) { item in
            item.playableItem?.studio.map { [$0] } ?? []
        }
        // One channel would repeat the whole library as a single row.
        guard groups.count > 1 else { return [] }

        return ranked(groups)
            .prefix(maximumChannelRows)
            .map { group in
                localHub(
                    id: channelHubIDPrefix + identifierComponent(group.name),
                    title: String(localized: "library.discovery.channel \(group.name)", table: "Plinx"),
                    library: library,
                    items: Array(group.items.prefix(localRowLimit))
                )
            }
    }

    private static func genreHubs(from pool: [MediaDisplayItem], library: Library) -> [Hub] {
        let groups = grouped(pool) { item in
            item.playableItem?.genres ?? []
        }
        guard groups.count > 1 else { return [] }

        return ranked(groups)
            .prefix(maximumGenreRows)
            .map { group in
                localHub(
                    id: genreHubIDPrefix + identifierComponent(group.name),
                    title: group.name,
                    library: library,
                    items: Array(group.items.prefix(localRowLimit))
                )
            }
    }

    private static func watchAgainHub(from pool: [MediaDisplayItem], library: Library) -> Hub? {
        let watched = pool.enumerated()
            .filter { ($0.element.playableItem?.viewCount ?? 0) > 0 }
            .sorted { lhs, rhs in
                let left = lhs.element.playableItem?.lastViewedAt ?? .distantPast
                let right = rhs.element.playableItem?.lastViewedAt ?? .distantPast
                return left == right ? lhs.offset < rhs.offset : left > right
            }
            .map(\.element)
        guard !watched.isEmpty else { return nil }
        return localHub(
            id: watchAgainHubID,
            title: String(localized: "library.discovery.watchAgain", table: "Plinx"),
            library: library,
            items: Array(watched.prefix(localRowLimit))
        )
    }

    // MARK: - Grouping

    private struct Group {
        let name: String
        let firstIndex: Int
        var items: [MediaDisplayItem]
    }

    private static func grouped(
        _ pool: [MediaDisplayItem],
        names: (MediaDisplayItem) -> [String]
    ) -> [Group] {
        var order: [String] = []
        var groups: [String: Group] = [:]

        for (index, item) in pool.enumerated() {
            var seenForItem: Set<String> = []
            for rawName in names(item) {
                let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
                let key = name.lowercased()
                guard !name.isEmpty, seenForItem.insert(key).inserted else { continue }
                if groups[key] == nil {
                    order.append(key)
                    groups[key] = Group(name: name, firstIndex: index, items: [])
                }
                groups[key]?.items.append(item)
            }
        }
        return order.compactMap { groups[$0] }
    }

    /// Largest groups first; ties keep the group with the newest item ahead.
    private static func ranked(_ groups: [Group]) -> [Group] {
        groups
            .filter { $0.items.count >= minimumGroupSize }
            .sorted { lhs, rhs in
                lhs.items.count == rhs.items.count
                    ? lhs.firstIndex < rhs.firstIndex
                    : lhs.items.count > rhs.items.count
            }
    }

    // MARK: - Helpers

    private static func isRecentlyAddedHub(_ hub: Hub) -> Bool {
        guard hub.hasItems else { return false }
        return (hub.id + hub.title)
            .lowercased()
            .filter(\.isLetter)
            .contains("recentlyadded")
    }

    /// Drops empty rows and rows that open with the same items as an earlier
    /// row, such as "Not Watched Yet" before anything has been played.
    private static func distinct(_ rows: [Hub], after existing: [Hub]) -> [Hub] {
        var signatures = Set(existing.filter(\.hasItems).map(signature))
        return rows.filter { row in
            row.hasItems && signatures.insert(signature(row)).inserted
        }
    }

    private static func signature(_ hub: Hub) -> [String] {
        Array(hub.items.prefix(duplicateComparisonLength).map(\.id))
    }

    private static func deduplicated(_ items: [MediaDisplayItem]) -> [MediaDisplayItem] {
        var seen: Set<String> = []
        return items.filter { seen.insert($0.id).inserted }
    }

    /// Stable, unique row identifier for a channel or category name. Parents'
    /// hide and order settings are stored against it, so two different names
    /// must never share one and a name of only symbols must not be empty.
    private static func identifierComponent(_ name: String) -> String {
        let key = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return key.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? key
    }
}
