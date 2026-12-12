#if os(iOS)
    import CoreModels
    import Localization
    import XCTest

    /// The trash against the mocked server: a deleted file lands there and comes back from it.
    final class TrashUITests: UITestCase {
        private typealias Entry = UITestFixture.TrashEntry

        private func openTrash(_ app: XCUIApplication) -> BrowseScreen {
            let browse = BrowseScreen(app: app)
            if UITestDevice.isPad {
                let trash = app.descendants(matching: .any)[AccessibilityIdentifiers.Tab.trash].firstMatch
                selectTab(trash, until: app.labeledButton(L10n.Trash.emptyTrash))
            } else {
                XCTAssertTrue(browse.trashButton.waitToAppear(), "The Browse root toolbar should offer the Trash")
                browse.trashButton.tap()
            }
            return browse
        }

        func testADeletedFileIsRestoredAndTheSeededTrashOpensAFolderAndEmpties() {
            let app = launchApp()
            let browse = BrowseScreen(app: app)
            openFolder(Fixture.folder, in: browse)
            XCTAssertTrue(scrollTo(browse.row(Fixture.file), in: app))
            openMenu({ browse.row(Fixture.file).longPress() }, until: browse.deleteAction)
            browse.deleteAction.tap()
            XCTAssertTrue(browse.deleteConfirmButton.waitToAppear())
            browse.deleteConfirmButton.tap()
            XCTAssertTrue(browse.item(Fixture.file).waitToVanish(), "A confirmed delete should remove the row")
            browse.backButton.tap()
            restoreFromTrash(app, browse)
            checkSeededEntries(app, browse)
            openDeletedFolderAndEmpty(app, browse)
        }

        private func restoreFromTrash(_ app: XCUIApplication, _ browse: BrowseScreen) {
            _ = openTrash(app)
            XCTAssertTrue(browse.item(Fixture.file).waitToAppear(), "The deleted file should be in the trash")
            let restore = app.labeledButton(L10n.Trash.restore)
            openMenu({ browse.row(Fixture.file).longPress() }, until: restore)
            restore.tap()
            XCTAssertTrue(browse.item(Fixture.file).waitToVanish(), "The restored file should leave the trash")
        }

        private func checkSeededEntries(_ app: XCUIApplication, _ browse: BrowseScreen) {
            for entry in Entry.allCases {
                XCTAssertTrue(scrollTo(browse.item(entry.name), in: app), "\(entry) is in the trash")
            }
            XCTAssertTrue(app.staticTexts.showingPart(L10n.Trash.removedToday).exists, "One item goes today")
            XCTAssertTrue(app.staticTexts.showingPart(L10n.Trash.unavailable).exists, "One sits on an unmounted volume")
            if !UITestDevice.isPad {
                XCTAssertTrue(
                    app.staticTexts.showingPart(L10n.Trash.deletedByShareLink).exists,
                    "One came in through a link"
                )
                XCTAssertTrue(
                    app.staticTexts.showingPart(Entry.otherPerson.displayName).exists,
                    "One was deleted by someone else"
                )
            }
            XCTAssertTrue(app.staticTexts.showingPart(L10n.Trash.sharesBadge).exists, "One had share links")
        }

        private func openDeletedFolderAndEmpty(_ app: XCUIApplication, _ browse: BrowseScreen) {
            XCTAssertTrue(scrollTo(browse.item(Entry.oldPhotos.name), in: app))
            let inside = browse.item(UITestFixture.TrashedPhotosEntry.shotList.name)
            if UITestDevice.isPad {
                browse.item(Entry.oldPhotos.name).tap()
                XCTAssertTrue(inside.waitToAppear())
            } else {
                openMenu({ browse.item(Entry.oldPhotos.name).tap() }, until: inside)
            }
            for entry in UITestFixture.TrashedPhotosEntry.allCases {
                XCTAssertTrue(browse.item(entry.name).exists, "\(entry) is inside the deleted folder")
            }
            let empty = app.labeledButton(L10n.Trash.emptyTrash)
            if UITestDevice.isPad {
                app.labeledButton(L10n.Common.back).tap()
                empty.tap()
            } else {
                app.navigationBars.buttons.element(boundBy: 0).tap()
                openMenu({ app.navigationBars.buttons[L10n.Common.more].firstMatch.tap() }, until: empty)
                // A tap while the menu still slides in is dropped.
                empty.waitForFrameToSettle()
                empty.tap()
            }
            // The confirm button shares the menu item's label, so wait on the sheet's own title, which
            // reads as one with its message.
            XCTAssertTrue(
                app.descendants(matching: .any).showingPart(L10n.Trash.confirmEmptyTitle).waitToAppear(),
                "Empty Trash should ask first"
            )
            let confirm = app.buttons[AccessibilityIdentifiers.Alert.confirm].firstMatch
            if UITestDevice.isPad {
                confirm.tap()
            } else {
                app.labeledButton(L10n.Trash.emptyTrash).tap()
            }
            XCTAssertTrue(app.staticTexts[L10n.EmptyGuide.trashTitle].waitToAppear(), "The trash should be empty")

            if UITestDevice.isPad {
                selectTab(TabBar(app: app).browse, until: browse.item(Fixture.folder))
            } else {
                app.navigationBars.buttons.element(boundBy: 0).tap()
            }
            openFolder(Fixture.folder, in: browse)
            XCTAssertTrue(scrollTo(browse.row(Fixture.file), in: app), "The restored file should be back in its folder")
        }
    }
#endif
