import CoreModels
import Localization
import XCTest

struct TwoFactorScreen {
    let app: XCUIApplication

    var row: XCUIElement {
        app.buttons[AccessibilityIdentifiers.Settings.twoFactorRow].firstMatch
    }

    var offTitle: XCUIElement {
        app.staticTexts[L10n.TwoFactor.offTitle]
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
        app.secureTextFields[L10n.ApiTokens.fieldPassword].firstMatch
    }

    var createButton: XCUIElement {
        app.buttons[L10n.ApiTokens.createSubmit].firstMatch
    }

    var issuedTitle: XCUIElement {
        app.descendants(matching: .any).titled(L10n.ApiTokens.issuedTitle)
    }

    var copyButton: XCUIElement {
        app.buttons[L10n.ApiTokens.copyToken].firstMatch
    }

    var issuedDoneButton: XCUIElement {
        app.buttons[L10n.ApiTokens.issuedDone].firstMatch
    }

    func token(named name: String) -> XCUIElement {
        app.staticTexts[name].firstMatch
    }

    /// The overflow menu of a token row, found by its accessibility label.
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
        return alertField.exists ? alertField : nameField
    }

    var renameSaveButton: XCUIElement {
        app.buttons[L10n.ApiTokens.renameSave].firstMatch
    }

    var revokeConfirmButton: XCUIElement {
        app.buttons[L10n.ApiTokens.revokeConfirm].firstMatch
    }

    var wrongPasswordMessage: XCUIElement {
        app.staticTexts["That password is not right."]
    }
}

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
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", L10n.Settings.signOutButton)).firstMatch
    }

    /// Settings is on screen: its General row, on every layout.
    var root: XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(
                format: "identifier IN %@",
                [
                    AccessibilityIdentifiers.Settings.page(.general),
                    AccessibilityIdentifiers.Settings.activeAccount,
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

    /// Brings the account list on screen: the sidebar's account popover on iPad, the Switch card
    /// from the account row in Settings on iPhone.
    func openAccounts() {
        let opener = keepsAccountsInSidebar
            ? app.buttons[L10n.Settings.sectionAccounts].firstMatch
            : app.buttons[L10n.Settings.switchAccountButton].firstMatch
        opener.tap()
        _ = addAccountRow.waitToAppear()
    }

    func revealSignOut() {
        openAccounts()
    }

    /// Brings the security rows on screen: the Accounts category on iPad; iPhone lists them in Settings.
    func openSecurity() {
        if listsCategories {
            category(L10n.Settings.sectionAccounts).tap()
        }
    }

    /// The DSAlertSheet's destructive confirm button.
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

    /// Admin section row that pushes the thumbnail settings screen.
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

    /// The Offline section row that opens the file/folder chooser.
    var offlineDownloadRow: XCUIElement {
        app.staticTexts[L10n.Offline.settingsRow]
    }
}

/// The "Download for Offline" selection sheet presented from Settings.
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
struct AdminScreen {
    let app: XCUIApplication

    func row(_ title: String) -> XCUIElement {
        app.staticTexts[title].firstMatch
    }
}
