#if os(macOS)
    import CoreModels
    import Localization
    import XCTest

    final class MacAdminFlowsUITests: MacUITestCase {
        private enum NewUser {
            static let email = "robin@example.com"
            static let username = "robin"
        }

        private static let tokenName = "backup script"

        func testTwoFactorTurnsOnFromSettings() {
            let app = launchApp()
            XCTAssertTrue(text(Fixture.folder, in: app).waitToAppear())
            let manage = app.labeledButton(L10n.TwoFactor.manageButton)
            openSettingsWindow(in: app, until: settingsWindow(in: app))
            settingsWindow(in: app).buttons.labeled(L10n.Settings.sectionAccounts).click()
            XCTAssertTrue(manage.waitToAppear(), "Accounts lists Two-Factor Authentication")
            manage.click()

            let turnOn = app.labeledButton(L10n.TwoFactor.turnOnButton)
            XCTAssertTrue(turnOn.waitToAppear(), "2FA opens on the off state")
            turnOn.click()
            let code = app.descendants(matching: .any)[AccessibilityIdentifiers.Settings.twoFactorCodeField].firstMatch
            XCTAssertTrue(code.waitToAppear(), "Turning on asks for a code")
            code.click()
            code.typeText(Fixture.validCode)
            XCTAssertTrue(
                app.staticTexts.showingPart(L10n.TwoFactor.recoveryTitle).waitToAppear(),
                "The right code shows recovery codes"
            )
            app.labeledButton(L10n.TwoFactor.recoveryDoneButton).click()
            XCTAssertTrue(app.labeledButton(L10n.TwoFactor.turnOffButton).waitToAppear(), "Done lands on the on state")
        }

        func testAnAPITokenIsMadeAndRevokedInSettings() {
            let app = launchApp(empty: [.apiTokens])
            XCTAssertTrue(text(Fixture.folder, in: app).waitToAppear())
            openSettingsWindow(in: app, until: settingsWindow(in: app))
            selectSettingsPane(L10n.ApiTokens.navigationTitle, in: app)

            let empty = text(L10n.ApiTokens.emptyTitle, in: app)
            XCTAssertTrue(empty.waitToAppear(), "An account with no tokens says so")
            app.labeledButton(L10n.ApiTokens.newButton).click()
            let name = app.textFields[AccessibilityIdentifiers.Settings.apiTokenNameField].firstMatch
            XCTAssertTrue(name.waitToAppear(), "New Token opens the form")
            name.click()
            name.typeText(Self.tokenName)
            let password = app.secureTextFields[L10n.Common.password].firstMatch
            password.click()
            password.typeText(Fixture.accountPassword)
            app.labeledButton(L10n.ApiTokens.createSubmit).click()

            let done = app.labeledButton(L10n.ApiTokens.issuedDone)
            XCTAssertTrue(done.waitToAppear(), "A new token shows its secret once")
            XCTAssertTrue(app.labeledButton(L10n.ApiTokens.copyToken).exists, "The secret offers Copy")
            done.click()
            XCTAssertTrue(text(Self.tokenName, in: app).waitToAppear(), "The token is listed")

            let menu = app.menuButtons.titled(L10n.ApiTokens.menuAccessibilityLabel(Self.tokenName))
            let revoke = app.menuItems[L10n.ApiTokens.revokeAction]
            openMenu({ menu.click() }, until: revoke)
            revoke.click()
            let confirm = app.buttons[AccessibilityIdentifiers.Alert.confirm].firstMatch
            XCTAssertTrue(confirm.waitToAppear(), "Revoke asks first")
            confirm.click()
            XCTAssertTrue(empty.waitToAppear(), "Revoking the only token brings back the empty state")
        }

        func testAUserIsCreatedFromTheUsersPane() {
            let app = launchApp()
            XCTAssertTrue(text(Fixture.folder, in: app).waitToAppear())
            openSettingsWindow(in: app, until: settingsWindow(in: app))
            selectSettingsPane(L10n.Settings.rowUserManagement, in: app)

            app.labeledButton(L10n.UserManagement.createUser).click()
            let sheet = app.sheets.firstMatch
            let email = sheet.textFields[L10n.UserManagement.createEmailField].firstMatch
            XCTAssertTrue(email.waitToAppear(), "Create User opens the form")
            email.click()
            email.typeText(NewUser.email)
            let username = sheet.textFields[L10n.UserManagement.createUsernameField].firstMatch
            username.click()
            username.typeText(NewUser.username)
            let password = sheet.secureTextFields[L10n.Common.password].firstMatch
            password.click()
            password.typeText(Fixture.accountPassword)
            let create = sheet.buttons.labeled(L10n.UserManagement.createSubmit)
            create.waitForFrameToSettle()
            create.click()

            XCTAssertTrue(sheet.waitToVanish(), "Creating closes the form")
            XCTAssertTrue(app.buttons.containing(NewUser.email).waitToAppear(), "The new user is listed")
        }
    }
#endif
