#if os(iOS)
    import Localization
    import XCTest

    /// Critical path: the multi server account switcher in Settings. Presence of the switcher, opening
    /// the add account login sheet, and adding a second server so it appears alongside the first: all
    /// against the stateful mocked auth client.
    final class MultiServerUITests: UITestCase {
        func testTheSwitcherListsTheActiveAccountAndAddsASecond() {
            let app = launchApp(auth: .loggedIn)
            let settings = SettingsScreen(app: app)
            showAccounts(settings, in: app)

            XCTAssertTrue(settings.addAccountRow.waitToAppear(), "The switcher should offer an Add Account row")
            XCTAssertTrue(settings.accountRow(host: Fixture.serverHost).exists, "The active account should be listed")
            settings.addAccountRow.tap()
            let anotherServer = app.buttons.matching(
                NSPredicate(format: "label CONTAINS %@", L10n.MacSettings.anotherServer)
            ).firstMatch
            XCTAssertTrue(anotherServer.waitToAppear(), "Add Account asks where the new account is")
            anotherServer.tap()

            LoginScreen(app: app).signIn(host: Fixture.otherServerHost)

            // Adding a server adopts it as active and remounts the app on the new account.
            XCTAssertTrue(
                TabBar(app: app).browse.waitToAppear(),
                "Adding an account should reveal the app on the new account"
            )

            showAccounts(settings, in: app)
            XCTAssertTrue(
                settings.accountRow(host: Fixture.otherServerHost).waitToAppear(),
                "The newly added server should be listed"
            )
            XCTAssertTrue(
                settings.accountRow(host: Fixture.serverHost).exists,
                "The original account should still be listed"
            )
        }

        private func showAccounts(_ settings: SettingsScreen, in app: XCUIApplication) {
            let tab = TabBar(app: app).settings
            XCTAssertTrue(tab.waitToAppear(), "The Settings tab should show")
            if !settings.keepsAccountsInSidebar {
                selectTab(tab, until: settings.root)
            }
            settings.openAccounts()
        }
    }
#endif
