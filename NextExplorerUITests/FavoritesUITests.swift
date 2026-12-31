#if os(iOS)
    import CoreModels
    import Localization
    import XCTest

    /// Critical path: the Favorites tab. Backed by the mocked favorites endpoint.
    final class FavoritesUITests: UITestCase {
        func testFavoritesListOpenJoinAndLeave() {
            let app = launchApp(auth: .loggedIn, scenario: .normal)
            let favorites = FavoritesScreen(app: app)
            let bills = favorites.item(UITestFixture.FavoriteLabel.invoices.rawValue)
            selectTab(TabBar(app: app).favorites, until: favorites.item(Fixture.folder))
            XCTAssertTrue(bills.waitToAppear(), "A label replaces the folder name")
            XCTAssertTrue(favorites.item(UITestFixture.FavoriteLabel.teamLibrary.rawValue).exists)
            XCTAssertTrue(
                favorites.item(UITestFixture.Folder.website.name).exists,
                "A nested folder shows its own name"
            )
            openMenu({ bills.tap() }, until: favorites.item(UITestFixture.Folder.invoices2025.name))
            app.navigationBars.buttons.firstMatch.tap()
            XCTAssertTrue(bills.waitToAppear(), "Back returns to the favorites")

            let browse = BrowseScreen(app: app)
            selectTab(TabBar(app: app).browse, until: browse.item(Fixture.folderAlt))
            openMoreActions(of: browse.row(Fixture.folderAlt), in: app, until: browse.addToFavoritesAction)
            browse.addToFavoritesAction.tap()
            selectTab(TabBar(app: app).favorites, until: favorites.item(Fixture.folderAlt))
            XCTAssertTrue(favorites.item(Fixture.folderAlt).exists, "A folder starred in Browse joins Favorites")

            let label = UITestFixture.FavoriteLabel.teamLibrary.rawValue
            openMenu({ favorites.item(label).longPress() }, until: favorites.removeAction)
            favorites.removeAction.tap()
            XCTAssertTrue(favorites.item(label).waitToVanish(), "A removed favorite leaves the list")
        }

        func testSearchKeepsTheCursorWhileResultsComeIn() {
            let app = launchApp(auth: .loggedIn, scenario: .normal)
            let browse = BrowseScreen(app: app)
            let favorites = FavoritesScreen(app: app)
            selectTab(TabBar(app: app).favorites, until: favorites.item(Fixture.folder))
            browse.revealSearchField()
            let field = app.hittableSearchField
            XCTAssertTrue(field.waitToAppear())
            field.tap()

            let query = Fixture.searchQuery
            field.typeText(String(query.prefix(2)))
            XCTAssertTrue(favorites.item(Fixture.searchHit).waitToAppear())
            app.typeText(String(query.dropFirst(2)))
            XCTAssertEqual(field.value as? String, query, "The field keeps the cursor when the results appear")
        }
    }
#endif
