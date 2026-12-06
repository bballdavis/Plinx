import PlinxUI

/// How a Downloads poster uses the shared card (`PlinxMediaCard`): its radius and hairline, and the downloaded badge
/// once the file is kept. A running transfer draws the card's progress capsule, labeled as a download rather than
/// watch progress. The poster keeps the Downloads layout around it: the artwork on the bottom edge of its row's shared
/// poster slot, the accent outline of a running download and the status line.
enum DownloadPosterCardModel {
    /// Kept downloads show the downloaded badge; running, queued and failed ones show none, since their status line
    /// says where they are.
    static func badge(for item: DownloadItem) -> PlinxCardBadge? {
        item.status == .completed ? .downloaded : nil
    }

    /// The capsule of a transfer while the server prepares it or it downloads, so a running download always shows
    /// one. Before any fraction is known (preparing at 0%, or a live transcode that sends no length) it is an empty
    /// track; the status line says what has arrived. A queued, finished or failed download draws none.
    static func transferProgress(for item: DownloadItem) -> PlinxCardProgress? {
        guard item.status == .preparing || item.status == .downloading else { return nil }
        return PlinxCardProgress(value: DownloadStatusText.progressValue(for: item) ?? 0, measure: .downloading)
    }
}
