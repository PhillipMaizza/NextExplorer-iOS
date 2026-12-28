import CoreModels
import Localization
import XCTest

@MainActor
struct TwoFactorScreen {
    let app: XCUIApplication

    var row: XCUIElement {
        app.buttons[AccessibilityIdentifiers.Settings.twoFactorRow].firstMatch
    }

    var offTitle: XCUIElement {
        app.staticTexts[UITestDevice.isPad ? L10n.TwoFactor.offTitle : L10n.TwoFactor.addStepTitle]
    }

    var onTitle: XCUIElement {
        app.staticTexts[L10n.TwoFactor.onTitle]
    }

    var turnOnButton: XCUIElement {
        app.buttons[L10n.TwoFactor.turnOnButton].firstMatch
    }

    var codeField: XCUIElement {
        app.textFields[AccessibilityIdentifiers.Settings.twoFactorCodeField].firstMatch
    }

    var setupKey: XCUIElement {
        app.staticTexts["JBSWY3DPEHPK3PXP"]
    }

    var recoveryTitle: XCUIElement {
        app.staticTexts[L10n.TwoFactor.recoveryTitle]
    }

    var recoveryDoneButton: XCUIElement {
        app.buttons[L10n.TwoFactor.recoveryDoneButton].firstMatch
    }

    var newCodesButton: XCUIElement {
        app.buttons[L10n.TwoFactor.newCodesButton].firstMatch
    }

    var turnOffButton: XCUIElement {
        app.buttons[L10n.TwoFactor.turnOffButton].firstMatch
    }

    var passwordField: XCUIElement {
        app.secureTextFields[L10n.TwoFactor.passwordField].firstMatch
    }

    var passwordConfirmButton: XCUIElement {
        app.buttons[L10n.TwoFactor.passwordConfirmButton].firstMatch
    }

    /// Either of the two mocked refusals, shown in the error card.
    var wrongCodeMessage: XCUIElement {
        app.staticTexts["Invalid code"]
    }

    var wrongPasswordMessage: XCUIElement {
        app.staticTexts["That password is not right."]
    }
}

/// The API Tokens screen, reached from the active account's section in Settings.
@MainActor
struct APITokensScreen {
    let app: XCUIApplication

    var row: XCUIElement {
        app.buttons[AccessibilityIdentifiers.Settings.apiTokensRow].firstMatch
    }

    var emptyTitle: XCUIElement {
        app.staticTexts[L10n.ApiTokens.emptyTitle]
    }

    var newButton: XCUIElement {
        app.buttons[L10n.ApiTokens.newButton].firstMatch
    }

    var nameField: XCUIElement {
        app.textFields[AccessibilityIdentifiers.Settings.apiTokenNameField].firstMatch
    }

    var passwordField: XCUIElement {
        app.secureTextFields[UITestDevice.isPad ? L10n.Common.password : L10n.ApiTokens.fieldPassword].firstMatch
    }

    var createButton: XCUIElement {
        app.buttons[L10n.ApiTokens.createSubmit].firstMatch
    }

    var issuedTitle: XCUIElement {
        app.descendants(matching: .any).titled(L10n.ApiTokens.issuedTitle)
    }

    var copyButton: XCUIElement {
        app.buttons.matching(NSPredicate(
            format: "label IN %@",
            [L10n.ApiTokens.copyToken, L10n.Common.copy]
        )).firstMatch
    }

    var issuedDoneButton: XCUIElement {
        app.buttons.matching(NSPredicate(
            format: "label IN %@",
            [L10n.ApiTokens.issuedDone, L10n.Common.done]
        )).firstMatch
    }

    func token(named name: String) -> XCUIElement {
        app.staticTexts[name].firstMatch
    }

    func menu(for name: String) -> XCUIElement {
        app.buttons[L10n.ApiTokens.menuAccessibilityLabel(name)].firstMatch
    }

    var renameAction: XCUIElement {
        app.buttons[L10n.ApiTokens.renameAction].firstMatch
    }

    var revokeAction: XCUIElement {
        app.buttons[L10n.ApiTokens.revokeAction].firstMatch
    }

    var renameField: XCUIElement {
        let alertField = app.alerts.textFields.firstMatch
        return alertField.exists ? alertField : app.textFields[L10n.ApiTokens.fieldName].firstMatch
    }

    var renameSaveButton: XCUIElement {
        app.buttons[UITestDevice.isPad ? L10n.ApiTokens.renameSave : L10n.Common.save].firstMatch
    }

    var revokeConfirmButton: XCUIElement {
        app.buttons[L10n.ApiTokens.revokeConfirm].firstMatch
    }

    var wrongPasswordMessage: XCUIElement {
        app.staticTexts["That password is not right."]
    }
}

@MainActor
struct SettingsScreen {
    let app: XCUIApplication

