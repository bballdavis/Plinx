import Foundation

final class SeerrNetworkClient {
    /// The session of a client built without a profile's `SeerrConnection`: the dormant upstream Seerr screens and the
    /// Home trending loader. Ephemeral, with no cookie storage, so no Seerr request reads or writes
    /// `HTTPCookieStorage.shared`, and a Seerr sign-in an earlier build left there is never sent. Seerr refuses these
    /// unauthenticated calls; only `SeerrProfileSession` signs in.
    static let detachedSession: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: configuration)
    }()

    private let session: URLSession
    private let connection: SeerrConnection?
    private let baseURL: URL

    init(baseURL: URL, session: URLSession = SeerrNetworkClient.detachedSession) {
        self.baseURL = baseURL
        self.session = session
        connection = nil
    }

    /// A profile's own connection (`SeerrProfileSession`): requests fail with `SeerrSessionError.ended` once it closes.
    init(baseURL: URL, connection: SeerrConnection) {
        self.baseURL = baseURL
        session = connection.session
        self.connection = connection
    }

    private func perform(_ request: URLRequest, whileClosing: Bool) async throws -> (Data, URLResponse) {
        if let connection {
            return try await connection.data(for: request, whileClosing: whileClosing)
        }
        return try await session.data(for: request)
    }

    func request<Response: Decodable>(
        path: String,
        method: String = "GET",
        queryItems: [URLQueryItem]? = nil,
    ) async throws -> Response {
        try await request(
            path: path,
            method: method,
            queryItems: queryItems,
            body: Never?.none,
        )
    }

    func request<Response: Decodable>(
        path: String,
        method: String = "GET",
        queryItems: [URLQueryItem]? = nil,
        body: (some Encodable)? = nil,
    ) async throws -> Response {
        let request = try buildRequest(
            path: path,
            queryItems: queryItems,
            method: method,
            body: body,
        )

        let (data, response) = try await perform(request, whileClosing: false)
        try validateResponse(response)

        do {
            return try JSONDecoder().decode(Response.self, from: data)
        } catch {
            throw SeerrAPIError.decodingFailed(error)
        }
    }

    /// - Parameter whileClosing: Sent even once the profile's connection began closing: only the logout.
    func send(
        path: String,
        method: String = "GET",
        queryItems: [URLQueryItem]? = nil,
        whileClosing: Bool = false,
    ) async throws {
        try await send(
            path: path,
            method: method,
            queryItems: queryItems,
            body: Never?.none,
            whileClosing: whileClosing,
        )
    }

    func send(
        path: String,
        method: String = "GET",
        queryItems: [URLQueryItem]? = nil,
        body: (some Encodable)? = nil,
        whileClosing: Bool = false,
    ) async throws {
        let request = try buildRequest(
            path: path,
            queryItems: queryItems,
            method: method,
            body: body,
        )

        let (_, response) = try await perform(request, whileClosing: whileClosing)
        try validateResponse(response)
    }

    private func buildRequest(
        path: String,
        queryItems: [URLQueryItem]?,
        method: String,
        body: (some Encodable)?,
    ) throws -> URLRequest {
        let cleanedPath = path.hasPrefix("/") ? String(path.dropFirst()) : path
        let apiBase = baseURL.appendingPathComponent("api/v1")
        let url = apiBase.appendingPathComponent(cleanedPath)
        let resolvedURL = try resolveURL(url, queryItems: queryItems)

        var request = URLRequest(url: resolvedURL)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        if let body {
            request.httpBody = try JSONEncoder().encode(body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        return request
    }

    private func resolveURL(_ url: URL, queryItems: [URLQueryItem]?) throws -> URL {
        guard let queryItems, !queryItems.isEmpty else {
            return url
        }

        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            throw SeerrAPIError.invalidURL
        }

        // Seerr's request validator rejects reserved characters such as `;`, `:` or `+` left raw in a query value,
        // which URLComponents does not encode.
        components.percentEncodedQueryItems = queryItems.map { item in
            URLQueryItem(
                name: Self.percentEncoded(item.name),
                value: item.value.map(Self.percentEncoded),
            )
        }

        guard let resolvedURL = components.url else {
            throw SeerrAPIError.invalidURL
        }

        return resolvedURL
    }

    private static let queryValueAllowed = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~",
    )

    private static func percentEncoded(_ string: String) -> String {
        string.addingPercentEncoding(withAllowedCharacters: queryValueAllowed) ?? string
    }

    private func validateResponse(_ response: URLResponse) throws {
        guard let httpResponse = response as? HTTPURLResponse else {
            throw SeerrAPIError.requestFailed(statusCode: -1)
        }
        guard 200 ..< 300 ~= httpResponse.statusCode else {
            throw SeerrAPIError.requestFailed(statusCode: httpResponse.statusCode)
        }
    }
}
