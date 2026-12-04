import Foundation

protocol YoutarrRequestServing {
    func requests(
        page: Int,
        pageSize: Int,
        status: YoutarrRequestStatus?
    ) async throws -> YoutarrRequestsResponse

    func request(id: String) async throws -> YoutarrRequest

    func requestVideo(
        youtubeID: String,
        channelID: Int,
        idempotencyKey: UUID
    ) async throws -> YoutarrVideoRequestResponse
}

extension YoutarrClient: YoutarrRequestServing {}

protocol YoutarrRequestVideoDetailServing {
    func videoDetail(youtubeID: String) async throws -> YoutarrVideoDetail
}

extension YoutarrClient: YoutarrRequestVideoDetailServing {}

enum YoutarrRequestCapabilityPolicy {
    static func canRead(_ capabilities: YoutarrCapabilities) -> Bool {
        capabilities.features.requests
            && capabilities.scopes.contains(.requestsRead)
    }

    static func canRequestVideos(_ capabilities: YoutarrCapabilities) -> Bool {
        canRead(capabilities)
            && capabilities.scopes.contains(.videoRequest)
    }
}

enum YoutarrRequestPollingPolicy {
    static let intervalNanoseconds: UInt64 = 15_000_000_000

    static func shouldPoll(
        requests: [YoutarrRequest],
        isVisible: Bool
    ) -> Bool {
        isVisible && requests.contains(where: { $0.status.isActive })
    }
}

enum YoutarrVideoActionState: Equatable {
    case eligible
    case unavailable
    case submitting
    case requested(YoutarrRequestStatus?)
    case downloaded
    case failed(String)

    var preventsSubmission: Bool {
        switch self {
        case .eligible, .failed:
            return false
        case .unavailable, .submitting, .requested, .downloaded:
            return true
        }
    }

    /// A video's state from its request's status. A request Youtarr marked failed can be asked for again; a request
    /// without a known status is still requested.
    init(requestStatus status: YoutarrRequestStatus?) {
        if status == .failed {
            self = .failed(YoutarrStrings.value("youtarr.request.failed"))
        } else {
            self = .requested(status)
        }
    }

    /// The state Youtarr's answer to a video request leaves the video in, so Video Details, the card's state line and
    /// My asks agree. A new request is pending unless the answer says more. A duplicate points at an earlier request
    /// that may already be approved or downloading, and Youtarr may send it without the request (`request: null`), so
    /// without one its state is unknown: requested, shown as Asked, never guessed as pending. An answer Plinx does not
    /// know is a failure the child can retry, never a success.
    init(requestResponse response: YoutarrVideoRequestResponse) {
        switch response.outcome {
        case .created:
            self.init(requestStatus: response.request?.status ?? .pending)
        case .duplicate:
            self.init(requestStatus: response.request?.status)
        case .alreadyDownloaded:
            self = .downloaded
        case .unknown:
            self = .failed(YoutarrStrings.value("youtarr.request.failed"))
        }
    }

    /// Youtarr confirmed the video is requested or already downloaded.
    var isConfirmedByServer: Bool {
        switch self {
        case .requested, .downloaded:
            return true
        case .eligible, .unavailable, .submitting, .failed:
            return false
        }
    }
}
