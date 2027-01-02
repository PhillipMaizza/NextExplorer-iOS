#if os(iOS)
    import CoreModels
    import Localization
    import XCTest

    /// Critical path: the row context menu and its actions (rename, share, delete), driven against
    /// the mocked files client.
    final class FileActionsUITests: UITestCase {
        func testRowMenuActionsTakeEffect() {
            let app = launchApp(auth: .loggedIn, scenario: .normal)
            let browse = BrowseScreen(app: app)
            let zip = "\(Fixture.file).zip"

            // Only folders can be favorited; Photos is not a favorite in the fixture.
            XCTAssertTrue(browse.item(Fixture.folderAlt).waitToAppear())
            openMoreActions(of: browse.row(Fixture.folderAlt), in: app, until: browse.addToFavoritesAction)
            browse.addToFavoritesAction.tap()
            openMoreActions(of: browse.row(Fixture.folderAlt), in: app, until: browse.removeFromFavoritesAction)
            XCTAssertTrue(browse.removeFromFavoritesAction.exists, "Favoriting should flip the menu to Remove")
            browse.removeFromFavoritesAction.tap()
            XCTAssertTrue(browse.removeFromFavoritesAction.waitToVanish())

            openFolder(Fixture.folder, in: browse)
            XCTAssertTrue(scrollTo(browse.row(Fixture.file), in: app))
            openMenu({ browse.row(Fixture.file).longPress() }, until: browse.deleteAction)
            if !UITestDevice.isPad {
                XCTAssertTrue(browse.deleteAction.isHittable, "Delete is in view without scrolling the menu")
                XCTAssertFalse(browse.compressAction.exists, "Compress waits under More")
                app.labeledButton(L10n.Common.more).tap()
                XCTAssertTrue(browse.compressAction.waitToAppear())
            }
            browse.compressAction.tap()
            XCTAssertTrue(browse.item(zip).waitToAppear(), "Compressing should add a .zip to the listing")

            openMenu({ browse.row(zip).longPress() }, until: browse.deleteAction)
            browse.deleteAction.tap()
            XCTAssertTrue(browse.deleteConfirmButton.waitToAppear())
            browse.deleteConfirmButton.tap()
            XCTAssertTrue(browse.item(zip).waitToVanish(), "A confirmed delete should remove the row")

            openMenu({ browse.row(Fixture.file).longPress() }, until: browse.renameAction)
            browse.renameAction.tap()
            XCTAssertTrue(browse.renameNameField.waitToAppear())
            browse.renameNameField.clearAndType("renamed.txt")
            browse.renameConfirm.tap()
            XCTAssertTrue(browse.renameNameField.waitToVanish(), "A successful rename should dismiss the sheet")

            createShareLink(app, browse)
        }

        func testPermissionBoxesSayTheirNameAndState() throws {
            try XCTSkipIf(UITestDevice.isPad, "The iPad dialog draws labelled toggles")
            let app = launchApp(auth: .loggedIn, scenario: .normal)
            let browse = BrowseScreen(app: app)
            let permissions = app.labeledButton(L10n.Browse.actionPermissions)
            openFolder(Fixture.folder, in: browse)
            XCTAssertTrue(scrollTo(browse.row(Fixture.file), in: app))

            openMenu({ browse.row(Fixture.file).longPress() }, until: browse.deleteAction)
            app.labeledButton(L10n.Common.more).tap()
            XCTAssertTrue(permissions.waitToAppear())
            permissions.tap()

            let ownerCanRead = app.buttons[L10n.Common.pair(L10n.Permissions.scopeOwner, L10n.Permissions.rightRead)]
            XCTAssertTrue(ownerCanRead.waitToAppear(), "VoiceOver hears whose right a box is for")
            let wasOn = ownerCanRead.isSelected
            ownerCanRead.tap()
            XCTAssertTrue(
                waitUntil(NSPredicate(format: "isSelected == %@", NSNumber(value: !wasOn)), on: ownerCanRead),
                "VoiceOver hears the box change"
            )
        }

        func testTheShareFormKeepsItsLabelAndDoneOnlyClosesTheKeyboard() throws {
            try XCTSkipIf(UITestDevice.isPad, "The iPad dialog has no Done key")
            let app = launchApp(auth: .loggedIn, scenario: .normal)
            let browse = BrowseScreen(app: app)
            openFolder(Fixture.folder, in: browse)
            XCTAssertTrue(scrollTo(browse.row(Fixture.file), in: app))
            openMenu({ browse.row(Fixture.file).longPress() }, until: browse.shareAction)
            browse.shareAction.tap()
            XCTAssertTrue(browse.createShareSubmit.waitToAppear())

            let label = app.textFields[L10n.CreateShare.sectionLabel]
            label.tap()
            label.typeText("Trip\n")
            XCTAssertTrue(app.keyboards.firstMatch.waitToVanish())
            XCTAssertTrue(browse.createShareSubmit.exists, "Done creates no link")

            XCUIDevice.shared.press(.home)
            app.activate()
            XCTAssertTrue(browse.createShareSubmit.waitToAppear())
            XCTAssertEqual(label.value as? String, "\(Fixture.file)Trip", "Coming back keeps what was typed")
        }

        private func createShareLink(_ app: XCUIApplication, _ browse: BrowseScreen) {
            XCTAssertTrue(scrollTo(browse.row(Fixture.nextFile), in: app))
            openMenu({ browse.row(Fixture.nextFile).longPress() }, until: browse.shareAction)
            browse.shareAction.tap()
            XCTAssertTrue(browse.createShareSubmit.waitToAppear(), "Share should present the create link sheet")
            let viewInShared = app.labeledButton(L10n.CreateShare.viewInShared)
            openMenu({ browse.createShareSubmit.tap() }, until: viewInShared)
            viewInShared.tap()
            let shared = SharedScreen(app: app)
            XCTAssertTrue(shared.filter("all").waitToAppear(), "View in Shared opens the Shared tab")
            XCTAssertTrue(shared.item(Fixture.nextFile).waitToAppear(), "The new link is listed in Shared")
        }
    }
#endif
