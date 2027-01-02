#if os(iOS)
    import CoreModels
    import XCTest

    /// Critical path: multi select mode and the copy/paste clipboard, driven against the mocked
    /// transfer endpoint.
    final class MultiSelectClipboardUITests: UITestCase {
        private func paste(in browse: BrowseScreen) -> String {
            guard UITestDevice.isPad else {
                XCTAssertTrue(browse.pasteHereButton.waitToAppear(), "A copied file offers Paste here")
                browse.pasteHereButton.tap()
                return Fixture.fileCopy
            }
            browse.backButton.tap()
            openFolder(UITestFixture.Folder.projects.name, in: browse)
            openFolder(UITestFixture.Folder.drafts.name, in: browse)
            XCTAssertTrue(browse.pasteMenuItem.waitToAppear(), "An empty folder offers Paste while something is copied")
            browse.pasteMenuItem.tap()
            return Fixture.file
        }

        private func returnToDocuments(in browse: BrowseScreen) {
            guard UITestDevice.isPad else { return }
            browse.backButton.tap()
            XCTAssertTrue(browse.item(UITestFixture.Folder.drafts.name).waitToAppear())
            browse.backButton.tap()
            openFolder(Fixture.folder, in: browse)
            XCTAssertTrue(scrollTo(browse.row(Fixture.file), in: XCUIApplication()))
        }

        func testCopyPasteThenSelectModeDeletesInBulk() {
            let app = launchApp(auth: .loggedIn, scenario: .normal)
            let browse = BrowseScreen(app: app)
            openFolder(Fixture.folder, in: browse)
            XCTAssertTrue(scrollTo(browse.row(Fixture.file), in: app))

            openMoreActions(of: browse.row(Fixture.file), in: app, until: browse.copyAction)
            browse.copyAction.tap()
            let pasted = paste(in: browse)
            XCTAssertTrue(browse.item(pasted).waitToAppear(), "Pasting adds the copy to the listing")
            XCTAssertFalse(browse.keepBothButton.exists, "Pasting here never asks about the name")
            returnToDocuments(in: browse)

            beginSelecting(in: browse)
            XCTAssertTrue(browse.selectAllButton.waitToAppear(), "Select mode should expose Select All")
            browse.selectAllButton.tap()
            XCTAssertTrue(browse.cancelButton.waitToAppear(), "Select mode should offer a way out")
            browse.cancelButton.tap()
            XCTAssertTrue(browse.selectAllButton.waitToVanish(), "Cancel should leave select mode")

            beginSelecting(in: browse)

            XCTAssertTrue(scrollTo(browse.row(Fixture.file), in: app))
            XCTAssertFalse(browse.bulkDeleteButton.exists, "With nothing selected the bar offers nothing")
            browse.row(Fixture.file).tap()
            XCTAssertTrue(scrollTo(browse.row(Fixture.nextFile), in: app))
            browse.row(Fixture.nextFile).tap()

            XCTAssertTrue(browse.row(Fixture.nextFile).isSelected, "VoiceOver hears which rows are selected")
            XCTAssertTrue(browse.bulkDeleteButton.waitToAppear())
            XCTAssertTrue(
                browse.offlineSelectionButton.isEnabled(within: UITestTimeout.standard),
                "A selection enables Available Offline"
            )
            browse.bulkDeleteButton.tap()

            XCTAssertTrue(browse.deleteConfirmButton.waitToAppear(), "Bulk delete should confirm first")
            browse.deleteConfirmButton.tap()

            XCTAssertTrue(browse.item(Fixture.file).waitToVanish(), "A bulk delete should remove the selected rows")
        }

        func testCancellingARunningBulkDeleteKeepsTheRows() {
            let app = launchApp(auth: .loggedIn, scenario: .slowOperations)
            let browse = BrowseScreen(app: app)
            openFolder(Fixture.folder, in: browse)
            XCTAssertTrue(scrollTo(browse.row(Fixture.file), in: app))

            beginSelecting(in: browse)
            XCTAssertTrue(scrollTo(browse.row(Fixture.file), in: app))
            browse.row(Fixture.file).tap()
            XCTAssertTrue(scrollTo(browse.row(Fixture.nextFile), in: app))
            browse.row(Fixture.nextFile).tap()
            XCTAssertTrue(browse.bulkDeleteButton.waitToAppear())
            browse.bulkDeleteButton.tap()
            XCTAssertTrue(browse.deleteConfirmButton.waitToAppear())
            browse.deleteConfirmButton.tap()

            // The card shows after a short delay.
            let pill = browse.deleteProgressPill
            XCTAssertTrue(pill.waitToAppear(), "A running delete should show its progress bar")
            browse.progressCancelButton.tap()

            XCTAssertTrue(pill.waitToVanish(), "Cancel should remove the progress bar")
            XCTAssertTrue(browse.item(Fixture.file).exists, "A cancelled delete keeps the rows")
        }

        func testCancellingARunningPasteRemovesTheProgressBar() {
            let app = launchApp(auth: .loggedIn, scenario: .slowOperations)
            let browse = BrowseScreen(app: app)
            openFolder(Fixture.folder, in: browse)
            XCTAssertTrue(scrollTo(browse.row(Fixture.file), in: app))

            openMoreActions(of: browse.row(Fixture.file), in: app, until: browse.copyAction)
            browse.copyAction.tap()
            _ = paste(in: browse)

            let pill = browse.copyProgressPill(Fixture.file)
            XCTAssertTrue(pill.waitToAppear(), "A running copy should show its progress bar")
            browse.progressCancelButton.tap()

            XCTAssertTrue(pill.waitToVanish(), "Cancel should remove the progress bar")
        }
    }
#endif
