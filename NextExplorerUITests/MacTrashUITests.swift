#if os(macOS)
    import CoreModels
    import Localization
    import XCTest

    /// The Mac trash: a deleted file shows in the Trash section and comes back from it.
    final class MacTrashUITests: MacUITestCase {
        func testADeletedFileIsRestoredAnotherDeletedForeverAndTheTrashEmptied() {
            let app = launchApp()
            openDocuments(in: app)

            text(Fixture.file, in: app).click()
            app.typeKey(XCUIKeyboardKey.delete, modifierFlags: [])
            let moveToTrash = app.labeledButton(L10n.Trash.moveToTrash)
            XCTAssertTrue(moveToTrash.waitToAppear(), "Delete should ask for confirmation first")
            moveToTrash.click()
            XCTAssertTrue(text(Fixture.file, in: app).waitToVanish(), "The confirmed file should leave the table")

            // ⌘5 opens the Trash section, as ⌘4 opens Offline.
            app.typeKey("5", modifierFlags: .command)
            let trashed = text(Fixture.file, in: app)
            XCTAssertTrue(trashed.waitToAppear(), "The deleted file should be in the Trash section")

            let restore = contextMenuItem(L10n.Trash.restore, in: app)
            openContextMenu(on: trashed, in: app, until: restore)
            restore.click()
            XCTAssertTrue(trashed.waitToVanish(), "The restored file should leave the trash")
            XCTAssertTrue(app.labeledButton(L10n.Trash.emptyTrash).isEnabled(), "The restore finishes")

            let confirm = app.buttons[AccessibilityIdentifiers.Alert.confirm].firstMatch
            let budget = text(UITestFixture.TrashEntry.oldBudget.name, in: app)
            let deleteForever = contextMenuItem(L10n.Trash.deletePermanently, in: app)
            openContextMenu(on: budget, in: app, until: deleteForever)
            deleteForever.click()
            XCTAssertTrue(confirm.waitToAppear(), "Delete Permanently asks first")
            confirm.click()
            XCTAssertTrue(budget.waitToVanish(), "A file deleted forever leaves the trash")

            app.labeledButton(L10n.Trash.emptyTrash).click()
            XCTAssertTrue(confirm.waitToAppear(), "Empty Trash asks first")
            confirm.click()
            XCTAssertTrue(text(L10n.EmptyGuide.trashTitle, in: app).waitToAppear(), "An emptied trash says so")
        }
    }
#endif
