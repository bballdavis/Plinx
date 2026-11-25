import Foundation
import SwiftUI

enum YoutarrRequestPresentation {
    static func label(for status: YoutarrRequestStatus) -> String {
        guard case .unknown = status else {
            return YoutarrStrings.value("youtarr.requests.status.\(status.rawValue)")
        }
        return YoutarrStrings.value("youtarr.requests.status.unknown")
    }

    static func systemImage(for status: YoutarrRequestStatus) -> String {
        switch status {
        case .pending: return "clock"
        case .approved: return "checkmark.circle"
        case .processing: return "arrow.triangle.2.circlepath"
        case .completed: return "checkmark.circle.fill"
        case .rejected: return "hand.raised.fill"
        case .failed: return "exclamationmark.triangle.fill"
        case .cancelled: return "xmark.circle"
        case .unknown: return "questionmark.circle"
        }
    }

    static func tint(for status: YoutarrRequestStatus) -> Color {
        switch status {
        case .pending: return .orange
        case .approved, .completed: return .green
        case .processing: return .blue
        case .rejected, .failed: return .red
        case .cancelled: return .secondary
        case .unknown: return .secondary
        }
    }
}

/// Orders the family's Youtarr requests for My asks: newest first.
enum YoutarrRequestListPolicy {
    static func sorted(_ requests: [YoutarrRequest]) -> [YoutarrRequest] {
        requests.sorted { requestDate($0) > requestDate($1) }
    }

    static func requestDate(_ request: YoutarrRequest) -> Date {
        parsedDate(request.createdAt) ?? .distantPast
    }

    private static func parsedDate(_ rawValue: String) -> Date? {
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractional.date(from: rawValue) {
            return date
        }
        return ISO8601DateFormatter().date(from: rawValue)
    }
}

/// The family's Youtarr video requests for My asks (`MyAsksView`), with each video's details, refreshed while the
/// list is on screen and something is still active.
@MainActor
final class YoutarrRequestsViewModel: ObservableObject {
    enum Phase: Equatable {
        case idle
        case loading
        case ready
        case failed(String)
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var requests: [YoutarrRequest] = []
    @Published private(set) var videoDetails: [String: YoutarrVideoDetail] = [:]
    @Published private(set) var isLoadingNextPage = false

    private static let pageSize = 100

    private let service: any YoutarrRequestServing
    private let videoDetailService: any YoutarrRequestVideoDetailServing
    private var nextPage = 1
    private var totalPages = 1
    private var generation = 0
    private var isVisible = false
    private var pollingTask: Task<Void, Never>?
    private var detailLoadsInFlight: Set<String> = []

    init(
        configuration: YoutarrConfiguration,
        service: (any YoutarrRequestServing)? = nil,
        videoDetailService: (any YoutarrRequestVideoDetailServing)? = nil
    ) {
        let client = YoutarrClient(configuration: configuration)
        self.service = service ?? client
        self.videoDetailService = videoDetailService ?? client
    }

    func appear() async {
        isVisible = true
        if phase == .idle {
            await reload()
        } else {
            restartPollingIfNeeded()
        }
    }

    func disappear() {
        isVisible = false
        generation &+= 1
        pollingTask?.cancel()
        pollingTask = nil
        isLoadingNextPage = false
    }

    func reload() async {
        generation &+= 1
        let operationGeneration = generation
        pollingTask?.cancel()
        pollingTask = nil
        phase = .loading
        requests = []
        nextPage = 1
        totalPages = 1
        isLoadingNextPage = false

        do {
            let loaded = try await loadVideoRequestPage(startingAt: 1)
            try Task.checkCancellation()
            guard operationGeneration == generation else { return }
            requests = YoutarrRequestListPolicy.sorted(loaded.requests)
            totalPages = loaded.totalPages
            nextPage = loaded.nextPage
            phase = .ready
            restartPollingIfNeeded()
        } catch is CancellationError {
            // Leaving the screen is intentionally silent.
        } catch {
            guard operationGeneration == generation else { return }
            phase = .failed(YoutarrExploreViewModel.message(for: error))
        }
    }

