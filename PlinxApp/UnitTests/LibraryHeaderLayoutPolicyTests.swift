import XCTest
@testable import Plinx

final class LibraryHeaderLayoutPolicyTests: XCTestCase {
    /// 375pt is the narrowest supported iPhone; the row has 16pt side insets.
    private let narrowPhoneRowWidth: CGFloat = 375 - 32
    private let widePhoneRowWidth: CGFloat = 440 - 32
    private let tabletRowWidth: CGFloat = 820 - 32

    func test_defaultSizeKeepsThreeTabsMatchingTheBackButtonOnTheNarrowestPhone() {
        let size = LibraryHeaderLayoutPolicy.tabButtonSize(
            availableWidth: narrowPhoneRowWidth,
            backButtonSize: .medium,
            tabCount: 3
        )
        XCTAssertEqual(size, .medium)
    }

    func test_largeButtonsStepDownInsteadOfSqueezingOutTheTitle() {
        XCTAssertEqual(
            LibraryHeaderLayoutPolicy.tabButtonSize(
                availableWidth: narrowPhoneRowWidth,
                backButtonSize: .large,
                tabCount: 2
            ),
            .medium
        )
        XCTAssertEqual(
            LibraryHeaderLayoutPolicy.tabButtonSize(
                availableWidth: narrowPhoneRowWidth,
                backButtonSize: .large,
                tabCount: 3
            ),
            .small
        )
    }

    func test_largeButtonsMatchTheBackButtonWhenThereIsRoom() {
        XCTAssertEqual(
            LibraryHeaderLayoutPolicy.tabButtonSize(
                availableWidth: tabletRowWidth,
                backButtonSize: .large,
                tabCount: 3
            ),
            .large
        )
    }

    func test_tabButtonsNeverExceedTheBackButton() {
        for backButtonSize in PlinxChromeButtonSizePreference.allCases {
            for width in [narrowPhoneRowWidth, widePhoneRowWidth, tabletRowWidth] {
                for tabCount in 1...3 {
                    let size = LibraryHeaderLayoutPolicy.tabButtonSize(
                        availableWidth: width,
                        backButtonSize: backButtonSize,
                        tabCount: tabCount
                    )
                    XCTAssertLessThanOrEqual(size.sideLength, backButtonSize.sideLength)
                }
            }
        }
    }

    func test_everySupportedCombinationLeavesTheTitleItsMinimumWidth() {
        for backButtonSize in PlinxChromeButtonSizePreference.allCases {
            for tabCount in 2...3 {
                let size = LibraryHeaderLayoutPolicy.tabButtonSize(
                    availableWidth: narrowPhoneRowWidth,
                    backButtonSize: backButtonSize,
                    tabCount: tabCount
                )
                XCTAssertLessThanOrEqual(
                    LibraryHeaderLayoutPolicy.requiredWidth(
                        backButtonSize: backButtonSize,
                        tabButtonSize: size,
                        tabCount: tabCount
                    ),
                    narrowPhoneRowWidth,
                    "back=\(backButtonSize) tabs=\(tabCount) should fit on one row"
                )
            }
        }
    }

    func test_titleOnlyRowNeedsNoTabSpace() {
        XCTAssertEqual(
            LibraryHeaderLayoutPolicy.requiredWidth(
                backButtonSize: .medium,
                tabButtonSize: .medium,
                tabCount: 0
            ),
            PlinxChromeButtonSizePreference.medium.sideLength
                + LibraryHeaderLayoutPolicy.titleSpacing
                + LibraryHeaderLayoutPolicy.minimumTitleWidth
        )
    }

    /// An open iPhone Duo's content beside the side status area: 384pt less the 16pt insets.
    private let openDuoRowWidth: CGFloat = 384 - 32

    func test_tabsStepDownWhenThatLetsTheWholeTitleShow() {
        // A 125pt title does not fit beside three medium tabs on an open Duo (104pt, under 90% of it), but does
        // beside small ones.
        XCTAssertEqual(
            LibraryHeaderLayoutPolicy.tabButtonSize(
                availableWidth: openDuoRowWidth,
                backButtonSize: .medium,
                tabCount: 3,
                titleWidth: 125
            ),
            .small
        )
    }

    func test_aTitleThatFitsKeepsTabsMatchingTheBackButton() {
        XCTAssertEqual(
            LibraryHeaderLayoutPolicy.tabButtonSize(
                availableWidth: tabletRowWidth,
                backButtonSize: .medium,
                tabCount: 3,
                titleWidth: 125
            ),
            .medium
        )
        XCTAssertEqual(
            LibraryHeaderLayoutPolicy.tabButtonSize(
                availableWidth: openDuoRowWidth,
                backButtonSize: .medium,
                tabCount: 3,
                titleWidth: 90
            ),
            .medium
        )
        // A title a few points too wide shrinks slightly instead: 112pt at 90% fits the Duo's 104pt.
        XCTAssertEqual(
            LibraryHeaderLayoutPolicy.tabButtonSize(
                availableWidth: openDuoRowWidth,
                backButtonSize: .medium,
                tabCount: 3,
                titleWidth: 112
            ),
            .medium
        )
    }

    func test_aTitleTooLongForAnySizeKeepsTheMinimumRule() {
        // Nothing lets a 400pt title show in full, so the tabs size as for the 88pt minimum.
        XCTAssertEqual(
            LibraryHeaderLayoutPolicy.tabButtonSize(
                availableWidth: narrowPhoneRowWidth,
                backButtonSize: .medium,
                tabCount: 3,
                titleWidth: 400
            ),
            LibraryHeaderLayoutPolicy.tabButtonSize(
                availableWidth: narrowPhoneRowWidth,
                backButtonSize: .medium,
                tabCount: 3
            )
        )
    }
}
