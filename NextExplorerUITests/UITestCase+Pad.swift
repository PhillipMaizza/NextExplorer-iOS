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
            openMenu({ browse.uploadMenu.tap() }, until: browse.newFolderMenuItem, file: file, line: line)
            browse.newFolderMenuItem.tap()
        }

        func beginSelecting(in browse: BrowseScreen, file: StaticString = #filePath, line: UInt = #line) {
            openMenu({ browse.moreMenu.tap() }, until: browse.selectMenuItem, file: file, line: line)
            browse.selectMenuItem.tap()
        }
    }
#endif
