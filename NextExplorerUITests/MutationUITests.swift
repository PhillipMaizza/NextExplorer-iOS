#if os(iOS)
    import CoreModels
    import XCTest

    /// Critical path: a write action. Creating a folder from the browse toolbar, driven against the
    /// mocked createFolder endpoint. The new folder sheet stays open on failure and dismisses on
    /// success, so the field disappearing is the success signal.
    final class MutationUITests: UITestCase {
        func testNewFolderRefusesBadNamesAndCreatesAGoodOne() {
            let app = launchApp(auth: .loggedIn, scenario: .normal)
            let browse = BrowseScreen(app: app)
            openFolder(Fixture.folder, in: browse)
            openNewFolderSheet(in: browse)
            XCTAssertTrue(browse.newFolderNameField.waitToAppear())

            browse.newFolderNameField.clearAndType("a/b")
            XCTAssertTrue(browse.separatorNameError.waitToAppear(), "A name with / should show the separator error")
            XCTAssertTrue(browse.newFolderNameField.exists, "An invalid name should keep the sheet open")

            browse.newFolderNameField.clearAndType(Fixture.failingFolderName)
            browse.newFolderConfirm.tap()
            XCTAssertFalse(
                browse.newFolderNameField.waitToVanish(UITestTimeout.short),
                "A failed create should keep the sheet open"
            )

            browse.newFolderNameField.clearAndType("Reports")
            browse.newFolderConfirm.tap()
            XCTAssertTrue(browse.item("Reports").waitToAppear(), "A created folder should appear in the listing")
        }
    }
#endif
