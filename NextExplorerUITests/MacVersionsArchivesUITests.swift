#if os(macOS)
    import CoreModels
    import Localization
    import XCTest

    final class MacVersionsArchivesUITests: MacUITestCase {
        private static let projects = UITestFixture.Folder.projects.name
        private static let website = UITestFixture.Folder.website.name
        private static let archive = UITestFixture.File.siteBackup.name
        private static let archiveEntry = UITestFixture.File.index.name

        func testAnOlderVersionRestoresFromTheVersionsMenu() {
            let app = launchApp()
            openDocuments(in: app)
            let file = text(Fixture.file, in: app)
            XCTAssertTrue(file.waitToAppear())
            file.click()
            let versions = contextMenuItem(L10n.Browse.actionVersions, in: app)
            openContextMenu(on: file, in: app, until: versions)
            versions.hover()

            let showAll = contextMenuItem(L10n.Browse.actionShowAllVersions, in: app)
            XCTAssertTrue(showAll.waitToAppear(), "Versions opens its submenu")
            let newest = app.windows.matching(identifier: AccessibilityIdentifiers.ContextMenu.panel)
                .containing(NSPredicate(format: "label == %@", L10n.Browse.actionShowAllVersions))
                .staticTexts.element(boundBy: 0)
            XCTAssertTrue(newest.waitToAppear(), "The submenu lists the file's versions")
            newest.hover()
            let restore = contextMenuItem(L10n.FileInfo.versionRestore, in: app)
            XCTAssertTrue(restore.waitToAppear(), "A version offers Restore")
            restore.click()

            let confirm = app.labeledButton(L10n.FileInfo.restoreConfirm)
            XCTAssertTrue(confirm.waitToAppear(), "Restore asks first")
            confirm.click()
            XCTAssertTrue(confirm.waitToVanish(), "Confirming restores and closes the question")
            XCTAssertTrue(file.exists, "The file stays listed")
        }

        func testAZipOpensToItsEntriesExtractsHereAndAFolderCompresses() {
            let app = launchApp()
            let projects = text(Self.projects, in: app)
            XCTAssertTrue(projects.waitToAppear())
            projects.waitToBeHittable()
            projects.doubleClick()
            let zip = text(Self.archive, in: app)
            XCTAssertTrue(zip.waitToAppear(), "Projects lists the zip")

            zip.click()
            app.typeKey(XCUIKeyboardKey.space, modifierFlags: [])
            let peek = app.descendants(matching: .any)[AccessibilityIdentifiers.Browse.peekCard]
            XCTAssertTrue(peek.waitToAppear(), "Space peeks at the zip")
            app.typeKey(XCUIKeyboardKey.return, modifierFlags: [])
            XCTAssertTrue(
                app.buttons.containing(Self.archiveEntry).waitToAppear(),
                "Opening the zip lists what it holds"
            )
            app.typeKey(XCUIKeyboardKey.escape, modifierFlags: [])
            XCTAssertTrue(app.buttons.containing(Self.archiveEntry).waitToVanish(), "Esc closes the archive")

            let extract = contextMenuItem(L10n.Browse.actionExtractHere, in: app)
            openContextMenu(on: zip, in: app, until: extract)
            extract.click()
            let extracted = (Self.archive as NSString).deletingPathExtension
            XCTAssertTrue(text(extracted, in: app).waitToAppear(), "Extract here adds the zip's folder")

            let website = text(Self.website, in: app)
            let compress = contextMenuItem(L10n.Browse.actionCompress, in: app)
            openContextMenu(on: website, in: app, until: compress)
            compress.click()
            XCTAssertTrue(
                text("\(Self.website).zip", in: app).waitToAppear(),
                "Compress adds a zip of the folder beside it"
            )
        }
    }
#endif
