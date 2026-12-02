#if os(iOS)
    import XCTest

    /// Critical path: multi select mode and the copy/paste clipboard, driven against the mocked
    /// transfer endpoint.
    final class MultiSelectClipboardUITests: UITestCase {
        /// A copied file pastes back into its own folder as a numbered copy, without asking;
        /// select mode selects all and cancels out, and two picked rows offer Available Offline and
        /// delete in bulk.
        func testCopyPasteThenSelectModeDeletesInBulk() {
            let app = launchApp(auth: .loggedIn, scenario: .normal)
            let browse = BrowseScreen(app: app)
            openFolder(Fixture.folder, in: browse)
            XCTAssertTrue(scrollTo(browse.row(Fixture.file), in: app))

            openMenu({ browse.row(Fixture.file).longPress() }, until: browse.copyAction)
            browse.copyAction.tap()
            openMenu({ browse.moreMenu.tap() }, until: browse.pasteMenuItem)
            browse.pasteMenuItem.tap()
            XCTAssertTrue(
                browse.item(Fixture.fileCopy).waitToAppear(),
                "Pasting into the source folder adds a numbered copy"
            )
            XCTAssertFalse(browse.keepBothButton.exists, "The source folder never asks about the name")

            openMenu({ browse.moreMenu.tap() }, until: browse.selectMenuItem)
            browse.selectMenuItem.tap()
            XCTAssertTrue(browse.selectAllButton.waitToAppear(), "Select mode should expose Select All")
            browse.selectAllButton.tap()
            XCTAssertTrue(browse.cancelButton.waitToAppear(), "Select mode should expose Cancel")
            browse.cancelButton.tap()
            XCTAssertTrue(browse.selectAllButton.waitToVanish(), "Cancel should leave select mode")

            openMenu({ browse.moreMenu.tap() }, until: browse.selectMenuItem)
            browse.selectMenuItem.tap()

            // Select two rows, then delete them from the selection menu.
            XCTAssertTrue(scrollTo(browse.row(Fixture.file), in: app))
            XCTAssertFalse(browse.selectionActionsMenu.exists, "With nothing selected the bar offers nothing")
            browse.row(Fixture.file).tap()
            XCTAssertTrue(scrollTo(browse.row(Fixture.nextFile), in: app))
            browse.row(Fixture.nextFile).tap()

            openMenu({ browse.selectionActionsMenu.tap() }, until: browse.bulkDeleteButton)
            XCTAssertTrue(
                browse.offlineSelectionButton.isEnabled(within: UITestTimeout.standard),
                "A selection enables Available Offline"
            )
            browse.bulkDeleteButton.tap()

            XCTAssertTrue(browse.deleteConfirmButton.waitToAppear(), "Bulk delete should confirm first")
            browse.deleteConfirmButton.tap()

            // The stateful mock removes both; the listing drops them.
            XCTAssertTrue(browse.item(Fixture.file).waitToVanish(), "A bulk delete should remove the selected rows")
        }

        func testCancellingARunningBulkDeleteKeepsTheRows() {
            let app = launchApp(auth: .loggedIn, scenario: .slowOperations)
            let browse = BrowseScreen(app: app)
            openFolder(Fixture.folder, in: browse)
            XCTAssertTrue(scrollTo(browse.row(Fixture.file), in: app))

            openMenu({ browse.moreMenu.tap() }, until: browse.selectMenuItem)
            browse.selectMenuItem.tap()
            XCTAssertTrue(scrollTo(browse.row(Fixture.file), in: app))
            browse.row(Fixture.file).tap()
            XCTAssertTrue(scrollTo(browse.row(Fixture.nextFile), in: app))
            browse.row(Fixture.nextFile).tap()
            openMenu({ browse.selectionActionsMenu.tap() }, until: browse.bulkDeleteButton)
            browse.bulkDeleteButton.tap()
            XCTAssertTrue(browse.deleteConfirmButton.waitToAppear())
            browse.deleteConfirmButton.tap()

            // The pill shows after a short delay and exposes Cancel only as its trailing button.
            let pill = browse.deleteProgressPill
            XCTAssertTrue(pill.waitToAppear(), "A running delete should show its progress bar")
            pill.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.5)).tap()

            XCTAssertTrue(pill.waitToVanish(), "Cancel should remove the progress bar")
            XCTAssertTrue(browse.item(Fixture.file).exists, "A cancelled delete keeps the rows")
        }

        func testCancellingARunningPasteRemovesTheProgressBar() {
            let app = launchApp(auth: .loggedIn, scenario: .slowOperations)
            let browse = BrowseScreen(app: app)
            openFolder(Fixture.folder, in: browse)
            XCTAssertTrue(scrollTo(browse.row(Fixture.file), in: app))

            openMenu({ browse.row(Fixture.file).longPress() }, until: browse.copyAction)
            browse.copyAction.tap()
            openMenu({ browse.moreMenu.tap() }, until: browse.pasteMenuItem)
            browse.pasteMenuItem.tap()

            let pill = browse.copyProgressPill
            XCTAssertTrue(pill.waitToAppear(), "A running copy should show its progress bar")
            pill.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.5)).tap()

            XCTAssertTrue(pill.waitToVanish(), "Cancel should remove the progress bar")
        }
    }
#endif
