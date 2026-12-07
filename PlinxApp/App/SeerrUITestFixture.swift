#if DEBUG
    import Foundation

    // ─────────────────────────────────────────────────────────────────────────
    // SeerrUITestFixture — a Seerr server for Debug UI tests
    // ─────────────────────────────────────────────────────────────────────────
    //
    // Compiled only in Debug builds and active only with `--ui-testing` and
    // `PLINX_UI_TEST_SEERR=fixture`, next to the sample library
    // (`PLINX_UI_TEST_MODE=demo`) and the kid flow (`PLINX_SEERR_KID_REQUESTS=1`).
    // `PLINX_UI_TEST_SEERR=fixture-admin` runs the same server, but the Seerr
    // user it links to the demo profile is an administrator, which a child's
    // link must never be: the permission review has to refuse it after a sign-in
    // that succeeds, so nothing from Seerr reaches the child.
    // The sample library's loopback server (`DemoMediaServer`) answers Seerr's
    // API with this catalog, so the app runs its real Seerr code end to end: the
    // profile's own `SeerrProfileSession` signs in with a parent-made Seerr local
    // user, and every title goes through the real `SafeSeerrCatalogService`, so
    // certification filtering runs.
    //
    // The catalog has allowed titles next to an over-ceiling title (R), an
    // unrated title (NR only) and a G movie TMDB flags adult. Requests are
    // attributed to the user whose session cookie made them, as Seerr does; the
    // seed has one pending request of another family member.
    //
    // For the unified search, "garden" finds an allowed movie to ask for, an R
    // movie, and a movie Seerr doesn't know the family has, which the sample
    // library has under the same TMDB ID (`libraryGuids(forItem:)`): search
    // must show it under Watch now only.
    //
    // Nothing here is a real credential: the local user exists only in this
    // loopback fixture.
    //
    // ─────────────────────────────────────────────────────────────────────────

    enum SeerrUITestFixture {
        static let environmentKey = "PLINX_UI_TEST_SEERR"
        static let environmentValue = "fixture"
        /// The same fixture, with the sample kid's Seerr user an administrator.
        static let administratorEnvironmentValue = "fixture-admin"
        static let version = "3.5.2"

        /// The sample family's Seerr local user, which the fixture links to the demo profile.
        static let localEmail = "sample-kid@fixture.invalid"
        static let localPassword = "fixture-only-password"
        static let kidUserID = 7
        /// Another family member, whose request kid screens must never name.
        static let otherUserID = 9
        static let seededRequestID = 50

        /// TMDB IDs of the fixture's titles, named after what the boundary must do with them under the sample
        /// library's PG and TV-PG ceilings.
        enum Title {
            static let allowedMovie = 101
            static let askedByOtherMovie = 102
            static let allowedMovies = [101, 102, 103, 104]
            static let overCeilingMovie = 201
            static let unratedMovie = 202
            static let adultMovie = 203
            static let allowedShows = [301, 303, 304, 305]
            static let overCeilingShow = 302
            /// In the sample library too, as "Hidden Gardens"; Seerr lists it as not requested and not available.
            static let inLibraryMovie = 105
            static let overCeilingSearchMovie = 204
        }

        /// The sample library item that is `Title.inLibraryMovie`.
        static let inLibraryItemID = "hidden-gardens"

        static var isActive: Bool {
            let process = ProcessInfo.processInfo
            return process.arguments.contains("--ui-testing")
                && [environmentValue, administratorEnvironmentValue].contains(process.environment[environmentKey])
        }

        /// The sample kid's Seerr user is an administrator (`administratorEnvironmentValue`).
        private static var linksAnAdministrator: Bool {
            ProcessInfo.processInfo.environment[environmentKey] == administratorEnvironmentValue
        }

        private struct Record {
            let id: Int
            let kind: String
            let name: String
            let year: Int
            let certifications: [String]
            var adult = false
            var overview = "An original sample title for testing."
        }

        private struct FixtureRequest {
            let id: Int
            let tmdbID: Int
            let kind: String
            var status: Int
            let requestedBy: Int
        }

        private static let records: [Record] = [
            Record(id: 101, kind: "movie", name: "Lantern Valley", year: 2024, certifications: ["G"],
                   overview: "A village sends a thousand lanterns into the night sky, and three friends follow one over the mountains."),
            Record(id: 102, kind: "movie", name: "Paper Kites", year: 2023, certifications: ["PG"],
                   overview: "A windy summer, a kite contest, and a rivalry that turns into a friendship."),
            Record(id: 103, kind: "movie", name: "Tidepool Friends", year: 2025, certifications: ["G"],
                   overview: "A starfish and a crab look after their small pool as the tide comes and goes."),
            Record(id: 104, kind: "movie", name: "Comet Garden", year: 2022, certifications: ["PG", "G"],
                   overview: "After a comet passes, strange glowing flowers start growing behind the school."),
            Record(id: 105, kind: "movie", name: "Hidden Gardens", year: 2023, certifications: ["G"]),
            Record(id: 201, kind: "movie", name: "Midnight Harbor", year: 2024, certifications: ["PG-13", "R"]),
            Record(id: 202, kind: "movie", name: "Quiet Field", year: 2021, certifications: ["NR"]),
            Record(id: 203, kind: "movie", name: "Velvet Room", year: 2020, certifications: ["G"], adult: true),
            Record(id: 204, kind: "movie", name: "Garden Heist", year: 2024, certifications: ["R"]),
            Record(id: 301, kind: "tv", name: "Pebble Patrol", year: 2024, certifications: ["TV-Y7"],
                   overview: "Four small rocks keep their beach tidy, one big job at a time."),
            Record(id: 302, kind: "tv", name: "Night Shift", year: 2023, certifications: ["TV-MA"]),
            Record(id: 303, kind: "tv", name: "Moss and Mo", year: 2025, certifications: ["TV-Y"],
                   overview: "A gentle forest giant and a quick little fox explore the big woods together."),
            Record(id: 304, kind: "tv", name: "Harbor Kids", year: 2022, certifications: ["TV-G"],
                   overview: "Friends in a seaside town learn the story behind every boat in the harbor."),
            Record(id: 305, kind: "tv", name: "Sky Rangers", year: 2021, certifications: ["TV-PG"],
                   overview: "A balloon crew patrols the skies above the clouds, helping wherever they land."),
        ]

        private static let lock = NSLock()
        private static var storedBaseURL: URL?
        private static var sessions: [String: Int] = [:]
        private static var requests: [FixtureRequest] = []
        private static var nextRequestID = 100

        /// The fixture's Seerr server: the sample library's loopback address, while the fixture runs.
        static var baseURL: URL? {
            lock.withLock { storedBaseURL }
        }

        /// Starts the fixture on the sample library's server and links the demo profile to the fixture's Seerr local
        /// user, as a parent would in Settings › Requests › Seerr.
        @MainActor
        static func activate(baseURL: URL, sessionManager: SessionManager, profileID: String) {
            guard isActive else { return }
            lock.withLock {
                storedBaseURL = baseURL
                sessions = [:]
                requests = [FixtureRequest(
                    id: seededRequestID,
                    tmdbID: Title.askedByOtherMovie,
                    kind: "movie",
                    status: 1,
                    requestedBy: otherUserID,
                )]
                nextRequestID = 100
            }
            try? sessionManager.seerr.localCredentials.setCredential(
                SeerrLocalCredential(email: localEmail, password: localPassword),
                forProfile: profileID,
            )
        }

        static func deactivate() {
            lock.withLock {
                storedBaseURL = nil
                sessions = [:]
                requests = []
            }
        }

        /// The external IDs the sample library gives an item while the fixture runs: Plex's `Guid` list, with the TMDB
        /// ID Seerr knows the title by. Only `inLibraryItemID` has one.
        static func libraryGuids(forItem itemID: String) -> [[String: String]]? {
            guard isActive, itemID == inLibraryItemID else { return nil }
            return [["id": "tmdb://\(Title.inLibraryMovie)"]]
        }

        // MARK: - Responses

        /// Seerr's answer to `request`, or `nil` for a path that is not Seerr's.
        static func response(for request: URLRequest) -> DemoFixtureResponse? {
            guard isActive, let url = request.url else { return nil }
            let path = url.path
            if path.hasPrefix("/imageproxy/") {
                return DemoArtwork.response(forSeerrImage: path)
            }
            guard path.hasPrefix("/api/v1/") else { return nil }
            let route = String(path.dropFirst("/api/v1/".count))
            let method = request.httpMethod?.uppercased() ?? "GET"
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            return lock.withLock { respond(route: route, method: method, query: query, request: request) }
        }

        private static func respond(
            route: String,
            method: String,
            query: [URLQueryItem],
            request: URLRequest,
        ) -> DemoFixtureResponse {
            switch (method, route) {
            case ("GET", "settings/public"):
                return json([
                    "movie4kEnabled": false, "series4kEnabled": false, "partialRequestsEnabled": false,
                    "enableSpecialEpisodes": false, "cacheImages": true, "mediaServerType": 1,
                    "localLogin": true, "newPlexLogin": false,
                ])
            case ("GET", "status"):
                return json(["version": version])
            case ("POST", "auth/local"):
                return signIn(request)
            case ("POST", "auth/plex"):
                return json(["message": "Unauthorized"], status: 401)
            default:
                break
            }

            guard let userID = sessionUser(of: request) else {
                return json(["message": "You do not have permission to access this endpoint."], status: 403)
            }
            let parts = route.split(separator: "/").map(String.init)
            switch (method, parts.first, parts.count) {
            case ("GET", "auth", _) where route == "auth/me":
                return json(user(userID))
            case ("POST", "auth", _) where route == "auth/logout":
                if let sid = cookie(of: request) {
                    sessions[sid] = nil
                }
                return json(["status": "ok"])
            case ("GET", "user", 3) where parts[2] == "quota":
                return json(quota(for: userID))
            case ("GET", "discover", 2):
                return page(listing(parts[1]), query: query)
            case ("GET", "search", 1):
                let text = query.first { $0.name == "query" }?.value?.lowercased() ?? ""
                return page(records.filter { text.isEmpty || $0.name.lowercased().contains(text) }, query: query)
            case ("GET", "movie", 2), ("GET", "tv", 2):
                guard let id = Int(parts[1]), let record = records.first(where: { $0.id == id && $0.kind == parts[0] })
                else { return json(["message": "Not found"], status: 404) }
                return json(detail(record, viewer: userID))
            case ("GET", "movie", 3), ("GET", "tv", 3):
                // More like this: every title of the kind, allowed or not, for the boundary to filter.
                return page(records.filter { $0.kind == parts[0] && String($0.id) != parts[1] }, query: query)
            case ("GET", "request", 1):
                return requestPage(query: query, viewer: userID)
            case ("POST", "request", 1):
                return createRequest(request, viewer: userID)
            case ("DELETE", "request", 2):
                guard let id = Int(parts[1]),
                      let index = requests.firstIndex(where: {
                          $0.id == id && $0.requestedBy == userID && $0.status == 1
                      })
                else { return json(["message": "Not found"], status: 404) }
                requests.remove(at: index)
                return json([:])
            default:
                return json(["message": "Not found"], status: 404)
            }
        }

        private static func signIn(_ request: URLRequest) -> DemoFixtureResponse {
            guard let body = request.httpBody,
                  let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
                  object["email"] as? String == localEmail,
                  object["password"] as? String == localPassword
            else { return json(["message": "Unauthorized"], status: 401) }
            let sid = UUID().uuidString
            sessions[sid] = kidUserID
            var response = json(user(kidUserID))
            response.headers["Set-Cookie"] = "connect.sid=\(sid); Path=/; HttpOnly"
            return response
        }

        private static func cookie(of request: URLRequest) -> String? {
            let header = request.value(forHTTPHeaderField: "Cookie") ?? ""
            return header.split(separator: ";")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .first { $0.hasPrefix("connect.sid=") }
                .map { String($0.dropFirst("connect.sid=".count)) }
        }

        private static func sessionUser(of request: URLRequest) -> Int? {
            cookie(of: request).flatMap { sessions[$0] }
        }

        private static func user(_ id: Int) -> [String: Any] {
            [
                "id": id,
                // Request only, so every request waits for a parent; or, for `fixture-admin`, an administrator the
                // permission review must refuse.
                "permissions": id == kidUserID && linksAnAdministrator
                    ? SeerrPermission.admin.rawValue
                    : SeerrPermission.request.rawValue,
                "displayName": id == kidUserID ? "Sample Kid" : "Sample Parent",
                "userType": 2,
            ]
        }

        private static func quota(for userID: Int) -> [String: Any] {
            let used = requests.filter { $0.requestedBy == userID }.count
            let restriction: [String: Any] = [
                "days": 7, "limit": 10, "used": used, "remaining": max(0, 10 - used), "restricted": used >= 10,
            ]
            return ["movie": restriction, "tv": restriction]
        }

        // MARK: - Titles

        private static func listing(_ name: String) -> [Record] {
            switch name {
            case "movies":
                [101, 201, 102, 202, 103, 203, 104].compactMap { id in records.first { $0.id == id } }
            case "tv":
                [301, 302, 303, 304, 305].compactMap { id in records.first { $0.id == id } }
            case "trending":
                [102, 301, 201, 303, 104, 302, 203, 304].compactMap { id in records.first { $0.id == id } }
            default:
                []
            }
        }

        private static func page(_ titles: [Record], query: [URLQueryItem]) -> DemoFixtureResponse {
            let pageNumber = query.first { $0.name == "page" }?.value.flatMap(Int.init) ?? 1
            return json([
                "page": pageNumber,
                "totalPages": 1,
                "totalResults": titles.count,
                "results": pageNumber == 1 ? titles.map(listingJSON) : [],
            ])
        }

        private static func listingJSON(_ record: Record) -> [String: Any] {
            var object: [String: Any] = [
                "id": record.id,
                "mediaType": record.kind,
                "overview": record.overview,
                "posterPath": "/poster-\(record.id).jpg",
                "backdropPath": "/backdrop-\(record.id).jpg",
            ]
            if record.kind == "movie" {
                object["title"] = record.name
                object["releaseDate"] = "\(record.year)-05-01"
                object["adult"] = record.adult
            } else {
                object["name"] = record.name
                object["firstAirDate"] = "\(record.year)-09-01"
            }
            if let info = mediaInfo(for: record, viewer: nil) {
                object["mediaInfo"] = info
            }
            return object
        }

        private static func detail(_ record: Record, viewer: Int) -> [String: Any] {
            var object = listingJSON(record)
            object["genres"] = [["id": 16, "name": "Animation"], ["id": 10751, "name": "Family"]]
            object["credits"] = ["cast": [
                ["id": 1, "name": "Avery North", "order": 0],
                ["id": 2, "name": "Jordan Vale", "order": 1],
            ]]
            object["mediaInfo"] = mediaInfo(for: record, viewer: viewer)
            if record.kind == "movie" {
                object["runtime"] = 92
                object["releases"] = ["results": [[
                    "iso_3166_1": "US",
                    "release_dates": record.certifications.map { ["certification": $0, "type": 3] },
                ]]]
            } else {
                object["numberOfSeasons"] = 2
                object["seasons"] = [
                    ["id": record.id * 10 + 1, "seasonNumber": 1, "episodeCount": 10],
                    ["id": record.id * 10 + 2, "seasonNumber": 2, "episodeCount": 10],
                ]
                object["contentRatings"] = ["results": record.certifications.map {
                    ["iso_3166_1": "US", "rating": $0]
                }]
            }
            return object
        }

        private static func mediaInfo(for record: Record, viewer _: Int?) -> [String: Any]? {
            let titleRequests = requests.filter { $0.tmdbID == record.id && $0.kind == record.kind }
            guard !titleRequests.isEmpty else { return nil }
            let status = titleRequests.contains { $0.status == 2 } ? 3 : 2
            return [
                "id": record.id + 1000,
                "tmdbId": record.id,
                "mediaType": record.kind,
                "status": status,
                "requests": titleRequests.map(requestJSON),
            ]
        }

        private static func requestJSON(_ request: FixtureRequest) -> [String: Any] {
            [
                "id": request.id,
                "status": request.status,
                "is4k": false,
                "type": request.kind,
                "requestedBy": ["id": request.requestedBy],
                "media": [
                    "id": request.tmdbID + 1000,
                    "tmdbId": request.tmdbID,
                    "mediaType": request.kind,
                    "status": request.status == 2 ? 3 : 2,
                ],
            ]
        }

        // MARK: - Requests

        private static func requestPage(query: [URLQueryItem], viewer: Int) -> DemoFixtureResponse {
            let requestedBy = query.first { $0.name == "requestedBy" }?.value.flatMap(Int.init)
            // Like Seerr, a user without Manage Requests or Request View sees only their own.
            guard requestedBy == nil || requestedBy == viewer else {
                return json(["message": "You do not have permission to view this user's requests."], status: 403)
            }
            let take = query.first { $0.name == "take" }?.value.flatMap(Int.init) ?? 20
            let skip = query.first { $0.name == "skip" }?.value.flatMap(Int.init) ?? 0
            let own = requests.filter { $0.requestedBy == viewer }.sorted { $0.id > $1.id }
            let slice = own.dropFirst(skip).prefix(take)
            return json([
                "pageInfo": [
                    "page": skip / max(take, 1) + 1,
                    "pages": max(1, (own.count + take - 1) / max(take, 1)),
                    "results": own.count,
                    "pageSize": take,
                ],
                "results": slice.map(requestJSON),
            ])
        }

        private static func createRequest(_ request: URLRequest, viewer: Int) -> DemoFixtureResponse {
            guard let body = request.httpBody,
                  let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
                  let tmdbID = object["mediaId"] as? Int,
                  let kind = object["mediaType"] as? String,
                  records.contains(where: { $0.id == tmdbID && $0.kind == kind })
            else { return json(["message": "Bad request"], status: 400) }
            // A kid's request never names a user, a server, a profile, a folder, tags or 4K.
            let allowedKeys: Set<String> = ["mediaId", "mediaType", "is4k", "seasons"]
            guard Set(object.keys).isSubset(of: allowedKeys), object["is4k"] as? Bool != true else {
                return json(["message": "Unexpected request options"], status: 400)
            }
            let created = FixtureRequest(
                id: nextRequestID,
                tmdbID: tmdbID,
                kind: kind,
                status: 1,
                requestedBy: viewer,
            )
            nextRequestID += 1
            requests.append(created)
            return json(requestJSON(created), status: 201)
        }

        private static func json(_ object: Any, status: Int = 200) -> DemoFixtureResponse {
            DemoFixtureResponse(
                statusCode: status,
                mimeType: "application/json",
                data: (try? JSONSerialization.data(withJSONObject: object)) ?? Data("{}".utf8),
            )
        }
    }
#endif
