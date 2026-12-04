import SwiftUI
import PlinxUI

struct DownloadsStorageSummaryView: View {
    let summary: DownloadStorageSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("downloads.storage.title")
                .font(.cardTitle)
                .foregroundStyle(.textPrimary)

            usageBar

            VStack(alignment: .leading, spacing: 2) {
                Text("downloads.storage.downloads \(formattedBytes(summary.downloadsBytes))")
                Text(
                    "downloads.storage.device \(formattedBytes(summary.usedBytes)) \(formattedBytes(summary.totalBytes))",
                )
            }
            .font(.facts)
            .foregroundStyle(.textSecondary)
        }
        .padding(.vertical, 4)
    }

    /// Downloads drawn over the rest of the used space, both on the device capacity.
    private var usageBar: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Color.progressTrack
                Color.progressBuffered
                    .frame(width: proxy.size.width * fraction(of: summary.usedBytes))
                Color.progressFill
                    .frame(width: proxy.size.width * fraction(of: summary.downloadsBytes))
            }
            .clipShape(Capsule())
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }

    private func fraction(of bytes: Int64) -> CGFloat {
        guard summary.totalBytes > 0 else { return 0 }
        return min(max(CGFloat(bytes) / CGFloat(summary.totalBytes), 0), 1)
    }
}

private func formattedBytes(_ value: Int64) -> String {
    ByteCountFormatter.string(fromByteCount: value, countStyle: .file)
}
