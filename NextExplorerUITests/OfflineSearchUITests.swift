#if os(iOS)
    import Localization
    import XCTest

    /// Search with files kept offline: what is on the device heads the results under "On device",
    /// the rest follow under "Remote", in the list and in the grid, and without a connection what was
    /// kept is still found.
    final class OfflineSearchUITests: UITestCase {
        private func pinFile(_ browse: BrowseScreen) {
            XCTAssertTrue(browse.item(Fixture.file).waitToAppear())
            openMenu({ browse.row(Fixture.file).longPress() }, until: browse.availableOfflineAction)
            browse.availableOfflineAction.tap()
        }

        private func search(_ browse: BrowseScreen) {
            XCTAssertTrue(browse.searchField.waitToAppear())
            browse.searchField.clearAndType(Fixture.fileSearchTerm)
        }

        private func clearSearch(_ browse: BrowseScreen) {
            browse.searchField.clearAndType("")
            XCTAssertTrue(browse.item(Fixture.file).waitToAppear())
        }

        func testAPinnedFileHeadsTheResultsInTheListAndTheGrid() {
            let app = launchApp()
            let browse = BrowseScreen(app: app)
            XCTAssertTrue(browse.item(Fixture.file).waitToAppear())
            search(browse)
            XCTAssertTrue(scrollTo(browse.item(Fixture.searchHit), in: app))
            XCTAssertFalse(browse.sectionHeader(L10n.Search.onDevice).exists, "One plain list when nothing is kept")
            XCTAssertFalse(browse.sectionHeader(L10n.Search.remote).exists)
            clearSearch(browse)

            pinFile(browse)
            search(browse)
            XCTAssertTrue(browse.sectionHeader(L10n.Search.onDevice).waitToAppear(), "Kept files get their own heading")
            XCTAssertTrue(browse.sectionHeader(L10n.Search.remote).exists, "The others are under Remote")
            XCTAssertTrue(browse.item(Fixture.file).exists, "The pinned file is listed")
            XCTAssertLessThan(
                browse.item(Fixture.file).firstMatch.frame.minY,
                browse.sectionHeader(L10n.Search.remote).frame.minY,
                "What is on the device comes first"
            )
            XCTAssertTrue(scrollTo(browse.item(Fixture.searchHit), in: app), "Server hits are listed too")
            clearSearch(browse)

            openMenu({ browse.moreMenu.tap() }, until: browse.gridViewToggle)
            browse.gridViewToggle.tap()
            search(browse)
            XCTAssertTrue(browse.sectionHeader(L10n.Search.onDevice).waitToAppear(), "The grid has the heading too")
            XCTAssertTrue(browse.sectionHeader(L10n.Search.remote).exists)
            XCTAssertTrue(scrollTo(browse.item(Fixture.searchHit), in: app))
        }

        func testOfflineAPinnedFileIsStillFoundAndOpens() {
            let app = launchApp(searchOffline: true)
            let browse = BrowseScreen(app: app)
            pinFile(browse)
            search(browse)

            XCTAssertTrue(
                browse.sectionHeader(L10n.Search.onDevice).waitToAppear(),
                "Without a connection the kept file is still found, as on the device"
            )
            XCTAssertTrue(browse.item(Fixture.file).exists)
            XCTAssertFalse(browse.item(Fixture.searchHit).exists, "Nothing the server alone knows is invented")

            browse.item(Fixture.file).tap()
            XCTAssertTrue(browse.previewBackButton.waitToAppear(), "The kept file opens from the results")
        }
    }
#endif
