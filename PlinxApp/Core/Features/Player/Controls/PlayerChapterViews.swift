import SwiftUI
import PlinxUI

extension MediaChapter {
    var displayTitle: String {
        title.isEmpty ? String(localized: "player.chapters.number \(index)") : title
    }

    var startTimeText: String {
        playerTimestampText(startTime)
    }

    func accessibilityDescription(totalCount: Int, isCurrent: Bool) -> String {
        if isCurrent {
            return String(
                localized: "player.chapters.accessibility.current \(index) \(totalCount) \(startTimeText)",
            )
        }
        return String(
            localized: "player.chapters.accessibility \(index) \(totalCount) \(startTimeText)",
        )
    }
}

struct PlayerChapterArtworkView: View {
    @Environment(MediaServices.self) private var services: MediaServices?

    var artworkPath: String?
    var width: Int
    var height: Int

    @State private var resource: ArtworkResource?

    var body: some View {
        Group {
            if let resource {
                ArtworkResourceView(resource: resource)
            } else {
                // The card's placeholder, while the thumbnail loads and when there is none.
                PlinxCardArtworkPlaceholder(systemImage: "film")
            }
        }
        .clipped()
        .task(id: loadID) {
            await loadArtwork()
        }
    }

    private var loadID: String {
        "\(artworkPath ?? "")|\(width)x\(height)"
    }

    private func loadArtwork() async {
        resource = nil
        guard let artworkPath, let services else { return }

        do {
            let loadedResource = try await services.artwork.artwork(
                path: artworkPath,
                width: width,
                height: height,
            )
            guard !Task.isCancelled else { return }
            resource = loadedResource
        } catch {
            guard !Task.isCancelled, !error.isCancellation else { return }
            resource = nil
        }
    }
}

func playerTimestampText(_ value: Double) -> String {
    guard value.isFinite, value >= 0 else { return "0:00" }
    let totalSeconds = Int(value.rounded())
    let hours = totalSeconds / 3600
    let minutes = (totalSeconds % 3600) / 60
    let seconds = totalSeconds % 60

    if hours > 0 {
        return String(format: "%d:%02d:%02d", hours, minutes, seconds)
    }
    return String(format: "%d:%02d", minutes, seconds)
}
