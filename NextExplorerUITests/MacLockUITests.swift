#if os(macOS)
    import CoreModels
    import Localization
    import XCTest

    final class MacLockUITests: MacUITestCase {
        func testALockedAccountShowsNoFilesUntilThePasswordIsTyped() {
            let app = launchApp(auth: .locked)
            let login = LoginScreen(app: app)
            let lock = app.descendants(matching: .any)[AccessibilityIdentifiers.Lock.screen].firstMatch
            XCTAssertTrue(lock.waitToAppear(), "A locked account opens on the lock screen")
            XCTAssertFalse(text(Fixture.folder, in: app).exists, "No file shows behind the lock")

            XCTAssertTrue(login.passwordField.waitToAppear(), "Sign in asks for the password")
            login.passwordField.clearAndType(Fixture.accountPassword)
            login.submitButton.click()
            XCTAssertTrue(lock.waitToVanish(), "The right password opens the app")
            XCTAssertTrue(text(Fixture.folder, in: app).waitToAppear(), "The files are back")
        }
    }
#endif
