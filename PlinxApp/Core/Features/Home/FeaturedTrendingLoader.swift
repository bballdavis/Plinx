import Foundation

/// Seerr's trending titles that are in the profile's libraries, as hero candidates.
///
/// Trending is read through the active profile's own Seerr session (`SessionManager.seerrSession(baseURL:)`) and its
/// safe catalog (`SeerrServices.catalog`), so every title passed the Seerr certification rule first; the library copies
/// are found through the servers' filtered `MediaServices` (`SeerrLibraryMatcher`) and judged again. The Home hero is
/// off in Plinx (`PlinxSettingsSanitizer.resetHiddenSettings`), so nothing builds this loader today.
@MainActor
struct FeaturedTrendingLoader {
    let catalog: any SeerrCatalogService
    let aggregation: AggregationService

    static let pageCount = 5
    static let matchLimit = 5
    private static let batchSize = 3

    func candidates(sessions: [ServerSession], hiddenLibraryIDs: [ServerIdentity: Set<String>]) async
        -> [FeaturedCandidate]
    {
        let titles = await availableTitles()
        guard !titles.isEmpty, !sessions.isEmpty else { return [] }
        let matcher = SeerrLibraryMatcher(aggregation: aggregation)
        var candidates: [FeaturedCandidate] = []
        var matchedTitles = 0
        var start = 0
        while matchedTitles < Self.matchLimit, start < titles.count, !Task.isCancelled {
            let batch = titles[start ..< min(start + Self.batchSize, titles.count)]
            start += Self.batchSize
            let results = await withTaskGroup(of: (Int, [FeaturedCandidate]).self) { group in
                for (offset, title) in batch.enumerated() {
                    group.addTask { @MainActor in
                        let copies = await matcher.copies(
                            of: title,
                            sessions: sessions,
                            hiddenLibraryIDs: hiddenLibraryIDs,
                        )
                        let candidates = sessions.compactMap { session in
                            copies[session.identity].map { FeaturedCandidate(item: $0, reason: .trending) }
                        }
                        return (offset, candidates)
                    }
                }
                var values: [(Int, [FeaturedCandidate])] = []
                for await value in group {
                    values.append(value)
                }
                return values.sorted { $0.0 < $1.0 }.map(\.1)
            }
            for copies in results where !copies.isEmpty && matchedTitles < Self.matchLimit {
                candidates += copies
                matchedTitles += 1
            }
        }
        return candidates
    }

    /// Only titles Seerr marks available: the others are in no library it knows of.
    private func availableTitles() async -> [SeerrTitle] {
        var titles: [SeerrTitle] = []
        for page in 1 ... Self.pageCount {
            do {
                let response = try await catalog.discover(.trending, page: page)
                titles += response.titles.filter(Self.isAvailable)
                if !response.hasMore {
                    break
                }
            } catch {
                if !Task.isCancelled, !error.isCancellation {
                    ErrorReporter.capture(error)
                }
                break
            }
        }
        return titles
    }

    static func isAvailable(_ title: SeerrTitle) -> Bool {
        switch title.availability {
        case .available, .partiallyAvailable: true
        default: false
        }
    }
}
