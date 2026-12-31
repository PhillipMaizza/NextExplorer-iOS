#if os(macOS)
    import CoreModels
    import Localization
    import XCTest

    final class MacTransfersUITests: MacUITestCase {
        private enum SystemFile {
            static let name = "SystemVersion.plist"
            static let path = "/System/Library/CoreServices/\(name)"
        }

        func testDownloadSavesTheFileInTheChosenFolder() {
            let app = launchApp()
            openDocuments(in: app)
            let file = text(Fixture.file, in: app)
            XCTAssertTrue(file.waitToAppear())
            let download = contextMenuItem(L10n.Browse.actionDownload, in: app)
            openContextMenu(on: file, in: app, until: download)
            download.click()
            XCTAssertTrue(
                text(L10n.Browse.downloadSavedTo(UITestFixture.saveFolderName), in: app).waitToAppear(),
                "A finished download says where the file went"
            )
        }

        func testAFilePickedInTheSystemPanelIsUploadedAndListed() {
            let app = launchApp()
            openDocuments(in: app)
            XCTAssertFalse(text(SystemFile.name, in: app).exists, "The folder starts without the file")
            let upload = app.buttons[AccessibilityIdentifiers.Browse.uploadMenu].firstMatch
            XCTAssertTrue(upload.waitToAppear())
            upload.click()

            let panel = app.sheets.firstMatch
            XCTAssertTrue(panel.waitToAppear(), "Upload opens the system file panel")
            app.typeKey(Constants.goToFolderKey, modifierFlags: [.command, .shift])
            let pathField = panel.sheets.firstMatch.textFields.firstMatch
            XCTAssertTrue(pathField.waitToAppear(), "The panel asks for a path")
            pathField.typeText(SystemFile.path)
            pathField.typeKey(XCUIKeyboardKey.return, modifierFlags: [])
            XCTAssertTrue(pathField.waitToVanish())
            app.typeKey(XCUIKeyboardKey.return, modifierFlags: [])

            XCTAssertTrue(panel.waitToVanish(), "Choosing the file closes the panel")
            XCTAssertTrue(text(L10n.Uploads.complete, in: app).waitToAppear(), "The upload says it finished")
            XCTAssertTrue(text(SystemFile.name, in: app).waitToAppear(), "The folder lists the uploaded file")
        }
    }
#endif
