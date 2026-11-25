import PlinxUI
import SwiftUI

enum LibraryRecommendationFallbackPolicy {
    static let discoveryHubID = LibraryDiscoveryProjection.recentlyAddedHubID

    static func needsDiscoveryHub(_ hubs: [Hub]) -> Bool {
        !hubs.contains { $0.hasItems && !isContinuationHub($0) }
    }

    static func discoveryItems(
        from candidates: [MediaDisplayItem],
        excluding hubs: [Hub],
        limit: Int = 24
    ) -> [MediaDisplayItem] {
        let existingIDs = Set(hubs.flatMap { $0.items.map(\.id) })
        var seen = existingIDs
        var items: [MediaDisplayItem] = []

        for candidate in candidates where seen.insert(candidate.id).inserted {
            items.append(candidate)
            if items.count == limit { break }
        }
        return items
    }

    /// Continue Watching rows: their titles are never repeated in Recently Added.
    static func isContinuationHub(_ hub: Hub) -> Bool {
        let normalized = (hub.id + hub.title)
            .lowercased()
            .filter(\.isLetter)
        return normalized.contains("inprogress") || normalized.contains("continuewatching")
    }
}

struct PlinxLibraryHubSection<Content: View>: View {
    let title: String
    /// Stable row identifier for UI tests, normally the hub id.
    let accessibilityID: String?
    let onViewAll: (() -> Void)?
    @ViewBuilder let content: Content

    init(
        title: String,
        accessibilityID: String? = nil,
        onViewAll: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.accessibilityID = accessibilityID
        self.onViewAll = onViewAll
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 5) {
                titleView
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(Color.accentColor)
                    .frame(width: 40, height: 4)
            }
            .padding(.horizontal, 2)

            content
        }
    }

    @ViewBuilder
    private var titleView: some View {
        #if os(tvOS)
        titleText
        #else
        if let onViewAll {
            Button(action: onViewAll) {
                HStack(spacing: 5) {
                    titleText
                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.semibold))
                }
            }
            .buttonStyle(.plain)
            // VoiceOver reads the row's name; "View all" is the hint.
            .accessibilityLabel(Text(title))
            .accessibilityHint(Text("hub.viewAll"))
            .accessibilityIdentifier(accessibilityID.map { "library.hub.viewAll.\($0)" } ?? "")
        } else {
            titleText
                .accessibilityIdentifier(accessibilityID.map { "library.hub.title.\($0)" } ?? "")
        }
        #endif
    }

    private var titleText: some View {
        Text(title)
            #if os(tvOS)
            .font(.system(size: 30, weight: .bold, design: .rounded))
            #else
            .font(.headline.weight(.semibold))
            #endif
            .foregroundStyle(.brandSecondary)
    }
}
