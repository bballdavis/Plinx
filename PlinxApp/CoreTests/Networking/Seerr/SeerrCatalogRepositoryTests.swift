import Foundation
@testable import Plinx
import Testing

private let seerrBaseURL = URL(string: "http://seerr.test:5055")!

private let seerrPublicSettings = """
{"movie4kEnabled":false,"series4kEnabled":false,"partialRequestsEnabled":true,"enableSpecialEpisodes":false,\
"cacheImages":true,"mediaServerType":1,"localLogin":true,"newPlexLogin":false}
"""

@MainActor
struct SeerrCatalogRepositoryTests {
    private static let userID = 7

    private func repository(
        _ stub: HTTPStub,
        instance: SeerrInstance? = nil,
        hint: String? = nil,
    ) -> SeerrCatalogRepository {
        SeerrCatalogRepository(
            baseURL: seerrBaseURL,
            connection: SeerrConnection(session: stub.session),
            currentUserID: Self.userID,
            instance: instance,
            movieCertificationHint: { hint },
        )
    }

    private static func instance(cacheImages: Bool, specials: Bool = false) -> SeerrInstance {
        SeerrInstance(
            version: "3.4.0",
            mediaServerType: .plex,
            cacheImages: cacheImages,
            localLogin: false,
            newPlexLogin: false,
            partialRequestsEnabled: true,
            enableSpecialEpisodes: specials,
        )
    }

    private static func jsonBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try #require(request.httpBody)
        return try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    // MARK: - Certifications

    @Test func `a movie certification is every US certification across its release types`() async throws {
        let stub = HTTPStub { _ in
            .json("""
            {"id":42,"title":"Robots","adult":false,"releases":{"results":[
              {"iso_3166_1":"GB","release_dates":[{"certification":"12A","type":3}]},
              {"iso_3166_1":"US","release_dates":[
                {"certification":"PG","type":3,"release_date":"2024-01-01T00:00:00.000Z","note":"","iso_639_1":""},
                {"certification":"","type":4},
                {"certification":"PG-13","type":5}]}]}}
            """)
        }
        let certification = try await repository(stub).certification(of: .movie(42))
        #expect(stub.requests.first?.url?.path == "/api/v1/movie/42")
        #expect(certification == SeerrCertification(ref: .movie(42), isAdult: false, usCertifications: ["PG", "PG-13"]))
    }

    @Test func `the adult flag of a movie is read`() async throws {
        let stub = HTTPStub { _ in
            .json("""
            {"id":43,"title":"X","adult":true,"releases":{"results":[\
            {"iso_3166_1":"US","release_dates":[{"certification":"G","type":3}]}]}}
            """)
        }
        let certification = try await repository(stub).certification(of: .movie(43))
        #expect(certification.isAdult)
    }

    @Test func `a movie certified only in other countries has no certification`() async throws {
        let stub = HTTPStub { _ in
            .json("""
            {"id":44,"title":"Abroad","adult":false,"releases":{"results":[\
            {"iso_3166_1":"DE","release_dates":[{"certification":"6","type":3}]}]}}
            """)
        }
        let certification = try await repository(stub).certification(of: .movie(44))
        #expect(certification.usCertifications.isEmpty)
    }

