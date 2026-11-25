import PlinxUI

/// How a Downloads poster uses the shared card (`PlinxMediaCard`): its radius and hairline, the downloaded badge once
/// the file is kept, and the card's progress capsule for a transfer while it runs. The poster keeps the Downloads
/// layout around it: the fixed-height artwork area, the accent outline of a running download and the status line.
enum DownloadPosterCardModel {
    /// Kept downloads show the downloaded badge; running, queued and failed ones show none, since their status line
    /// says where they are.
    static func badge(for item: DownloadItem) -> PlinxCardBadge? {
        item.status == .completed ? .downloaded : nil
    }

    /// The transfer's progress while it runs. A queued transfer, one whose length is unknown (a live transcode) and a
    /// finished or failed one draw none.
    static func progress(for item: DownloadItem) -> Double? {
        guard item.status.isActive else { return nil }
        return PlinxCardMetrics.clampedProgress(DownloadStatusText.progressValue(for: item))
    }
}
