#if os(iOS)
    import Localization
    import XCTest

    extension BrowseScreen {
        var alertCancelButton: XCUIElement {
            app.labeledButton(L10n.Common.cancel)
        }
    }

    extension UITestCase {
        func openGridView(in browse: BrowseScreen, file: StaticString = #filePath, line: UInt = #line) {
            if !UITestDevice.isPad {
                openMenu({ browse.moreMenu.tap() }, until: browse.gridViewToggle, file: file, line: line)
            }
            browse.gridViewToggle.tap()
        }

        func expectFoundOnDevice(in browse: BrowseScreen, file: StaticString = #filePath, line: UInt = #line) {
            if UITestDevice.isPad {
                XCTAssertTrue(
                    browse.item(Fixture.file).waitToAppear(),
                    "Without a connection the kept file is still found",
                    file: file,
                    line: line
                )
                XCTAssertTrue(
                    browse.app.staticTexts[L10n.EmptyGuide.searchFailedBanner].exists,
                    "The banner says the server search did not finish",
                    file: file,
                    line: line
                )
            } else {
                XCTAssertTrue(
                    browse.sectionHeader(L10n.Search.onDevice).waitToAppear(),
                    "Found, as on the device",
                    file: file,
                    line: line
                )
            }
        }
    }
#endif
