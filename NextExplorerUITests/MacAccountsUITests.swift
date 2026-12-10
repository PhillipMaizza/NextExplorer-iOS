#if os(macOS)
    import CoreModels
    import Localization
    import XCTest

    final class MacAccountsUITests: MacUITestCase {
        private func reachCodePage() -> (app: XCUIApplication, login: LoginScreen) {
            let app = launchApp(auth: .loggedOut)
            let login = LoginScreen(app: app)
            login.signIn(identifier: Fixture.secondFactorIdentifier)
            XCTAssertTrue(login.codeField.waitToAppear(), "A right password on a 2FA account opens the code page")
            return (app, login)
        }

        func testLoginJourneyRevealsTheSidebar() {
            let app = launchApp(auth: .loggedOut)
            LoginScreen(app: app).signIn()
            XCTAssertTrue(
                sidebarItem(L10n.Tab.browse, in: app).waitToAppear(),
                "A successful login should reveal the sidebar"
            )
        }

        func testAWrongCodeIsRefusedAndARecoveryCodeSignsIn() {
            let (app, login) = reachCodePage()
            XCTAssertFalse(login.diagnosticsButton.exists, "The sign in log stays hidden until something fails")

            login.codeField.click()
            login.codeField.typeText(Fixture.wrongCode)
            XCTAssertTrue(text(L10n.Login.errorInvalidCode, in: app).waitToAppear(), "A wrong code says so")

            login.codeModeButton.click()
            login.codeField.clearAndType(Fixture.validRecoveryCode)
            login.codeSubmitButton.click()
            XCTAssertTrue(
                sidebarItem(L10n.Tab.browse, in: app).waitToAppear(),
                "A recovery code signs in from Verify"
            )
        }

        func testAddAccountSignsInASecondServerAndSwitchesBack() {
            let app = launchApp()
            XCTAssertTrue(text(Fixture.folder, in: app).waitToAppear())

            let addAccount = app.buttons[L10n.MacSettings.addAccount].firstMatch
            openAccountPanel(in: app, until: addAccount)
            addAccount.click()
            let anotherServer = accountRow(L10n.MacSettings.anotherServer, in: app)
            XCTAssertTrue(anotherServer.waitToAppear(), "Add Account lists the servers, then Another Server")
            anotherServer.click()

            let login = LoginScreen(app: app)
            XCTAssertTrue(login.hostField.waitToAppear(), "Add Account opens the sign in sheet")
            login.signIn(host: Fixture.otherServerHost)
            XCTAssertTrue(login.hostField.waitToVanish(), "Signing in closes the sheet")

            let original = accountRow(Fixture.serverHost, in: app)
            openAccountPanel(in: app, until: original)
            XCTAssertTrue(accountRow(Fixture.otherServerHost, in: app).exists, "The new account is listed")
            XCTAssertTrue(
                accountRow(Fixture.otherServerHost, in: app).isSelected,
                "The new account becomes the active one"
            )

            original.click()
            openAccountPanel(in: app, until: original)
            XCTAssertTrue(
                original.wait(for: \.isSelected, toEqual: true, timeout: UITestTimeout.standard),
                "Clicking the first account switches back to it"
            )
        }

        private func accountRow(_ host: String, in app: XCUIApplication) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label CONTAINS %@", host)).firstMatch
        }
    }
#endif
