import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// SettingsSection
//
// The sections of parent Settings (docs/product/settings-structure.md). This
// enum owns their order, titles, symbols, accessibility identifiers and
// visibility on every platform; the iPhone section menu, the iPad sidebar and
// the Apple TV sidebar all list `SettingsSection.visible()`.
//
// Settings opens on Kids and content every time (decision 3A), so nothing here
// is remembered between openings.
// ─────────────────────────────────────────────────────────────────────────────

enum SettingsSection: String, CaseIterable, Identifiable, Hashable {
    case kids
    case playback
    case subtitles
    case appearance
    case downloads
    case accounts
    case requests
    case manage
    case parental
    case about

    /// The platform a section list is built for.
    enum Platform: Equatable {
        /// iPhone and iPad.
        case touch
        /// Apple TV.
        case tv

        static var current: Platform {
            #if os(tvOS)
            .tv
            #else
            .touch
            #endif
        }
    }

    /// The section shown whenever Settings opens (decision 3A).
    static let first: SettingsSection = .kids

    /// Whether the Manage section is listed. `ParentManageView` is built, and
    /// Manage is always listed, explaining itself when no server qualifies
    /// (decision 4A). The switch stays so a build can take the section out
    /// without touching the list logic.
    static let isManageAvailable = true

    /// The sections listed on `platform`, in order. A section appears only
    /// when it has content there: Downloads and storage never appears on Apple
    /// TV.
    static func visible(
        on platform: Platform = .current,
        includesManage: Bool = isManageAvailable
    ) -> [SettingsSection] {
        allCases.filter { section in
            switch section {
            case .downloads:
                platform == .touch
            case .manage:
                includesManage
            default:
                true
            }
        }
    }

    var id: String { rawValue }

    /// The accessibility identifier of the section's menu item or sidebar row.
    var identifier: String { "settings.section.\(rawValue)" }

    /// The accessibility identifier of the section's first page.
    var pageIdentifier: String { "settings.section.\(rawValue).page" }

    var title: String {
        switch self {
        case .kids:
            String(localized: "settings.section.kids", defaultValue: "Kids and content", table: "Plinx")
        case .playback:
            String(localized: "settings.section.playback", defaultValue: "Playback and audio", table: "Plinx")
        case .subtitles:
            String(localized: "settings.section.subtitles", defaultValue: "Subtitles", table: "Plinx")
        case .appearance:
            String(localized: "settings.section.appearance", defaultValue: "Appearance", table: "Plinx")
        case .downloads:
            String(localized: "settings.section.downloads", defaultValue: "Downloads and storage", table: "Plinx")
        case .accounts:
            String(localized: "settings.section.accounts", defaultValue: "Accounts and servers", table: "Plinx")
        case .requests:
            String(localized: "settings.section.requests", defaultValue: "Requests", table: "Plinx")
        case .manage:
            String(localized: "settings.section.manage", defaultValue: "Manage", table: "Plinx")
        case .parental:
            String(localized: "settings.section.parental", defaultValue: "Parental controls", table: "Plinx")
        case .about:
            String(localized: "settings.section.about", defaultValue: "About and legal", table: "Plinx")
        }
    }

    var symbol: String {
        switch self {
        case .kids: "figure.and.child.holdinghands"
        case .playback: "play.rectangle.fill"
        case .subtitles: "captions.bubble.fill"
        case .appearance: "paintpalette.fill"
        case .downloads: "arrow.down.circle.fill"
        case .accounts: "server.rack"
        case .requests: "sparkles.tv"
        case .manage: "wrench.and.screwdriver.fill"
        case .parental: "lock.shield.fill"
        case .about: "info.circle.fill"
        }
    }
}
