import CoreModels
import Localization
import XCTest

@MainActor
struct LoginScreen {
    let app: XCUIApplication
    var hostField: XCUIElement {
        app.textFields[AccessibilityIdentifiers.Login.hostField]
    }

    var testConnectionButton: XCUIElement {
        app.buttons[AccessibilityIdentifiers.Login.testConnectionButton]
    }

    var identifierField: XCUIElement {
        app.textFields[AccessibilityIdentifiers.Login.identifierField]
    }

    var passwordField: XCUIElement {
        app.secureTextFields[AccessibilityIdentifiers.Login.passwordField]
    }

    var submitButton: XCUIElement {
        app.buttons[AccessibilityIdentifiers.Login.submitButton]
    }

    var codeField: XCUIElement {
        app.textFields[AccessibilityIdentifiers.Login.codeField]
    }

    var codeSubmitButton: XCUIElement {
        app.buttons[AccessibilityIdentifiers.Login.codeSubmitButton]
    }

    var codeModeButton: XCUIElement {
        app.buttons[AccessibilityIdentifiers.Login.codeModeButton]
    }

    var diagnosticsButton: XCUIElement {
        app.buttons[AccessibilityIdentifiers.Login.diagnosticsButton]
    }

    var wrongCodeNote: XCUIElement {
        app.staticTexts[L10n.Login.errorInvalidCode].firstMatch
    }

    func signIn(
        host: String = UITestCase.Fixture.serverHost,
        identifier: String = UITestCase.Fixture.accountIdentifier,
        password: String = UITestCase.Fixture.accountPassword,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        enterServer(host, file: file, line: line)
        submitCredentials(identifier: identifier, password: password, file: file, line: line)
        declineSavePassword()
    }

    func declineSavePassword() {
        #if os(iOS)
            let notNow = app.descendants(matching: .any)
                .matching(NSPredicate(format: "elementType IN %@", [
                    XCUIElement.ElementType.sheet.rawValue,
                    XCUIElement.ElementType.alert.rawValue,
                ]))
                .buttons[UITestCase.savePasswordDeclineTitle]
                .firstMatch
            guard notNow.appears(within: UITestTimeout.short) else { return }
            let keyboard = app.keyboards.firstMatch
            if keyboard.exists {
                keyboard.waitForFrameToSettle()
            }
            notNow.waitForFrameToSettle()
            notNow.tap()
            if !notNow.waitToVanish(UITestTimeout.short) {
                notNow.waitForFrameToSettle()
                notNow.tap()
            }
            XCTAssertTrue(notNow.waitToVanish(), "The Save Password sheet should close")
        #endif
    }

    func enterServer(
        _ host: String = UITestCase.Fixture.serverHost,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertTrue(hostField.waitToAppear(file: file, line: line))
        hostField.clearAndType(host)
        for _ in 0 ..< UITestTimeout.tabTapAttempts where !identifierField.exists && testConnectionButton.exists {
            press(testConnectionButton)
            _ = identifierField.appears(within: UITestTimeout.short)
        }
        XCTAssertTrue(identifierField.waitToAppear(
            UITestTimeout.standard,
            "Test connection should advance to the credentials page",
            file: file,
            line: line
        ))
    }

    func submitCredentials(
        identifier: String = UITestCase.Fixture.accountIdentifier,
        password: String = UITestCase.Fixture.accountPassword,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        identifierField.clearAndType(identifier)
        XCTAssertTrue(passwordField.waitToAppear(file: file, line: line))
        passwordField.clearAndType(password)
        press(submitButton)
    }

    private func press(_ element: XCUIElement) {
        #if os(macOS)
            element.click()
        #else
            element.tap()
        #endif
    }
}
