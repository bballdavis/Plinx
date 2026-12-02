import Foundation
import Network

/// Serves bundled, original samples to the production HTTP playback/download
/// clients. The listener binds only to loopback, never the LAN or Internet.
///
/// The address never changes while the demo runs: the sample session stores
/// it as its server's only connection. iOS reclaims a listening socket while
/// its app is suspended (TN2277), so a demo left in the background would
/// otherwise come back with every request refused and the home showing
/// "Your servers did not respond." A listener that fails after it was ready
/// is opened again on the same port, and `resume()` (called whenever the app
/// returns to the foreground) reopens one that no longer accepts connections.
/// Simulators keep the socket, so only a device shows the failure.
// All mutable state is confined to queue, including Network callbacks.
final class DemoMediaServer: @unchecked Sendable {
    static let shared = DemoMediaServer()
    private let queue = DispatchQueue(label: "plinx.demo.http")
    private var listener: NWListener?
    private var connections: [UUID: NWConnection] = [:]
    private var baseURL: URL?
    /// Bumped for each listener and by `stop()`, so a replaced listener's callbacks are ignored.
    private var generation = 0
    /// Callers of `start()` waiting for the first listener to be ready. `stop()` fails them, so no caller waits
    /// forever on a listener whose callbacks it ignores.
    private var startWaiters: [(Result<URL, Error>) -> Void] = []
    /// Consecutive attempts to reopen on the demo's port; reset once a listener has stayed ready for a while, so a
    /// listener that keeps failing right after it opens stops being retried.
    private var reopenAttempts = 0
    private static let maximumReopenAttempts = 8
    private static let healthyListenerInterval: TimeInterval = 5
    /// Self-check of a listener that reports ready, which iOS can leave unable to accept connections.
    private let probeSession: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 2
        configuration.timeoutIntervalForResource = 2
        configuration.waitsForConnectivity = false
        return URLSession(configuration: configuration)
    }()
    #if DEBUG
    /// When the listener became ready; with `PLINX_UI_TEST_DEMO_SERVER_DELAY` (seconds) set, no request is answered
    /// before that delay has passed, like a family server that is slow to answer at launch (UI tests of the launch
    /// loading screen).
    private var startedAt: DispatchTime?
    private static let uiTestResponseDelay: Double? = {
        guard ProcessInfo.processInfo.arguments.contains("--ui-testing"),
              let value = ProcessInfo.processInfo.environment["PLINX_UI_TEST_DEMO_SERVER_DELAY"],
              let seconds = Double(value), seconds > 0
        else { return nil }
        return min(seconds, 14)
    }()
    #endif

    /// Starts the listener on a free loopback port, or returns the running demo's address.
    func start() async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                if let baseURL = self.baseURL {
                    self.reopenIfClosedOnQueue()
                    continuation.resume(returning: baseURL)
                    return
                }
                let isOpening = !self.startWaiters.isEmpty
                self.startWaiters.append { continuation.resume(with: $0) }
                if !isOpening {
                    self.open(port: .any)
                }
            }
        }
    }

    /// Called when the app returns to the foreground: makes sure the running demo still accepts connections at its
    /// address, reopening the listener on the same port when iOS reclaimed it during suspension. Does nothing when
    /// the demo is not running.
    func resume() {
        queue.async {
            guard self.baseURL != nil else { return }
            if self.reopenIfClosedOnQueue() { return }
            self.probeOnQueue(isRetry: false)
        }
    }

    #if DEBUG
    /// Whether a running demo has a listener in the ready state. Tests only.
    func isListeningForTesting() async -> Bool {
        await withCheckedContinuation { continuation in
            queue.async {
                if let listener = self.listener, case .ready = listener.state {
                    continuation.resume(returning: true)
                } else {
                    continuation.resume(returning: false)
                }
            }
        }
    }

    /// Closes the listener the way iOS does while the app is suspended: the demo keeps its address, but nothing
    /// accepts connections there until it reopens. Tests only.
    func simulateReclaimedListenerForTesting() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            queue.async {
                // Detach the callbacks first, so this is not seen as a failure that reopens at once.
                self.generation += 1
                self.listener?.stateUpdateHandler = nil
                self.listener?.newConnectionHandler = nil
                self.listener?.cancel()
                self.listener = nil
                continuation.resume()
            }
        }
    }
    #endif

    func stop() {
        queue.async { self.stopOnQueue() }
    }

    private func stopOnQueue() {
        generation += 1
        reopenAttempts = 0
        listener?.cancel()
        listener = nil
        baseURL = nil
        #if DEBUG
        startedAt = nil
        #endif
        for connection in connections.values { connection.cancel() }
        connections.removeAll()
        finishStart(.failure(URLError(.cancelled)))
    }

    /// The first listener could not open: its callers get the error, and nothing of the demo server remains.
    private func failFirstStart(_ error: Error) {
        let waiters = startWaiters
        startWaiters = []
        stopOnQueue()
        for waiter in waiters {
            waiter(.failure(error))
        }
    }

    private func finishStart(_ result: Result<URL, Error>) {
        let waiters = startWaiters
        startWaiters = []
        for waiter in waiters {
            waiter(result)
        }
    }

    /// Opens a listener on `port`: a free one for the first start, which reports to `startWaiters`, or the running
    /// demo's port for a reopen, whose failure schedules another attempt on the same port instead.
    private func open(port: NWEndpoint.Port) {
        generation += 1
        let generation = generation
        let isFirstStart = baseURL == nil
        let listener: NWListener
        do {
            let parameters = NWParameters.tcp
            parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: port)
            // The reclaimed socket's port can still be held for a moment.
            parameters.allowLocalEndpointReuse = true
            listener = try NWListener(using: parameters)
        } catch {
            if isFirstStart {
                failFirstStart(error)
            } else {
                scheduleReopenOnQueue()
            }
            return
        }
        self.listener = listener
        listener.stateUpdateHandler = { [weak self] state in
            guard let self, generation == self.generation else { return }
            switch state {
            case .ready:
                if self.baseURL == nil {
                    guard let port = listener.port,
                          let url = URL(string: "http://127.0.0.1:\(port.rawValue)") else {
                        self.stopOnQueue()
                        return
                    }
                    self.baseURL = url
                    #if DEBUG
                    self.startedAt = .now()
                    #endif
                }
                if let baseURL = self.baseURL {
                    self.finishStart(.success(baseURL))
                }
                self.queue.asyncAfter(deadline: .now() + Self.healthyListenerInterval) {
                    guard generation == self.generation else { return }
                    self.reopenAttempts = 0
                }
            case let .failed(error):
                if isFirstStart {
                    self.failFirstStart(error)
                } else {
                    // The running demo lost its socket: open it again where the session expects it.
                    listener.cancel()
                    if self.listener === listener { self.listener = nil }
                    self.scheduleReopenOnQueue()
                }
            default:
                break
            }
        }
        listener.newConnectionHandler = { [weak self] connection in
            guard let self, generation == self.generation else { connection.cancel(); return }
            guard self.connections.count < 32 else { connection.cancel(); return }
            let id = UUID()
            self.connections[id] = connection
            connection.stateUpdateHandler = { state in
                if case .failed = state { self.close(id) }
                if case .cancelled = state { self.connections[id] = nil }
            }
            connection.start(queue: self.queue)
            self.receive(connection, id: id, buffer: Data())
            self.queue.asyncAfter(deadline: .now() + 15) { self.close(id) }
        }
        listener.start(queue: queue)
    }

    /// Reopens the running demo's listener when there is none or it failed. Returns whether it reopened.
    @discardableResult
    private func reopenIfClosedOnQueue() -> Bool {
        guard baseURL != nil else { return false }
        if let listener {
            switch listener.state {
            case .failed, .cancelled:
                break
            default:
                return false
            }
        }
        reopenAttempts = 0
        reopenOnQueue()
        return true
    }

    private func reopenOnQueue() {
        guard let baseURL, let rawPort = baseURL.port.flatMap(UInt16.init(exactly:)),
              let port = NWEndpoint.Port(rawValue: rawPort) else { return }
        if let listener {
            listener.stateUpdateHandler = nil
            listener.newConnectionHandler = nil
            listener.cancel()
            self.listener = nil
        }
        open(port: port)
    }

    private func scheduleReopenOnQueue() {
        guard baseURL != nil, reopenAttempts < Self.maximumReopenAttempts else { return }
        reopenAttempts += 1
        let generation = generation
        let delay = min(0.1 * pow(2, Double(reopenAttempts - 1)), 3)
        queue.asyncAfter(deadline: .now() + delay) {
            guard generation == self.generation else { return }
            self.reopenOnQueue()
        }
    }

    /// A listener can report ready after iOS reclaimed its socket. Asks it for something it serves. A refused
    /// connection means nothing listens there, so the listener is replaced on the same port at once; any other
    /// failure (a timeout, or a busy server turning the connection away) is checked once more before replacing a
    /// listener that may be serving playback.
    private func probeOnQueue(isRetry: Bool) {
        guard let baseURL else { return }
        let generation = generation
        var request = URLRequest(url: baseURL.appendingPathComponent("/"))
        request.httpMethod = "HEAD"
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        probeSession.dataTask(with: request) { [weak self] _, response, error in
            guard let self else { return }
            let isRefused = (error as? URLError)?.code == .cannotConnectToHost
            self.queue.async {
                guard generation == self.generation, self.baseURL == baseURL, response == nil else { return }
                if isRefused || isRetry {
                    self.reopenAttempts = 0
                    self.reopenOnQueue()
                } else {
                    self.queue.asyncAfter(deadline: .now() + 0.5) {
                        guard generation == self.generation else { return }
                        self.probeOnQueue(isRetry: true)
                    }
                }
            }
        }.resume()
    }

    private func close(_ id: UUID) {
        connections.removeValue(forKey: id)?.cancel()
    }

    private func receive(_ connection: NWConnection, id: UUID, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16_384) { data, _, complete, error in
            var buffer = buffer
            if let data { buffer.append(data) }
            guard buffer.count <= 65_536 else { self.close(id); return }
            if let boundary = buffer.range(of: Data("\r\n\r\n".utf8)),
               let head = String(data: buffer[..<boundary.lowerBound], encoding: .utf8) {
                let length = head.components(separatedBy: "\r\n").first(where: { $0.lowercased().hasPrefix("content-length:") })
                    .flatMap { Int($0.dropFirst("content-length:".count).trimmingCharacters(in: .whitespaces)) } ?? 0
                guard length >= 0, length <= 32_768 else { self.close(id); return }
                if buffer.count >= boundary.upperBound + length {
                    self.respond(connection, id: id, header: buffer)
                } else if complete || error != nil {
                    self.close(id)
                } else {
                    self.receive(connection, id: id, buffer: buffer)
                }
            } else if complete || error != nil {
                self.close(id)
            } else {
                self.receive(connection, id: id, buffer: buffer)
            }
        }
    }

    private func respond(_ connection: NWConnection, id: UUID, header: Data) {
        guard let baseURL, let text = String(data: header, encoding: .utf8) else { close(id); return }
        guard let boundary = text.range(of: "\r\n\r\n") else { close(id); return }
        let lines = String(text[..<boundary.lowerBound]).components(separatedBy: "\r\n")
        let first = lines.first?.split(separator: " ") ?? []
        guard first.count == 3, first[1].hasPrefix("/"), !first[1].hasPrefix("//"),
              let url = URL(string: String(first[1]), relativeTo: baseURL)?.absoluteURL,
              url.host == "127.0.0.1" else { close(id); return }
        var request = URLRequest(url: url)
        request.httpMethod = String(first[0])
        for line in lines.dropFirst() {
            guard let colon = line.firstIndex(of: ":") else { continue }
            request.setValue(String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespaces),
                             forHTTPHeaderField: String(line[..<colon]))
        }
        if let boundary = header.range(of: Data("\r\n\r\n".utf8)) {
            request.httpBody = header.subdata(in: boundary.upperBound..<header.count)
        }
        let response = DemoFixtureCatalog.response(for: request)
        let payload = DemoHTTPResponse.encode(response, request: request)
        #if DEBUG
        if let delay = Self.uiTestResponseDelay, let startedAt {
            let answerAt = startedAt + delay
            if answerAt > .now() {
                queue.asyncAfter(deadline: answerAt) {
                    connection.send(content: payload, completion: .contentProcessed { _ in self.close(id) })
                }
                return
            }
        }
        #endif
        connection.send(content: payload, completion: .contentProcessed { _ in self.close(id) })
    }
}