    /// A root row that opens one section page: "general", "display", "storage", "offline" or
    /// "administration".
    func pageRow(_ page: AccessibilityIdentifiers.Settings.Page) -> XCUIElement {
        app.descendants(matching: .any)[AccessibilityIdentifiers.Settings.page(page)].firstMatch
    }

    var languageRow: XCUIElement {
        app.staticTexts[L10n.Settings.rowLanguage]
    }

    var signOutButton: XCUIElement {
        app.buttons[L10n.Settings.signOutButton].firstMatch
    }

    /// Settings is on screen: its General row, on every layout.
    var root: XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(
                format: "identifier IN %@",
                [
                    AccessibilityIdentifiers.Settings.page(.general),
                    AccessibilityIdentifiers.Settings.activeAccount,
                    AccessibilityIdentifiers.Settings.accountsDisclosure,
                    AccessibilityIdentifiers.Settings.categoryList,
                ]
            ))
            .firstMatch
    }

    var categoryList: XCUIElement {
        app.descendants(matching: .any)[AccessibilityIdentifiers.Settings.categoryList].firstMatch
    }

    var listsCategories: Bool {
        categoryList.exists
    }

    func category(_ title: String) -> XCUIElement {
        categoryList.buttons[title].firstMatch
    }

    var back: XCUIElement {
        let paneBack = app.buttons[L10n.Common.back].firstMatch
        return paneBack.exists ? paneBack : app.navigationBars.buttons.firstMatch
    }

    /// iPad keeps the accounts in the sidebar's account popover; iPhone lists them in Settings.
    var keepsAccountsInSidebar: Bool {
        app.buttons[L10n.Settings.sectionAccounts].exists
    }

    /// Brings the account list on screen: the sidebar's account popover on iPad, the open Accounts
    /// cell in Settings on iPhone.
    func openAccounts() {
        let opener = keepsAccountsInSidebar
            ? app.buttons[L10n.Settings.sectionAccounts].firstMatch
            : app.buttons[AccessibilityIdentifiers.Settings.accountsDisclosure].firstMatch
        opener.tap()
        _ = addAccountRow.waitToAppear()
    }

    func revealSignOut() {
        if keepsAccountsInSidebar {
            openAccounts()
            return
        }
        for _ in 0 ..< Self.maxScrolls where !signOutButton.isHittable {
            app.swipeUp()
        }
    }

    private static let maxScrolls = 6

    /// Brings the security rows on screen: the Accounts category on iPad; iPhone lists them in Settings.
    func openSecurity() {
        if listsCategories {
            category(L10n.Settings.sectionAccounts).tap()
        }
    }

    var confirmSignOut: XCUIElement {
        app.buttons[AccessibilityIdentifiers.Alert.confirm].firstMatch
    }

    /// Only the language picker shows this subtitle, so it proves the push. A back button query
    /// would miss on iPhone Duo, whose navigation items live in the vertical bar.
    var languagePickerSystemDefaultSubtitle: XCUIElement {
        app.staticTexts[L10n.Language.systemDefaultSubtitle]
    }

    var addAccountRow: XCUIElement {
        app.buttons[L10n.Settings.addAccount].firstMatch
    }

    /// An account row in the switcher, matched on the server host in its combined accessibility
    /// label (the row folds its name/host into one element, so the host isn't a separate static
    /// text).
    func accountRow(host: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", host))
            .firstMatch
    }

    var thumbnailsRow: XCUIElement {
        app.staticTexts[L10n.Settings.rowThumbnails]
    }

    var thumbnailSettingsTitle: XCUIElement {
        app.staticTexts[L10n.ThumbnailSettings.navigationTitle]
    }

    /// The version footer's "buy me a coffee" button, matched on the coffee substring since the
    /// label is a two part attributed string.
    var tipButton: XCUIElement {
        app.buttons.containing(L10n.Settings.creditsBuyCoffee)
    }

    var tipJarTitle: XCUIElement {
        app.staticTexts[L10n.TipJar.title]
    }

    var offlineDownloadRow: XCUIElement {
        app.staticTexts[L10n.Offline.settingsRow]
    }
}

@MainActor
struct OfflineSelectionScreen {
    let app: XCUIApplication

    var title: XCUIElement {
        app.staticTexts[L10n.Offline.selectionTitle]
    }

    func itemRow(_ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    }

    var downloadButton: XCUIElement {
        app.buttons[L10n.Offline.selectionDownload].firstMatch
    }

    var closeButton: XCUIElement {
        app.buttons[L10n.Common.close].firstMatch
    }
}

/// The admin pages under Settings: people, activity, versioned files and access rules.
@MainActor
struct AdminScreen {
    let app: XCUIApplication

    func row(_ title: String) -> XCUIElement {
        app.staticTexts[title].firstMatch
    }
}
