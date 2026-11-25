import Foundation

/// The US certifications and TMDB adult flag of Seerr titles, by Seerr server, media type and TMDB ID.
///
/// Seerr listings carry no certification, so each title needs one detail request; this store saves them between
/// listings and launches. It keeps rating text, never a title and never a decision: `ContentSafetyGate` judges the
/// text under the current policy, so a policy change re-judges every cached title at once without a request.
///
/// A known certification is fetched again after seven days, a title with no US certification yet (common for upcoming
/// titles) after one day, and a failed lookup after 30 seconds. Failures are kept in memory only. The rest is kept in
/// the app's caches on iOS and tvOS, capped at 5,000 entries: the system may purge them, which only means titles are
/// looked up again.
@MainActor
final class SeerrCertificationStore {
    static let shared = SeerrCertificationStore(fileURL: onDeviceFileURL)

    static let knownLifetime: TimeInterval = 7 * 24 * 60 * 60
    static let uncertifiedLifetime: TimeInterval = 24 * 60 * 60
    static let failureRetryInterval: TimeInterval = 30
    /// Before a request is sent, its title is judged on a certification no older than this.
    static let requestFreshness: TimeInterval = 24 * 60 * 60

    struct Key: Hashable {
        let server: String
        let ref: SeerrTitleRef
    }

    private struct Entry {
        let certification: SeerrCertification
        let fetchedAt: Date
    }

    let fileURL: URL?
    var capacity = 5000

    private var entries: [Key: Entry] = [:]
    private var failures: [Key: Date] = [:]
    private var hasUnsavedChanges = false
    private var pendingSave: Task<Void, Never>?
    private let now: () -> Date

    /// - Parameter fileURL: Where entries are kept between launches; `nil` keeps them in memory only.
    init(fileURL: URL?, now: @escaping () -> Date = Date.init) {
        self.fileURL = fileURL
        self.now = now
        entries = Self.load(from: fileURL)
    }

    static var onDeviceFileURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("SeerrCertifications.json", isDirectory: false)
    }

    /// The key that tells two Seerr servers apart: scheme, host, port and path of the base URL.
    static func serverKey(for baseURL: URL) -> String {
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            return baseURL.absoluteString.lowercased()
        }
        let scheme = components.scheme?.lowercased() ?? "http"
        components.scheme = scheme
        components.host = components.host?.lowercased()
        if components.port == nil {
            components.port = scheme == "https" ? 443 : 80
        }
        components.user = nil
        components.password = nil
        components.query = nil
        components.fragment = nil
        while components.path.hasSuffix("/") {
            components.path.removeLast()
        }
        return components.string ?? baseURL.absoluteString.lowercased()
    }

    /// The cached certification while it is fresh, and no older than `maxAge` when given.
    func certification(of ref: SeerrTitleRef, server: String, maxAge: TimeInterval? = nil) -> SeerrCertification? {
        guard let entry = entries[Key(server: server, ref: ref)] else { return nil }
        let age = now().timeIntervalSince(entry.fetchedAt)
        let lifetime = Self.isKnown(entry.certification) ? Self.knownLifetime : Self.uncertifiedLifetime
        guard age >= 0, age < min(lifetime, maxAge ?? lifetime) else { return nil }
        return entry.certification
    }

    /// A lookup of this title failed less than `failureRetryInterval` ago: it stays hidden without asking again.
    func recentlyFailed(_ ref: SeerrTitleRef, server: String) -> Bool {
        guard let failedAt = failures[Key(server: server, ref: ref)] else { return false }
        let age = now().timeIntervalSince(failedAt)
        return age >= 0 && age < Self.failureRetryInterval
    }

    func record(_ certification: SeerrCertification, server: String) {
        let key = Key(server: server, ref: certification.ref)
        failures[key] = nil
        entries[key] = Entry(certification: certification, fetchedAt: now())
        hasUnsavedChanges = true
        saveSoon()
    }

    func recordFailure(of ref: SeerrTitleRef, server: String) {
        failures[Key(server: server, ref: ref)] = now()
    }

    /// Forgets every title of one server, or of all of them.
    func removeAll(server: String? = nil) {
        if let server {
            entries = entries.filter { $0.key.server != server }
            failures = failures.filter { $0.key.server != server }
        } else {
            entries = [:]
            failures = [:]
        }
        hasUnsavedChanges = true
        saveSoon()
    }

    /// Writes what changed now. Otherwise changes are written a moment after they happen, so filling a listing does
    /// not write once per title.
    func save() {
        pendingSave?.cancel()
        pendingSave = nil
        guard hasUnsavedChanges, let fileURL else { return }
        hasUnsavedChanges = false
        let records = entries
            .sorted { $0.value.fetchedAt > $1.value.fetchedAt }
            .prefix(max(capacity, 0))
            .map { key, entry in
                Record(
                    server: key.server,
                    kind: key.ref.kind,
                    tmdbID: key.ref.tmdbID,
                    isAdult: entry.certification.isAdult,
                    usCertifications: entry.certification.usCertifications,
                    fetchedAt: entry.fetchedAt,
                )
            }
        guard let data = try? JSONEncoder().encode(Array(records)) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    private func saveSoon() {
        guard hasUnsavedChanges, fileURL != nil, pendingSave == nil else { return }
        pendingSave = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            self.save()
        }
    }

    private static func isKnown(_ certification: SeerrCertification) -> Bool {
        certification.isAdult || !certification.usCertifications.isEmpty
    }

    // MARK: - Persistence

    private struct Record: Codable {
        let server: String
        let kind: SeerrTitleRef.Kind
        let tmdbID: Int
        let isAdult: Bool
        let usCertifications: [String]
        let fetchedAt: Date
    }

    private static func load(from fileURL: URL?) -> [Key: Entry] {
        guard let fileURL,
              let data = try? Data(contentsOf: fileURL),
              let records = try? JSONDecoder().decode([Record].self, from: data)
        else { return [:] }
        var entries: [Key: Entry] = [:]
        for record in records where !record.server.isEmpty {
            let ref = SeerrTitleRef(kind: record.kind, tmdbID: record.tmdbID)
            entries[Key(server: record.server, ref: ref)] = Entry(
                certification: SeerrCertification(
                    ref: ref,
                    isAdult: record.isAdult,
                    usCertifications: record.usCertifications,
                ),
                fetchedAt: record.fetchedAt,
            )
        }
        return entries
    }
}
