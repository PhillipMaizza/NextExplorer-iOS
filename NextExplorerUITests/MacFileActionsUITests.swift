#if os(macOS)
    import CoreModels
    import Localization
    import XCTest

    /// File actions on the Mac: menus, context menus, rename, delete, peek and previews.
    final class MacFileActionsUITests: MacUITestCase {
        /// In Documents: the File menu creates a folder; the file's right click menu starts with Open and
        /// renames in place; Return renames again, where ⌘A selects the name rather than every file;
        /// and a new text file opens in the editor and saves.
        func testCreateFolderRenameAndWriteANewFile() {
            let app = launchApp()
            openDocuments(in: app)

            app.menuBars.menuBarItems[Constants.fileMenu].click()
            app.menuItems[L10n.Browse.actionNewFolder].click()
            let nameField = app.textFields[L10n.Browse.newFolderPlaceholder]
            XCTAssertTrue(nameField.waitToAppear(), "Create Folder should present the name sheet")
            nameField.clearAndType(Constants.newFolderName)
            app.labeledButton(L10n.Browse.newFolderConfirm).click()
            XCTAssertTrue(nameField.waitToVanish(), "A successful create should dismiss the sheet")
            XCTAssertTrue(
                text(Constants.newFolderName, in: app).waitToAppear(),
                "The new folder should appear in the table"
            )
            renameInPlace(in: app)
            writeANewFile(in: app)
        }

        private func renameInPlace(in app: XCUIApplication) {
            openContextMenu(on: text(Fixture.file, in: app), in: app, until: contextMenuItem(L10n.Browse.open, in: app))
            let rename = contextMenuItem(L10n.Browse.actionRename, in: app)
            XCTAssertTrue(rename.exists, "Right click should offer Rename")
            rename.click()
            // The name cell turns into a text field in place, Finder style, with no sheet.
            let field = app.outlines.textFields.firstMatch
            XCTAssertTrue(field.waitToAppear(), "Rename should edit the name in the table")
            field.clearAndType(Constants.renamedFile)
            app.typeKey(XCUIKeyboardKey.return, modifierFlags: [])
            XCTAssertTrue(field.waitToVanish(), "Return should finish the rename")
            XCTAssertTrue(
                text(Constants.renamedFile, in: app).waitToAppear(),
                "The renamed file should appear in the table"
            )

            text(Constants.renamedFile, in: app).click()
            app.typeKey(XCUIKeyboardKey.return, modifierFlags: [])
            XCTAssertTrue(field.waitToAppear(), "Return should rename the selected file in place")
            XCTAssertTrue(field.isFocused(within: UITestTimeout.short))
            app.typeKey("a", modifierFlags: .command)
            field.typeText(Fixture.file)
            app.typeKey(XCUIKeyboardKey.return, modifierFlags: [])
            XCTAssertTrue(field.waitToVanish(), "Return in the field should finish the rename")
            XCTAssertTrue(
                text(Fixture.file, in: app).waitToAppear(),
                "⌘A then typing should replace the whole name"
            )
        }

        private func writeANewFile(in app: XCUIApplication) {
            app.menuBars.menuBarItems[Constants.fileMenu].click()
            app.menuItems[L10n.Browse.actionNewFile].click()
            let fileNameField = app.textFields[L10n.Browse.newFilePlaceholder]
            XCTAssertTrue(fileNameField.waitToAppear(), "New File should present the name sheet")
            fileNameField.clearAndType(Constants.newFileName)
            app.labeledButton(L10n.Browse.newFolderConfirm).click()
            let editorSheet = app.sheets.firstMatch
            let editor = editorSheet.textViews.firstMatch
            XCTAssertTrue(editor.waitToAppear(), "A new text file should open straight in the editor")
            app.typeText(Constants.newFileText)
            editorSheet.buttons.labeled(L10n.Common.save).click()
            XCTAssertTrue(editorSheet.buttons.labeled(L10n.Common.edit).waitToAppear(), "Save should end editing")
            app.typeKey(XCUIKeyboardKey.escape, modifierFlags: [])
            XCTAssertTrue(editorSheet.waitToVanish(), "A saved file closes without asking")
            XCTAssertTrue(text(Constants.newFileName, in: app).waitToAppear(), "The new file should be listed")
        }

        /// Space on a file toggles the peek card, as in Finder, and several selected rows offer
        /// Move and Download, which the Mac has no select mode for.
        func testPeekTogglesAndSeveralRowsOfferMoveAndDownload() {
            let app = launchApp()
            openDocuments(in: app)
            let file = text(Fixture.file, in: app)
            let image = text(UITestFixture.File.beach.name, in: app)
            XCTAssertTrue(file.waitToAppear())
            file.waitToBeHittable()
            file.click()
            let peek = app.descendants(matching: .any)[AccessibilityIdentifiers.Browse.peekCard]
            app.typeKey(XCUIKeyboardKey.space, modifierFlags: [])
            XCTAssertTrue(peek.waitToAppear(), "Space should open the peek")
            app.typeKey(XCUIKeyboardKey.space, modifierFlags: [])
            XCTAssertTrue(peek.waitToVanish(), "Space again should close the peek")

            XCUIElement.perform(withKeyModifiers: .command) { image.click() }
            openContextMenu(on: image, in: app, until: contextMenuItem(L10n.Browse.actionDownload, in: app))
            XCTAssertTrue(contextMenuItem(L10n.Browse.actionMoveTo, in: app).exists, "Several rows should offer Move")
            app.typeKey(XCUIKeyboardKey.escape, modifierFlags: [])
        }

        /// A text preview is a sheet with its own Close and Edit, and Esc closes it; closing it with
        /// unsaved edits asks to save, and Don't Save closes without saving.
        func testTextPreviewClosesAndAsksToSaveEdits() {
            let app = launchApp()
            let file = text(Fixture.file, in: app)
            XCTAssertTrue(file.waitToAppear())
            file.waitToBeHittable()
            file.doubleClick()
            let sheet = app.sheets.firstMatch
            XCTAssertTrue(sheet.waitToAppear(), "Double click should open the preview")
            XCTAssertTrue(
                sheet.buttons.labeled(L10n.PreviewToolbar.close).waitToAppear(),
                "The preview needs a Close button"
            )
            XCTAssertTrue(sheet.buttons.labeled(L10n.Common.edit).waitToAppear(), "A text preview needs Edit")
            app.typeKey(XCUIKeyboardKey.escape, modifierFlags: [])
            XCTAssertTrue(sheet.waitToVanish(), "Esc should close the preview")

            file.doubleClick()
            XCTAssertTrue(sheet.waitToAppear())
            let edit = sheet.buttons.labeled(L10n.Common.edit)
            XCTAssertTrue(edit.waitToAppear())
            edit.click()
            let editor = sheet.textViews.firstMatch
            XCTAssertTrue(editor.waitToAppear(), "Edit should make the text editable")
            app.typeText(Constants.newFileText)
            app.typeKey(XCUIKeyboardKey.escape, modifierFlags: [])
            let dontSave = app.windows.buttons.titled(L10n.TextPreview.dontSave)
            XCTAssertTrue(dontSave.waitToAppear(), "Closing with unsaved edits should ask to save")
            dontSave.click()
            XCTAssertTrue(sheet.waitToVanish(), "Don't Save should close the preview")
        }
    }
#endif
