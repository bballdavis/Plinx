import Foundation
@testable import Plinx
import Testing

@MainActor
struct SeerrCertificationStoreTests {
    private static let server = SeerrCertificationStore.serverKey(for: URL(string: "http://seerr.local:5055")!)

    private func temporaryFile() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("SeerrCertifications-\(UUID().uuidString).json")
    }

    @Test func `certifications are kept between launches as rating text only`() throws {
        let file = temporaryFile()
        defer { try? FileManager.default.removeItem(at: file) }
        let store = SeerrCertificationStore(fileURL: file)
        let certification = SeerrCertification(ref: .movie(42), isAdult: false, usCertifications: ["PG", "PG-13"])
        store.record(certification, server: Self.server)
        store.save()

        let reloaded = SeerrCertificationStore(fileURL: file)
        #expect(reloaded.certification(of: .movie(42), server: Self.server) == certification)
        #expect(reloaded.certification(of: .tv(42), server: Self.server) == nil, "Movies and shows are kept apart")
        let other = SeerrCertificationStore.serverKey(for: URL(string: "http://other.local:5055")!)
        #expect(reloaded.certification(of: .movie(42), server: other) == nil, "Servers are kept apart")

        let records = try #require(
            JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [[String: Any]],
        )
        #expect(Set(records.flatMap(\.keys)) == ["server", "kind", "tmdbID", "isAdult", "usCertifications", "fetchedAt"])
    }

    @Test func `failures are kept in memory only and expire after thirty seconds`() {
        var now = Date(timeIntervalSince1970: 1_800_000_000)
        let store = SeerrCertificationStore(fileURL: nil, now: { now })
        store.recordFailure(of: .movie(1), server: Self.server)
        #expect(store.recentlyFailed(.movie(1), server: Self.server))
        now += SeerrCertificationStore.failureRetryInterval
        #expect(!store.recentlyFailed(.movie(1), server: Self.server))
    }

    @Test func `only the most recent entries are kept`() {
        let file = temporaryFile()
        defer { try? FileManager.default.removeItem(at: file) }
        var now = Date(timeIntervalSince1970: 1_800_000_000)
        let store = SeerrCertificationStore(fileURL: file, now: { now })
        store.capacity = 2
        for id in 1 ... 3 {
            store.record(SeerrCertification(ref: .movie(id), isAdult: false, usCertifications: ["G"]), server: Self.server)
            now += 1
        }
        store.save()
        let reloaded = SeerrCertificationStore(fileURL: file, now: { now })
        #expect(reloaded.certification(of: .movie(1), server: Self.server) == nil)
        #expect(reloaded.certification(of: .movie(3), server: Self.server) != nil)
    }

    @Test func `a server is named by its scheme, host, port and path`() {
        let key = SeerrCertificationStore.serverKey
        #expect(key(URL(string: "HTTP://Seerr.Local:5055/")!) == key(URL(string: "http://seerr.local:5055")!))
        #expect(key(URL(string: "https://seerr.example")!) == key(URL(string: "https://seerr.example:443")!))
        #expect(key(URL(string: "http://host/seerr")!) != key(URL(string: "http://host/other")!))
    }
}
