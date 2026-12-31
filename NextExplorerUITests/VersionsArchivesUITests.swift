#if os(iOS)
    import CoreModels
    import Localization
    import XCTest

    final class VersionsArchivesUITests: UITestCase {
        private static let archive = UITestFixture.File.siteBackup.name

        func testAnOlderVersionRestoresAfterAQuestion() {
            let app = launchApp()
            let browse = BrowseScreen(app: app)
            openFolder(Fixture.folder, in: browse)
            XCTAssertTrue(scrollTo(browse.row(Fixture.file), in: app))
            openMoreActions(of: browse.row(Fixture.file), in: app, until: browse.versionsAction)
            browse.versionsAction.tap()

            let versionMenu = app.labeledButton(L10n.FileInfo.versionActions)
            XCTAssertTrue(versionMenu.waitToAppear(), "Versions lists what the server kept")
            let restore = app.labeledButton(L10n.FileInfo.versionRestore)
            openMenu({ versionMenu.tap() }, until: restore)
            restore.tap()

            let confirm = app.buttons[AccessibilityIdentifiers.Alert.confirm].firstMatch
            XCTAssertTrue(confirm.waitToAppear(), "Restore asks first")
            confirm.tap()
            XCTAssertTrue(
                app.staticTexts
                    .containing(
                        L10n.FileInfo.versionRestored(Fixture.file)
                            .trimmingCharacters(in: .punctuationCharacters)
                    )
                    .waitToAppear(),
                "The restored version is confirmed by name"
            )
        }

        func testAZipOpensToItsEntriesAndExtractsBesideItself() {
            let app = launchApp()
            let browse = BrowseScreen(app: app)
            openFolder(UITestFixture.Folder.projects.name, in: browse)
            XCTAssertTrue(scrollTo(browse.row(Self.archive), in: app))
            let open = app.labeledButton(L10n.Browse.open)
            openMenu({ browse.item(Self.archive).tap() }, until: open)
            open.tap()
            let entry = app.staticTexts[UITestFixture.File.index.name].firstMatch
            XCTAssertTrue(entry.waitToAppear(), "Opening the zip lists what it holds")

            app.buttons.matching(NSPredicate(format: "label == %@", L10n.Common.close))
                .allElementsBoundByIndex.last { $0.isHittable }?.tap()
            XCTAssertTrue(entry.waitToVanish(), "Close leaves the zip")
            XCTAssertTrue(open.waitToBeHittable(), "The zip's page is back")
            browse.previewBackButton.tap()

            let extract = app.labeledButton(L10n.Browse.actionExtractHere)
            openMoreActions(of: browse.row(Self.archive), in: app, until: extract)
            extract.tap()
            XCTAssertTrue(
                browse.item(UITestFixture.File.siteBackup.stem).waitToAppear(),
                "Extract here adds the zip's folder"
            )
        }
    }
#endif
