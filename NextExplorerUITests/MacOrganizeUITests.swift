#if os(macOS)
    import CoreModels
    import Localization
    import XCTest

    final class MacOrganizeUITests: MacUITestCase {
        func testAFolderAddedToFavoritesOpensFromThereAndLeaves() {
            let app = launchApp()
            let photos = text(Fixture.folderAlt, in: app)
            XCTAssertTrue(photos.waitToAppear())
            let add = contextMenuItem(L10n.Browse.actionAddToFavorites, in: app)
            openContextMenu(on: photos, in: app, until: add)
            add.click()

            sidebarItem(L10n.Tab.favorites, in: app).click()
            let favorite = text(Fixture.folderAlt, in: app)
            XCTAssertTrue(favorite.waitToAppear(), "The folder is listed in Favorites")
            favorite.doubleClick()
            XCTAssertTrue(enabledEnclosingFolder(in: app).waitToAppear(), "Double clicking a favorite opens its folder")

            backButton(in: app).click()
            XCTAssertTrue(favorite.waitToAppear())
            let remove = contextMenuItem(L10n.Browse.actionRemoveFromFavorites, in: app)
            openContextMenu(on: favorite, in: app, until: remove)
            remove.click()
            XCTAssertTrue(favorite.waitToVanish(), "Remove from Favorites takes it off the list")
        }

        func testACopiedFilePastesIntoAnotherFolder() {
            let app = launchApp()
            openDocuments(in: app)
            let image = text(UITestFixture.File.beach.name, in: app)
            XCTAssertTrue(image.waitToAppear())
            image.click()
            app.typeKey(Constants.copyKey, modifierFlags: .command)

            let invoices = text(UITestFixture.Folder.invoices.name, in: app)
            invoices.doubleClick()
            let year = text(UITestFixture.Folder.invoices2025.name, in: app)
            XCTAssertTrue(year.waitToAppear(), "Invoices opens")
            XCTAssertFalse(image.exists, "Invoices starts without the image")
            year.click()
            app.typeKey(Constants.pasteKey, modifierFlags: .command)
            XCTAssertTrue(image.waitToAppear(), "⌘V pastes the copied file into the open folder")
        }

        func testMoveToOpensAFolderFromTheKeyboardMovesThereAndUndoes() {
            let app = launchApp()
            openDocuments(in: app)
            let file = text(Fixture.file, in: app)
            XCTAssertTrue(file.waitToAppear())
            let move = contextMenuItem(L10n.Browse.actionMoveTo, in: app)
            openContextMenu(on: file, in: app, until: move)
            move.click()

            let sheet = app.sheets.firstMatch
            XCTAssertTrue(sheet.waitToAppear(), "Move opens the folder picker")
            let invoices = sheet.buttons.labeled(UITestFixture.Folder.invoices.name)
            XCTAssertTrue(invoices.waitToAppear(), "The picker opens on the current folder")
            invoices.click()
            app.typeKey(XCUIKeyboardKey.downArrow, modifierFlags: .command)
            XCTAssertTrue(
                sheet.buttons.labeled(UITestFixture.Folder.invoices2025.name).waitToAppear(),
                "⌘↓ opens the selected folder"
            )
            sheet.buttons.labeled(L10n.Browse.destinationPickerConfirmMove).click()
            XCTAssertTrue(sheet.waitToVanish(), "Move Here closes the picker")
            XCTAssertTrue(file.waitToVanish(), "The moved file leaves Documents")

            app.typeKey(Constants.undoKey, modifierFlags: .command)
            XCTAssertTrue(file.waitToAppear(), "⌘Z brings the moved file back")
        }
    }
#endif