    func loadNextPageIfNeeded(after request: YoutarrRequest) async {
        guard request.id == requests.last?.id,
              !isLoadingNextPage,
              nextPage <= totalPages else {
            return
        }
        let operationGeneration = generation
        let requestedPage = nextPage
        isLoadingNextPage = true
        defer {
            if operationGeneration == generation {
                isLoadingNextPage = false
            }
        }

        do {
            let loaded = try await loadVideoRequestPage(startingAt: requestedPage)
            try Task.checkCancellation()
            guard operationGeneration == generation else { return }
            let existing = Set(requests.map(\.id))
            requests.append(contentsOf: loaded.requests.filter {
                !existing.contains($0.id)
            })
            requests = YoutarrRequestListPolicy.sorted(requests)
            totalPages = loaded.totalPages
            nextPage = loaded.nextPage
            restartPollingIfNeeded()
        } catch is CancellationError {
            // Scrolling away cancels pagination without replacing visible data.
        } catch {
            guard operationGeneration == generation else { return }
            phase = .failed(YoutarrExploreViewModel.message(for: error))
        }
    }

    private func loadVideoRequestPage(
        startingAt initialPage: Int
    ) async throws -> (requests: [YoutarrRequest], nextPage: Int, totalPages: Int) {
        var page = initialPage
        var totalPages = max(1, initialPage)

        repeat {
            let response = try await service.requests(
                page: page,
                pageSize: Self.pageSize,
                status: nil
            )
            try Task.checkCancellation()
            totalPages = boundedTotalPages(response.pagination.totalPages)
            let videoRequests = response.data.filter { $0.videoYoutubeID != nil }
            let nextPage = page + 1
            if !videoRequests.isEmpty || nextPage > totalPages {
                return (videoRequests, nextPage, totalPages)
            }
            page = nextPage
        } while page <= totalPages

        return ([], page, totalPages)
    }

    func loadVideoDetailIfNeeded(for request: YoutarrRequest) async {
        guard let youtubeID = request.videoYoutubeID else { return }
        guard videoDetails[youtubeID] == nil,
              !detailLoadsInFlight.contains(youtubeID) else {
            return
        }
        let operationGeneration = generation
        detailLoadsInFlight.insert(youtubeID)
        defer {
            detailLoadsInFlight.remove(youtubeID)
        }

        do {
            let detail = try await videoDetailService.videoDetail(youtubeID: youtubeID)
            try Task.checkCancellation()
            guard operationGeneration == generation else { return }
            videoDetails[youtubeID] = detail
        } catch {
            // Keep the safe ID and status fallback if detail enrichment is unavailable.
        }
    }

    private func restartPollingIfNeeded() {
        pollingTask?.cancel()
        pollingTask = nil
        guard YoutarrRequestPollingPolicy.shouldPoll(
            requests: requests,
            isVisible: isVisible
        ) else {
            return
        }

        let operationGeneration = generation
        pollingTask = Task { @MainActor [weak self] in
            while let self,
                  !Task.isCancelled,
                  operationGeneration == self.generation,
                  YoutarrRequestPollingPolicy.shouldPoll(
                    requests: self.requests,
                    isVisible: self.isVisible
                  ) {
                do {
                    try await Task.sleep(
                        nanoseconds: YoutarrRequestPollingPolicy.intervalNanoseconds
                    )
                    try Task.checkCancellation()
                    let response = try await self.service.requests(
                        page: 1,
                        pageSize: Self.pageSize,
                        status: nil
                    )
                    try Task.checkCancellation()
                    guard operationGeneration == self.generation,
                          self.isVisible else {
                        return
                    }
                    self.mergePolledFirstPage(response.data)
                    self.totalPages = self.boundedTotalPages(response.pagination.totalPages)
                } catch is CancellationError {
                    return
                } catch {
                    // Keep visible data and try again on the next bounded interval.
                }
            }
        }
    }

    private func mergePolledFirstPage(_ firstPage: [YoutarrRequest]) {
        let updates = Dictionary(uniqueKeysWithValues: firstPage.map { ($0.id, $0) })
        requests = requests.map { updates[$0.id] ?? $0 }
        let existing = Set(requests.map(\.id))
        requests.insert(contentsOf: firstPage.filter { !existing.contains($0.id) }, at: 0)
        requests = YoutarrRequestListPolicy.sorted(requests)
    }

    private func boundedTotalPages(_ value: Int) -> Int {
        min(max(1, value), 100)
    }
}
