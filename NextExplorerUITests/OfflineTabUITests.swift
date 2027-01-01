#if os(iOS)
    import CoreModels
    import Localization
    import XCTest

    /// Offline and Save to Device on iPhone: the per item actions, the Offline tab that replaced
    /// Downloads, and files an earlier version saved into the app, which must keep listing and deleting.
    final class OfflineTabUITests: UITestCase {
        private let legacyName = "legacy-report.pdf"

        private func pin(_ name: String, in app: XCUIApplication) {
            let browse = BrowseScreen(app: app)
            XCTAssertTrue(browse.item(name).waitToAppear())
            openMenu({ browse.row(name).longPress() }, until: browse.availableOfflineAction)
            browse.availableOfflineAction.tap()
        }

        private func previewMenu(_ name: String, in app: XCUIApplication) -> XCUIElement {
            guard UITestDevice.isPad else {
                return app.navigationBars.descendants(matching: .any).labeled(name)
            }
            let menus = app.buttons.matching(NSPredicate(format: "label == %@", L10n.Common.more))
            return menus.allElementsBoundByIndex.last(where: \.isHittable) ?? menus.firstMatch
        }

        func testPinnedAndEarlierFilesListTogetherAndEachLeavesTheTab() {
            let app = launchApp(auth: .loggedIn, scenario: .normal, legacyDownloads: true)
            pin(Fixture.file, in: app)

            let offline = OfflineTabScreen(app: app)
            selectTab(TabBar(app: app).downloads, until: offline.row(Fixture.file))
            XCTAssertTrue(offline.row(Fixture.file).waitToAppear(), "A pinned file is listed in the Offline tab")
            XCTAssertTrue(offline.row(legacyName).exists, "A file saved before the Offline tab must still be listed")
            if !UITestDevice.isPad {
                XCTAssertTrue(offline.savedEarlierHeader.exists, "Earlier downloads get their own heading")
            }

            openMenu({ offline.row(legacyName).press(forDuration: 1) }, until: offline.removeConfirmButton)
            offline.removeConfirmButton.tap()
            XCTAssertTrue(offline.removeConfirmMessage.waitToAppear(), "Removing a saved file asks first")
            BrowseScreen(app: app).availableOfflineAction.tap()
            XCTAssertTrue(offline.removeConfirmMessage.waitToVanish())
            XCTAssertTrue(offline.row(legacyName).exists, "Nothing leaves before the confirmation")

            offline.row(legacyName).swipeLeft()
            let swipeAction = offline.savedFileSwipeAction(legacyName)
            XCTAssertTrue(swipeAction.waitToAppear(), "The swipe offers to take the saved file off")
            swipeAction.tap()
            XCTAssertTrue(offline.removeConfirmMessage.waitToAppear(), "The swipe asks first too")
            offline.alertConfirmButton.tap()
            XCTAssertTrue(offline.row(legacyName).waitToVanish(), "A confirmed removal takes the saved file off")

            offline.row(Fixture.file).swipeLeft()
            XCTAssertTrue(offline.removeAction.waitToAppear())
            offline.removeAction.tap()
            XCTAssertTrue(offline.removeConfirmMessage.waitToAppear(), "Removing from the tab asks first")
            offline.alertConfirmButton.tap()
            XCTAssertTrue(offline.row(Fixture.file).waitToVanish(), "A confirmed removal takes the file off the tab")
            XCTAssertTrue(offline.emptyMessage.waitToAppear(), "With nothing left the tab shows its empty state")
        }

        func testAPinnedFileMarksTheTabOpensFromItAndLeavesFromItsPreview() {
            let app = launchApp(auth: .loggedIn, scenario: .normal)
            let browse = BrowseScreen(app: app)
            pin(Fixture.file, in: app)

            let tab = TabBar(app: app).downloads
            let marked = NSPredicate(format: "value CONTAINS %@", L10n.Offline.newFilesBadge)
            XCTAssertTrue(waitUntil(marked, on: tab), "A finished run marks the Offline tab")
            let offline = OfflineTabScreen(app: app)
            selectTab(tab, until: offline.row(Fixture.file))
            XCTAssertTrue(
                waitUntil(NSCompoundPredicate(notPredicateWithSubpredicate: marked), on: tab),
                "Opening Offline clears it"
            )

            offline.row(Fixture.file).tap()
            XCTAssertTrue(browse.previewBackButton.waitToAppear(), "Tapping a pinned file opens its preview")
            browse.previewBackButton.tap()
            XCTAssertTrue(offline.row(Fixture.file).waitToAppear(), "Closing the preview returns to the Offline tab")

            offline.row(Fixture.file).tap()
            XCTAssertTrue(browse.previewBackButton.waitToAppear())
            openMenu({ previewMenu(Fixture.file, in: app).tap() }, until: browse.removeFromOfflineAction)
            browse.removeFromOfflineAction.tap()
            XCTAssertTrue(browse.removeOfflineConfirmButton.waitToAppear(), "Removing asks first")
            browse.removeOfflineConfirmButton.tap()
            XCTAssertTrue(browse.previewBackButton.waitToVanish(), "The preview closes once its file leaves the tab")
            XCTAssertTrue(offline.row(Fixture.file).waitToVanish(), "The file is no longer listed as offline")
        }

        func testContextMenusOfferTheRightOfflineActions() {
            let app = launchApp(auth: .loggedIn, scenario: .normal)
            let browse = BrowseScreen(app: app)
            XCTAssertTrue(browse.item(Fixture.file).waitToAppear())
            openMenu({ browse.row(Fixture.file).longPress() }, until: browse.saveToDeviceAction)
            XCTAssertTrue(browse.availableOfflineAction.exists, "Offline is its own action next to Save to Device")
            browse.availableOfflineAction.tap()

            openMenu({ browse.row(Fixture.file).longPress() }, until: browse.removeFromOfflineAction)
            browse.removeFromOfflineAction.tap()
            XCTAssertTrue(browse.removeOfflineConfirmButton.waitToAppear(), "Removing must ask first")
            browse.availableOfflineAction.tap()
            XCTAssertTrue(browse.removeOfflineConfirmButton.waitToVanish())

            openMenu({ browse.row(Fixture.file).longPress() }, until: browse.removeFromOfflineAction)
            browse.removeFromOfflineAction.tap()
            XCTAssertTrue(
                browse.removeOfflineConfirmButton.waitToAppear(),
                "Cancelling kept the file available offline"
            )
            browse.removeOfflineConfirmButton.tap()
            XCTAssertTrue(browse.removeOfflineConfirmButton.waitToVanish())

            openMenu({ browse.row(Fixture.file).longPress() }, until: browse.availableOfflineAction)
            XCTAssertTrue(browse.saveToDeviceAction.exists, "After removal the file can be made available again")
            browse.availableOfflineAction.tap()

            openMenu({ browse.row(Fixture.folder).longPress() }, until: browse.availableOfflineAction)
            XCTAssertFalse(browse.saveToDeviceAction.exists, "Save to Device takes files only")
        }

        func testAPinnedFolderOpensFromTheTabAndComesOffThroughAFileInside() {
            let app = launchApp(auth: .loggedIn, scenario: .normal)
            let browse = BrowseScreen(app: app)
            pin(Fixture.folder, in: app)

            let offline = OfflineTabScreen(app: app)
            selectTab(TabBar(app: app).downloads, until: offline.row(Fixture.folder))
            offline.row(Fixture.folder).tap()
            XCTAssertTrue(offline.backButton.waitToAppear(), "Tapping a pinned folder opens it, with a way back")
            offline.backButton.tap()
            XCTAssertTrue(offline.row(Fixture.folder).waitToAppear(), "Back returns to the Offline list")

            selectTab(TabBar(app: app).browse, until: browse.item(Fixture.folder))
            browse.revealSearchField()
            browse.searchField.clearAndType(Fixture.fileSearchTerm)
            XCTAssertTrue(browse.item(Fixture.searchHit).waitToAppear())
            browse.item(Fixture.searchHit).tap()
            XCTAssertTrue(browse.previewBackButton.waitToAppear(), "The file opens in its preview")

            openMenu({ previewMenu(Fixture.searchHit, in: app).tap() }, until: browse.removeFromOfflineAction)
            XCTAssertTrue(browse.removeFromOfflineAction.isEnabled, "A file kept through its folder can be removed")
            browse.removeFromOfflineAction.tap()
            XCTAssertTrue(browse.removeOfflineConfirmButton.waitToAppear(), "Removing asks first")
            XCTAssertTrue(
                app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", Fixture.folder)).firstMatch.exists,
                "The confirmation names the folder that comes off the device"
            )
            browse.removeOfflineConfirmButton.tap()
            XCTAssertTrue(browse.removeOfflineConfirmButton.waitToVanish())
        }

        func testPinnedItemsPickedInSelectModeAreRemovedFromOfflineOnly() {
            let app = launchApp(auth: .loggedIn, scenario: .normal, legacyDownloads: true)
            let browse = BrowseScreen(app: app)
            pin(Fixture.file, in: app)

            let offline = OfflineTabScreen(app: app)
            selectTab(TabBar(app: app).downloads, until: offline.row(Fixture.file))
            beginSelecting(in: browse)

            let remove = offline.removeFromOfflineSelectionButton
            XCTAssertTrue(offline.row(Fixture.file).waitToAppear())
            XCTAssertFalse(remove.exists, "With nothing picked the bar offers nothing")
            offline.row(Fixture.file).tap()
            XCTAssertTrue(remove.waitToAppear(), "A picked pinned item offers Remove from Offline")
            XCTAssertTrue(remove.isEnabled(within: UITestTimeout.standard), "It can be tapped")

            remove.tap()
            XCTAssertTrue(offline.removeConfirmButton.waitToAppear(), "Removing asks first")
            offline.removeConfirmButton.tap()

            XCTAssertTrue(offline.row(Fixture.file).waitToVanish(), "The pinned item leaves the tab")
            XCTAssertTrue(remove.waitToVanish(), "Select mode ends once it is removed")
            XCTAssertTrue(offline.row(legacyName).exists, "Files saved earlier stay")
        }
    }
#endif
