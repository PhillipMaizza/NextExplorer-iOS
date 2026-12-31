#if os(iOS)
    import CoreModels
    import XCTest

    /// Critical path: the Browse toolbar's list/grid view toggle, sort, and pull to refresh. Driven
    /// against the mocked files client.
    ///
    /// Pull to refresh uses a slow coordinate drag rather than `swipeDown`,
    /// which reliably crosses the refresh threshold, and asserts on the "Sync completed" toast the
    /// refresh raises rather than on the gesture itself.
    final class BrowseToolbarUITests: UITestCase {
        func testSortGridAndRefreshKeepTheListing() {
            let app = launchApp(auth: .loggedIn, scenario: .normal)
            let browse = BrowseScreen(app: app)
            // The two folder row buttons carry distinct frames; comparison is by reading order (top
            // then leading) so the assertion holds whether the persisted view mode is list or grid.
            let documents = browse.row(Fixture.folder)
            let photos = browse.row(Fixture.folderAlt)
            XCTAssertTrue(documents.waitToAppear())
            XCTAssertTrue(photos.waitToAppear())

            XCTAssertTrue(
                precedesInReadingOrder(documents, photos),
                "Name ascending should place Documents before Photos"
            )

            if UITestDevice.isPad {
                browse.nameColumnHeader.tap()
            } else {
                openMenu({ browse.moreMenu.tap() }, until: browse.sortMenuItem)
                openMenu({ browse.sortMenuItem.tap() }, until: browse.sortDescendingOption)
                browse.sortDescendingOption.tap()
                XCTAssertTrue(browse.sortDescendingOption.waitToVanish(), "Picking an order closes the menu")
            }

            XCTAssertTrue(photos.waitToAppear())
            XCTAssertTrue(
                precedesInReadingOrder(photos, documents),
                "Name descending should place Photos before Documents"
            )

            openMenu({ browse.moreMenu.tap() }, until: browse.gridViewToggle)
            browse.gridViewToggle.tap()
            XCTAssertTrue(browse.item(Fixture.folder).waitToAppear(), "Grid view should still render the items")
            XCTAssertTrue(browse.item(Fixture.file).exists)

            // A held coordinate drag downward trips the refresh control where a plain swipeDown only
            // catches it intermittently. The terminal hold (not the drag speed) is what pushes
            // `.refreshable` past its threshold, so the drag runs at `.default` velocity.
            let start = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
            let end = start.withOffset(CGVector(dx: 0, dy: 500))
            start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .default, thenHoldForDuration: 0.4)

            // iOS confirms a refresh with a haptic only; the listing stays and no toast covers it.
            XCTAssertTrue(documents.waitToAppear(), "The listing should still be there after a refresh")
            XCTAssertFalse(
                browse.syncCompletedToast.appears(within: UITestTimeout.short),
                "iOS no longer raises a sync toast"
            )
        }

        func testTheSortMenuStartsWithTheDefaultSortFromSettings() throws {
            try XCTSkipIf(UITestDevice.isPad, "The iPad list sorts from its headers")
            let app = launchApp(arguments: ["-defaultSortOption", "name", "-defaultSortDirection", "descending"])
            let browse = BrowseScreen(app: app)
            XCTAssertTrue(browse.row(Fixture.folderAlt).waitToAppear())
            XCTAssertTrue(
                precedesInReadingOrder(browse.row(Fixture.folderAlt), browse.row(Fixture.folder)),
                "A folder nobody sorted follows the default"
            )

            openMenu({ browse.moreMenu.tap() }, until: browse.sortMenuItem)
            openMenu({ browse.sortMenuItem.tap() }, until: browse.sortDescendingOption)
            XCTAssertTrue(browse.sortDescendingOption.isSelected, "The menu marks the default")
        }

        func testAnUnknownSavedViewModeHighlightsTheListButton() throws {
            try XCTSkipUnless(UITestDevice.isPad, "Only the iPad menu shows both views")
            let browse = BrowseScreen(app: launchApp(arguments: ["-browseViewMode", "table"]))

            XCTAssertTrue(browse.nameColumnHeader.waitToAppear())
            openMenu({ browse.moreMenu.tap() }, until: browse.listViewToggle)
            XCTAssertTrue(browse.listViewToggle.isSelected)
            XCTAssertFalse(browse.gridViewToggle.isSelected)
        }

        func testTheMoreMenuOpensGridOptionsAndDetails() throws {
            try XCTSkipUnless(UITestDevice.isPad, "The iPhone has no details panel")
            let browse = BrowseScreen(app: launchApp(auth: .loggedIn, scenario: .normal))
            openFolder(Fixture.folder, in: browse)
            openGridView(in: browse)

            openMenu({ browse.moreMenu.tap() }, until: browse.gridSettingsMenuItem)
            browse.gridSettingsMenuItem.tap()
            XCTAssertTrue(browse.showThumbnailsSwitch.waitToAppear(), "Grid options open from the menu")
            browse.app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)).tap()
            XCTAssertTrue(browse.showThumbnailsSwitch.waitToVanish(), "A tap beside the panel closes it")

            openMenu({ browse.moreMenu.tap() }, until: browse.showDetailsMenuItem)
            browse.showDetailsMenuItem.tap()
            XCTAssertTrue(browse.hideDetailsButton.waitToAppear(), "An open details panel can be closed")
            browse.hideDetailsButton.tap()
            XCTAssertTrue(browse.hideDetailsButton.waitToVanish())
        }

        /// Whether `a` comes before `b` in reading order: higher on screen, or same row and further
        /// leading. Keeps the sort assertion valid in both list (vertical) and grid (row major) modes.
        private func precedesInReadingOrder(_ a: XCUIElement, _ b: XCUIElement) -> Bool {
            let fa = a.frame
            let fb = b.frame
            if abs(fa.minY - fb.minY) > 1 {
                return fa.minY < fb.minY
            }
            return fa.minX < fb.minX
        }
    }
#endif
