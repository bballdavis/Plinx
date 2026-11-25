@testable import Plinx
import SwiftUI
import XCTest

/// `SettingsSection` owns the order, identifiers and visibility of the Settings sections on every platform
/// (docs/product/settings-structure.md, "Information architecture").
final class SettingsSectionTests: XCTestCase {
    func test_sectionsFollowTheDesignOrder() {
        XCTAssertEqual(
            SettingsSection.allCases,
            [.kids, .playback, .subtitles, .appearance, .downloads, .accounts, .requests, .manage, .parental, .about]
        )
    }

    func test_identifiersAreStableAndUnique() {
        XCTAssertEqual(SettingsSection.kids.identifier, "settings.section.kids")
        XCTAssertEqual(SettingsSection.about.identifier, "settings.section.about")
        XCTAssertEqual(SettingsSection.playback.pageIdentifier, "settings.section.playback.page")
        let identifiers = SettingsSection.allCases.map(\.identifier)
        XCTAssertEqual(Set(identifiers).count, identifiers.count)
        let symbols = SettingsSection.allCases.map(\.symbol)
        XCTAssertFalse(symbols.contains(where: \.isEmpty))
        XCTAssertFalse(SettingsSection.allCases.map(\.title).contains(where: \.isEmpty))
    }

    func test_kidsAndContentIsShownFirstEveryTime() {
        XCTAssertEqual(SettingsSection.first, .kids)
        XCTAssertEqual(SettingsSection.visible(on: .touch).first, .kids)
        XCTAssertEqual(SettingsSection.visible(on: .tv).first, .kids)
    }

    func test_downloadsIsListedOnTouchOnly() {
        XCTAssertTrue(SettingsSection.visible(on: .touch).contains(.downloads))
        XCTAssertFalse(SettingsSection.visible(on: .tv).contains(.downloads))
    }

    func test_manageIsListedOnEveryPlatform() {
        XCTAssertTrue(SettingsSection.isManageAvailable, "Manage is always listed (decision 4A)")
        XCTAssertTrue(SettingsSection.visible(on: .touch).contains(.manage))
        XCTAssertTrue(SettingsSection.visible(on: .tv).contains(.manage))
        XCTAssertFalse(SettingsSection.visible(on: .touch, includesManage: false).contains(.manage))
        XCTAssertEqual(
            SettingsSection.visible(on: .touch, includesManage: true),
            [.kids, .playback, .subtitles, .appearance, .downloads, .accounts, .requests, .manage, .parental, .about]
        )
        XCTAssertEqual(
            SettingsSection.visible(on: .tv, includesManage: true),
            [.kids, .playback, .subtitles, .appearance, .accounts, .requests, .manage, .parental, .about]
        )
    }

    /// Release builds list no Seerr until its kid flow ships there (decision 10A); Debug builds list it with the
    /// preview switch.
    func test_seerrIsAbsentFromReleaseRequestsUntilItsKidFlowShips() {
        XCTAssertFalse(PlinxFeatureFlags.seerrParentSettings(in: .release))
        XCTAssertTrue(PlinxFeatureFlags.seerrParentSettings(in: .debug))
        XCTAssertEqual(RequestsSettingsGroup.visible(seerrListed: false), [.youtarr])
        XCTAssertEqual(RequestsSettingsGroup.visible(seerrListed: true), [.youtarr, .seerr])
        XCTAssertFalse(PlinxFeatureFlags.showsSeerrPreviewSwitch(in: .release))
    }

    func test_aboutAddressesDropTheirScheme() {
        XCTAssertEqual(
            PlinxSettingsAddressRow.displayAddress(URL(string: "https://github.com/bballdavis/Plinx")!),
            "github.com/bballdavis/Plinx"
        )
    }

    func test_onlyIPadInRegularWidthUsesTheSidebar() {
        XCTAssertTrue(PlinxSettingsLayoutPolicy.usesSidebar(isPad: true, horizontalSizeClass: .regular))
        XCTAssertFalse(PlinxSettingsLayoutPolicy.usesSidebar(isPad: true, horizontalSizeClass: .compact))
        XCTAssertFalse(PlinxSettingsLayoutPolicy.usesSidebar(isPad: true, horizontalSizeClass: nil))
        XCTAssertFalse(
            PlinxSettingsLayoutPolicy.usesSidebar(isPad: false, horizontalSizeClass: .regular),
            "A large iPhone in landscape keeps the section menu"
        )
    }
}
