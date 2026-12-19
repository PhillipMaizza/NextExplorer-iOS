import XCTest
#if canImport(UIKit)
    import UIKit
#endif

@MainActor
enum UITestDevice {
    static var isPad: Bool {
        #if os(iOS)
            UIDevice.current.userInterfaceIdiom == .pad
        #else
            false
        #endif
    }
}

#if os(iOS)
    extension UITestCase {
        func openNewFolderSheet(in browse: BrowseScreen, file: StaticString = #filePath, line: UInt = #line) {
            if UITestDevice.isPad {
                openMenu({ browse.newMenu.tap() }, until: browse.newFolderMenuItem, file: file, line: line)
            } else {
                openMenu({ browse.uploadMenu.tap() }, until: browse.newFolderMenuItem, file: file, line: line)
            }
            browse.newFolderMenuItem.tap()
        }

        func beginSelecting(in browse: BrowseScreen, file: StaticString = #filePath, line: UInt = #line) {
            if !UITestDevice.isPad {
                openMenu({ browse.moreMenu.tap() }, until: browse.selectMenuItem, file: file, line: line)
            }
            XCTAssertTrue(browse.selectMenuItem.waitToAppear(file: file, line: line))
            browse.selectMenuItem.tap()
        }

        func openSelectionActions(
            in browse: BrowseScreen,
            until sentinel: XCUIElement,
            file: StaticString = #filePath,
            line: UInt = #line
        ) {
            if UITestDevice.isPad {
                XCTAssertTrue(sentinel.waitToAppear(file: file, line: line))
            } else {
                openMenu({ browse.selectionActionsMenu.tap() }, until: sentinel, file: file, line: line)
            }
        }
    }
#endif
