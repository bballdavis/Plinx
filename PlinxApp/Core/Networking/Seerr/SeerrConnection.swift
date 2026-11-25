import Foundation

/// One profile activation's HTTP connection to Seerr.
///
/// Its `URLSession` comes from an ephemeral configuration, so its cookie storage lives in memory and belongs to this
/// connection alone; nothing touches `HTTPCookieStorage.shared`. A redirect to another origin is refused, so the
/// cookie only ever goes to the Seerr server.
///
/// Closing it invalidates the session and empties its cookie storage. A task created on an invalidated `URLSession`
/// raises an exception, so every request starts under a lock that closing takes too: once closing begins, requests fail
/// with `SeerrSessionError.ended` instead of reaching the session, whoever still holds a repository built on it.
final class SeerrConnection: @unchecked Sendable {
    private enum State {
        case open
        /// Only the logout may still be sent.
        case closing
        case closed
    }

    let session: URLSession
    let cookieStorage: HTTPCookieStorage?
    private let lock = NSLock()
    private var state = State.open

    /// A session of its own, built from `configuration` (see `SeerrProfileSession.makeConfiguration()`).
    init(configuration: URLSessionConfiguration) {
        cookieStorage = configuration.httpCookieStorage
        session = URLSession(configuration: configuration, delegate: SeerrSameOriginRedirects(), delegateQueue: nil)
    }

    /// An existing session, for tests that serve canned responses.
    init(session: URLSession) {
        self.session = session
        cookieStorage = session.configuration.httpCookieStorage
    }

    var isOpen: Bool {
        lock.withLock { state == .open }
    }

    /// - Parameter whileClosing: Sent even once closing has begun: the logout.
    func data(for request: URLRequest, whileClosing: Bool = false) async throws -> (Data, URLResponse) {
        let handle = TaskHandle()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                let task: URLSessionDataTask? = lock.withLock {
                    guard state == .open || (whileClosing && state == .closing) else { return nil }
                    let task = session.dataTask(with: request) { data, response, error in
                        if let error {
                            continuation.resume(throwing: error)
                        } else if let data, let response {
                            continuation.resume(returning: (data, response))
                        } else {
                            continuation.resume(throwing: URLError(.badServerResponse))
                        }
                    }
                    task.resume()
                    return task
                }
                if let task {
                    handle.set(task)
                } else {
                    continuation.resume(throwing: SeerrSessionError.ended)
                }
            }
        } onCancel: {
            handle.cancel()
        }
    }

    /// Refuses every new request but the logout.
    func beginClosing() {
        lock.withLock {
            if state == .open {
                state = .closing
            }
        }
    }

    /// Invalidates the session, cancelling what is still running, and empties its cookie storage.
    func close() {
        lock.withLock {
            guard state != .closed else { return }
            state = .closed
            session.invalidateAndCancel()
        }
        cookieStorage?.removeCookies(since: .distantPast)
    }
}

/// The task of one request, cancelled when the Swift task awaiting it is, even if that happens first.
private final class TaskHandle: @unchecked Sendable {
    private let lock = NSLock()
    private var task: URLSessionTask?
    private var isCancelled = false

    func set(_ task: URLSessionTask) {
        let cancelNow = lock.withLock {
            self.task = task
            return isCancelled
        }
        if cancelNow {
            task.cancel()
        }
    }

    func cancel() {
        let task = lock.withLock {
            isCancelled = true
            return self.task
        }
        task?.cancel()
    }
}

/// Refuses every redirect to another origin.
final nonisolated class SeerrSameOriginRedirects: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    func urlSession(
        _: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection _: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void,
    ) {
        completionHandler(Self.hasSameOrigin(task.currentRequest?.url, request.url) ? request : nil)
    }

    static func hasSameOrigin(_ lhs: URL?, _ rhs: URL?) -> Bool {
        guard let lhs, let rhs,
              let left = URLComponents(url: lhs, resolvingAgainstBaseURL: false),
              let right = URLComponents(url: rhs, resolvingAgainstBaseURL: false)
        else { return false }
        return left.scheme?.lowercased() == right.scheme?.lowercased()
            && left.host?.lowercased() == right.host?.lowercased()
            && effectivePort(left) == effectivePort(right)
    }

    private static func effectivePort(_ components: URLComponents) -> Int? {
        if let port = components.port {
            return port
        }
        switch components.scheme?.lowercased() {
        case "http": return 80
        case "https": return 443
        default: return nil
        }
    }
}