enum DemoHTTPResponse {
    /// AV/FFmpeg clients seek with byte ranges; downloads use the same bytes
    /// without a Range header. Invalid or multipart ranges fail closed.
    static func encode(_ response: DemoFixtureResponse, request: URLRequest) -> Data {
        var status = response.statusCode
        var body = response.data
        var headers = ["Content-Type": response.mimeType, "Cache-Control": "no-store", "Connection": "close"]
        if response.mimeType == "video/mp4", status == 200 {
            headers["Accept-Ranges"] = "bytes"
            if let range = request.value(forHTTPHeaderField: "Range") {
                if let bounds = byteRange(range, count: body.count) {
                    headers["Content-Range"] = "bytes \(bounds.lowerBound)-\(bounds.upperBound)/\(body.count)"
                    body = body.subdata(in: bounds.lowerBound..<(bounds.upperBound + 1))
                    status = 206
                } else {
                    headers["Content-Range"] = "bytes */\(body.count)"
                    body = Data()
                    status = 416
                }
            }
        }
        for (name, value) in response.headers {
            headers[name] = value
        }
        headers["Content-Length"] = String(body.count)
        let reason = [
            200: "OK", 201: "Created", 206: "Partial Content", 400: "Bad Request", 401: "Unauthorized",
            403: "Forbidden", 404: "Not Found", 416: "Range Not Satisfiable",
        ][status] ?? "Error"
        let head = "HTTP/1.1 \(status) \(reason)\r\n" + headers.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)\r\n" }.joined() + "\r\n"
        var result = Data(head.utf8)
        if request.httpMethod != "HEAD" { result.append(body) }
        return result
    }

    static func byteRange(_ value: String, count: Int) -> ClosedRange<Int>? {
        guard count > 0, value.hasPrefix("bytes=") else { return nil }
        let parts = value.dropFirst(6).split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 2 else { return nil }
        if parts[0].isEmpty {
            guard let suffix = Int(parts[1]), suffix > 0 else { return nil }
            return max(0, count - suffix)...(count - 1)
        }
        guard let start = Int(parts[0]), start >= 0, start < count else { return nil }
        let end: Int
        if parts[1].isEmpty { end = count - 1 }
        else {
            guard let requestedEnd = Int(parts[1]), requestedEnd >= start else { return nil }
            end = min(requestedEnd, count - 1)
        }
        return start...end
    }
}
