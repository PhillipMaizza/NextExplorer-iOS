#if os(iOS)
    import CoreModels
    import Localization
    import XCTest

    final class LockUITests: UITestCase {
        func testALockedAccountShowsNoFilesUntilThePasswordIsTyped() {
            let app = launchApp(auth: .locked)
            let browse = BrowseScreen(app: app)
            let login = LoginScreen(app: app)
            let lock = app.descendants(matching: .any)[AccessibilityIdentifiers.Lock.screen].firstMatch
            XCTAssertTrue(lock.waitToAppear(), "A locked account opens on the lock screen")
            XCTAssertFalse(browse.item(Fixture.folder).exists, "No file shows behind the lock")

            if !UITestDevice.isPad {
                app.buttons[AccessibilityIdentifiers.Lock.unlockButton].firstMatch.tap()
            }
            XCTAssertTrue(login.passwordField.waitToAppear(), "Sign in asks for the password")
            login.passwordField.clearAndType(Fixture.accountPassword)
            login.submitButton.tap()
            login.declineSavePassword()
            XCTAssertTrue(lock.waitToVanish(), "The right password opens the app")
            XCTAssertTrue(browse.item(Fixture.folder).waitToAppear(), "The files are back")
        }
    }
#endif