    @Test func `a movie without release dates has no certification`() async throws {
        let stub = HTTPStub { _ in .json(#"{"id":45,"title":"Old Seerr"}"#) }
        let certification = try await repository(stub).certification(of: .movie(45))
        #expect(certification == SeerrCertification(ref: .movie(45), isAdult: false, usCertifications: []))
    }

    @Test func `a show certification is its US content rating`() async throws {
        let stub = HTTPStub { _ in
            .json("""
            {"id":7,"name":"Show","contentRatings":{"results":[\
            {"iso_3166_1":"DE","rating":"12"},{"iso_3166_1":"US","rating":"TV-Y7"}]}}
            """)
        }
        let certification = try await repository(stub).certification(of: .tv(7))
        #expect(stub.requests.first?.url?.path == "/api/v1/tv/7")
        #expect(certification == SeerrCertification(ref: .tv(7), isAdult: false, usCertifications: ["TV-Y7"]))
    }

    @Test func `another title never stands for the one asked for`() async throws {
        let stub = HTTPStub { _ in .json(#"{"id":99,"title":"Other","adult":false}"#) }
        let catalog = repository(stub)
        await #expect(throws: (any Error).self) {
            _ = try await catalog.certification(of: .movie(42))
        }
    }

    // MARK: - Listings

    @Test func `listings drop people and never name who else asked`() async throws {
        let stub = HTTPStub { _ in
            .json("""
            {"page":1,"totalPages":2,"totalResults":30,"results":[
              {"id":1,"mediaType":"movie","title":"Robots","releaseDate":"2024-05-01","adult":false,"posterPath":"/p.jpg",
               "mediaInfo":{"id":10,"status":2,"requests":[
                 {"id":100,"status":1,"requestedBy":{"id":7,"displayName":"Mia"}},
                 {"id":101,"status":1,"requestedBy":{"id":99,"displayName":"Sibling"}}]}},
              {"id":2,"mediaType":"tv","name":"Bluey","firstAirDate":"2018-10-01"},
              {"id":3,"mediaType":"person","name":"An Actor"}]}
            """)
        }
        let page = try await repository(stub).search(query: "robots", page: 1)
        #expect(stub.requests.first?.url?.path == "/api/v1/search")
        #expect(page.titles.map(\.ref) == [.movie(1), .tv(2)])
        #expect(page.titles.map(\.name) == ["Robots", "Bluey"])
        #expect(page.titles.map(\.year) == [2024, 2018])
        #expect(page.titles[0].isAdult == false)
        #expect(page.titles[0].availability == .pending)
        #expect(page.titles[0].requests.map(\.isMine) == [true, false])
        #expect(page.totalPages == 2)
    }

    @Test func `the movie rows ask Seerr for US certifications up to the ceiling`() async throws {
        let stub = HTTPStub { _ in .json(#"{"page":1,"totalPages":1,"totalResults":0,"results":[]}"#) }
        _ = try await repository(stub, hint: "PG").discover(.popularMovies, page: 1)
        _ = try await repository(stub, hint: "PG").discover(.popularShows, page: 1)
        let movies = try #require(stub.requests.first?.url)
        #expect(movies.path == "/api/v1/discover/movies")
        #expect(movies.query?.contains("certificationCountry=US") == true)
        #expect(movies.query?.contains("certificationLte=PG") == true)
        let shows = try #require(stub.requests.last?.url)
        #expect(shows.path == "/api/v1/discover/tv")
        #expect(shows.query?.contains("certification") == false)
    }

    // MARK: - Requests

    @Test func `own requests ask Seerr for the signed-in user only`() async throws {
        let stub = HTTPStub { _ in
            .json("""
            {"pageInfo":{"page":2,"pages":3,"results":45},"results":[
              {"id":5,"status":1,"type":"movie","requestedBy":{"id":7},
               "media":{"id":1,"tmdbId":42,"mediaType":"movie","status":2}},
              {"id":6,"status":2,"type":"tv","requestedBy":{"id":99},
               "media":{"id":2,"tmdbId":7,"mediaType":"tv","status":3}}]}
            """)
        }
        let page = try await repository(stub).myRequests(page: 2)
        let url = try #require(stub.requests.first?.url)
        #expect(url.path == "/api/v1/request")
        #expect(url.query?.contains("requestedBy=7") == true)
        #expect(url.query?.contains("skip=20") == true)
        #expect(page.asks.map(\.ref) == [.movie(42), .tv(7)])
        #expect(page.asks.map(\.isMine) == [true, false])
        #expect(page.pages == 3)
    }

    @Test func `a movie is asked for with its title only`() async throws {
        let stub = HTTPStub { _ in .json(#"{"id":12,"status":1}"#) }
        let receipt = try await repository(stub).ask(SeerrKidRequest(title: .movie(42)))
        #expect(receipt == SeerrRequestReceipt(requestID: 12, status: .pending))
        let request = try #require(stub.requests.first)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.path == "/api/v1/request")
        let body = try Self.jsonBody(request)
        #expect(Set(body.keys) == ["mediaId", "mediaType", "is4k"])
        #expect(body["mediaId"] as? Int == 42)
        #expect(body["mediaType"] as? String == "movie")
        #expect(body["is4k"] as? Bool == false)
    }

    @Test func `a show is asked for whole with every season not yet available or requested`() async throws {
        let stub = HTTPStub { request in
            switch request.url?.path {
            case "/api/v1/tv/7":
                .json("""
                {"id":7,"name":"Show","seasons":[
                  {"id":70,"seasonNumber":0},{"id":71,"seasonNumber":1},{"id":72,"seasonNumber":2},{"id":73,"seasonNumber":3}],
                 "mediaInfo":{"id":2,"status":4,"seasons":[{"id":1,"seasonNumber":1,"status":5}],
                   "requests":[{"id":8,"status":1,"is4k":false,"seasons":[{"id":1,"seasonNumber":2,"status":1}]}]}}
                """)
            case "/api/v1/settings/public":
                .json(seerrPublicSettings)
            case "/api/v1/status":
                .json(#"{"version":"3.4.1"}"#)
            case "/api/v1/request":
                .json(#"{"id":13,"status":1}"#)
            default:
                .status(404)
            }
        }
        _ = try await repository(stub).ask(SeerrKidRequest(title: .tv(7)))
        let post = try #require(stub.requests.first { $0.httpMethod == "POST" })
        let body = try Self.jsonBody(post)
        #expect(Set(body.keys) == ["mediaId", "mediaType", "is4k", "seasons"])
        #expect(body["mediaType"] as? String == "tv")
        #expect(body["is4k"] as? Bool == false)
        #expect(body["seasons"] as? [Int] == [3], "Season 1 is available, 2 already asked for, and specials are off")
    }

    @Test func `specials are asked for only when Seerr shows special episodes`() async throws {
        let stub = HTTPStub { request in
            switch request.url?.path {
            case "/api/v1/tv/7":
                .json(#"{"id":7,"name":"Show","seasons":[{"id":70,"seasonNumber":0},{"id":71,"seasonNumber":1}]}"#)
            case "/api/v1/request":
                .json(#"{"id":14,"status":1}"#)
            default:
                .status(404)
            }
        }
        _ = try await repository(stub, instance: Self.instance(cacheImages: false, specials: true))
            .ask(SeerrKidRequest(title: .tv(7)))
        let post = try #require(stub.requests.first { $0.httpMethod == "POST" })
        #expect(try Self.jsonBody(post)["seasons"] as? [Int] == [0, 1])
    }

    // MARK: - Server and artwork

    @Test func `the instance reads the settings Plinx depends on`() async throws {
        let stub = HTTPStub { request in
            switch request.url?.path {
            case "/api/v1/settings/public": .json(seerrPublicSettings)
            case "/api/v1/status": .json(#"{"version":"3.4.0","commitTag":"abc"}"#)
            default: .status(404)
            }
        }
        let instance = try await repository(stub).instance()
        #expect(instance.mediaServerType == .plex)
        #expect(instance.cacheImages)
        #expect(instance.localLogin)
        #expect(!instance.newPlexLogin)
        #expect(instance.isSupportedVersion)
    }

    @Test(arguments: [
        ("3.4.0", true), ("3.5.2", true), ("v3.4.1", true), ("4.0.0-beta.1", true), ("3.3.9", false),
        ("2.7.3", false), ("1.33.2", false), ("develop", false), ("", false),
    ])
    func `only recent Seerr versions are supported`(version: String, supported: Bool) {
        let instance = SeerrInstance(
            version: version,
            mediaServerType: .plex,
            cacheImages: false,
            localLogin: false,
            newPlexLogin: false,
            partialRequestsEnabled: true,
            enableSpecialEpisodes: false,
        )
        #expect(instance.isSupportedVersion == supported)
    }

    @Test func `artwork loads only through the image proxy of Seerr itself`() throws {
        let stub = HTTPStub()
        let caching = repository(stub, instance: Self.instance(cacheImages: true))
        let url = try #require(caching.artworkURL(path: "/abc123.jpg", width: 300))
        #expect(url.absoluteString == "http://seerr.test:5055/imageproxy/tmdb/t/p/w342/abc123.jpg")
        #expect(caching.artworkURL(path: "/abc123.jpg", width: nil)?.lastPathComponent == "abc123.jpg")
        #expect(caching.artworkURL(path: "https://image.tmdb.org/t/p/w500/abc.jpg", width: 300) == nil)
        #expect(caching.artworkURL(path: "/../settings", width: 300) == nil)
        #expect(caching.artworkURL(path: "/a/b.jpg", width: 300) == nil)

        let notCaching = repository(stub, instance: Self.instance(cacheImages: false))
        #expect(notCaching.artworkURL(path: "/abc123.jpg", width: 300) == nil, "The proxy answers 404 without caching")
        #expect(repository(stub).artworkURL(path: "/abc123.jpg", width: 300) == nil, "Unknown until the instance is read")
    }
}
