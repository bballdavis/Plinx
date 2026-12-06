import Foundation

extension MediaDisplayItem {
    var listSubtitle: String? {
        guard case let .playable(item) = self else { return secondaryLabel }
        switch item.type {
        case .episode:
            return Self.joined(item.grandparentTitle, item.tertiaryLabel, item.editionTitle)
        case .season:
            return Self.joined(item.parentTitle, item.editionTitle)
        default:
            // The year already leads the metadata line.
            let label = item.type == .movie ? item.editionTitle : item.secondaryLabel
            return label == item.year.map(String.init) ? nil : label
        }
    }

    /// Year, runtime and content rating, skipping missing values; `nil` when none is known. The row follows it with
    /// `listLeadRating`.
    var listMetadataLine: String? {
        guard let item = playableItem else { return nil }
        let parts = [
            item.year.map(String.init),
            item.duration.flatMap { $0 >= 60 ? $0.mediaDurationText() : nil },
            item.contentRating.flatMap { $0.isEmpty ? nil : $0 },
        ].compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: Self.listMetadataSeparator)
    }

    static let listMetadataSeparator = " • "

    /// The rating a list row shows after its metadata line, with its source's mark: the first of the ratings the row's
    /// own item carries, in the title pages' order (`inDisplayOrder`). A Plex playlist entry carries only the two
    /// scores its rating images name, so it may lead with another source than the title page, which has the full
    /// `Rating` list. A score with no source (`MediaItem.rating`) is never shown.
    var listLeadRating: MediaRating? {
        playableItem?.ratings.inDisplayOrder.first
    }

    /// The title of a playable item, or its stand-in when it would spoil an unwatched episode.
    func displayTitle(spoilerProtection: SpoilerProtectionLevel) -> String {
        playableItem?.spoilerSafeTitle(at: spoilerProtection) ?? title
    }

    /// In-progress cards show the time left in place of the year. Editions share the title's artwork and name, so the
    /// caption keeps naming the edition.
    func cardSecondaryLabel(remainingTime: String?, spoilerProtection: SpoilerProtectionLevel = .off) -> String? {
        guard case let .playable(item) = self else { return secondaryLabel }
        if item.type == .episode {
            // A hidden title leaves the episode number on its line instead of repeating it below.
            return item.shouldHideSpoilerSummary(at: spoilerProtection)
                ? Self.joined(tertiaryLabel ?? item.spoilerSafeTitle(at: spoilerProtection), item.editionTitle)
                : secondaryLabel
        }
        if let remainingTime {
            return Self.joined(remainingTime, item.editionTitle)
        }
        return item.type == .season ? Self.joined(secondaryLabel, item.editionTitle) : secondaryLabel
    }

    /// Episodes keep their title on the second line, so the edition and the time left follow the episode number.
    func cardTertiaryLabel(remainingTime: String?, spoilerProtection: SpoilerProtectionLevel = .off) -> String? {
        guard case let .playable(item) = self, item.type == .episode else { return tertiaryLabel }
        if item.shouldHideSpoilerSummary(at: spoilerProtection) {
            return remainingTime
        }
        return Self.joined(tertiaryLabel, item.editionTitle, remainingTime)
    }

    private static func joined(_ parts: String?...) -> String? {
        let parts = parts.compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    var usesWideListArtwork: Bool {
        type == .episode || type == .clip
    }
}
