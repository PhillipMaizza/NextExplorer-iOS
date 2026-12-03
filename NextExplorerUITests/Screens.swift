import CoreModels
import Localization
import XCTest

// Screen objects: one place per screen for element locators, so a changed identifier or string
// is fixed once. Every property is a live query (recomputed on access), never a cached element.

extension XCUIApplication {
    /// A button matched by its visible label rather than identifier. Menu and context menu items
    /// carry icon derived identifiers (e.g. "checkmark.circle"), so the `app.buttons["Label"]`
    /// subscript, which matches identifiers, misses them.
    func labeledButton(_ label: String) -> XCUIElement {
        buttons.labeled(label)
    }
}

/// Text based matches, so a test never spells out an `NSPredicate` for the common cases. The
/// subscript (`query["x"]`) matches identifiers, which many controls and menu items lack.
extension XCUIElementQuery {
    /// The first element whose label is exactly `text`.
    func labeled(_ text: String) -> XCUIElement {
        matching(NSPredicate(format: "label == %@", text)).firstMatch
    }

    /// The first element showing `text` as its label or its value (table cells expose their text
    /// as a value).
    func showing(_ text: String) -> XCUIElement {
        matching(NSPredicate(format: "label == %@ OR value == %@", text, text)).firstMatch
    }

    /// The first element titled `text`, by label or title (AppKit menu items, windows and radio
    /// buttons expose their text as a title).
    func titled(_ text: String) -> XCUIElement {
        matching(NSPredicate(format: "label == %@ OR title == %@", text, text)).firstMatch
    }

    /// The first element whose label contains `text`, ignoring case.
    func containing(_ text: String) -> XCUIElement {
        matching(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
    }

    /// The first element whose label or value contains `text`: a row that joins several facts, on
    /// an iPhone (label) or in a Mac table cell (value).
    func showingPart(_ text: String) -> XCUIElement {
        matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text)).firstMatch
    }
}

struct TabBar {
    let app: XCUIApplication
    var browse: XCUIElement {
        tab(AccessibilityIdentifiers.Tab.browse, title: L10n.Tab.browse)
    }

    var favorites: XCUIElement {
        tab(AccessibilityIdentifiers.Tab.favorites, title: L10n.Tab.favorites)
    }

    var shared: XCUIElement {
        tab(AccessibilityIdentifiers.Tab.shared, title: L10n.Tab.shared)
    }

    var downloads: XCUIElement {
        tab(AccessibilityIdentifiers.Tab.downloads, title: L10n.Tab.offline)
    }

    var settings: XCUIElement {
        tab(AccessibilityIdentifiers.Tab.settings, title: L10n.Tab.settings)
    }

    /// A tab by its identifier, or by its title when the tab bar built its items without one:
    /// SwiftUI only hands a tab label's identifier to the bar's button when the tab view is rebuilt
    /// on screen, which a fast launch can miss. An untagged button with the tab's title is a tab.
    /// The iPad sidebar lists its sections as rows rather than buttons, carrying the same identifiers.
    private func tab(_ identifier: String, title: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier == %@ OR (elementType == %d AND identifier == '' AND label == %@)",
            identifier,
            XCUIElement.ElementType.button.rawValue,
            title
        )).firstMatch
    }
}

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

    /// Enters the server, continues to the credentials page and submits the sign in, the steps
    /// every sign in test shares. What follows (the app, a code page, an error) is the test's.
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

    /// After an accepted password iOS may offer to save it, in a sheet inside the app that takes the
    /// next tap (a 2FA test tapped it instead of "Use a recovery code"). XCUITest's interruption
    /// monitors only see other processes, so it is declined here, waiting a short while for it. On
    /// iPhone it is a sheet; on iPad an alert, so the button is looked for in either.
    private func declineSavePassword() {
        #if os(iOS)
            let notNow = app.descendants(matching: .any)
                .matching(NSPredicate(format: "elementType IN %@", [
                    XCUIElement.ElementType.sheet.rawValue,
                    XCUIElement.ElementType.alert.rawValue,
                ]))
                .buttons[UITestCase.savePasswordDeclineTitle]
                .firstMatch
            guard notNow.appears(within: UITestTimeout.short) else { return }
            // A page that focuses a field (the 2FA code boxes) raises the keyboard under the sheet
            // first and moves the sheet above it only once the keyboard is up: tapping before that
            // hits the keyboard. So let the keyboard settle, then the sheet, then tap; once more if
            // it is still up a moment later.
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

    /// Enters the server address and continues to the credentials page.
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

    /// A click on the Mac, a tap on iPhone and iPad.
    private func press(_ element: XCUIElement) {
        #if os(macOS)
            element.click()
        #else
            element.tap()
        #endif
    }
}

struct BrowseScreen {
    let app: XCUIApplication
    /// The navigation bar of the pushed folder, named after it, so it proves a push into that
    /// folder landed (the upload menu exists at the root too).
    func folderNavigationBar(_ name: String) -> XCUIElement {
        app.navigationBars[name].firstMatch
    }

    var searchField: XCUIElement {
        app.textFields[AccessibilityIdentifiers.Search.field]
    }

    /// The one on screen: right after a push the folder underneath still has its own in the
    /// hierarchy, and tapping an ambiguous query fails.
    var uploadMenu: XCUIElement {
        let matches = app.buttons.matching(identifier: AccessibilityIdentifiers.Browse.uploadMenu)
        return matches.allElementsBoundByIndex.first { $0.isHittable } ?? matches.firstMatch
    }

    var emptyStateMessage: XCUIElement {
        app.staticTexts[L10n.EmptyState.folderEmpty]
    }

    var noVolumesMessage: XCUIElement {
        app.staticTexts[L10n.EmptyGuide.browseRootNoVolumesTitle]
    }

    var retryButton: XCUIElement {
        app.buttons[L10n.Common.retry].firstMatch
    }

    /// The preview's close button, by its SF Symbol identifier: on iPhone Duo the toolbar items
    /// live in the vertical bar, outside the navigation bar element.
    var previewBackButton: XCUIElement {
        app.buttons["xmark"].firstMatch
    }

    /// A file or folder row's name label.
    func item(_ name: String) -> XCUIElement {
        app.staticTexts[name]
    }

    /// The tappable/long pressable row button (its label bundles name + metadata, so match on a
    /// substring). Long press this, not the name label, to open the row's context menu. Type chips
    /// are skipped: the Documents chip would otherwise match the Documents folder.
    func row(_ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(
            format: "label CONTAINS[c] %@ AND identifier != %@",
            name,
            AccessibilityIdentifiers.Browse.filterChip
        )).firstMatch
    }

    /// New folder flow. Menu and sheet buttons are matched by label (icon identifiers shadow them).
    var newFolderMenuItem: XCUIElement {
        app.labeledButton(L10n.Browse.actionNewFolder)
    }

    var newFolderNameField: XCUIElement {
        app.textFields[L10n.Browse.newFolderPlaceholder]
    }

    var newFolderConfirm: XCUIElement {
        app.labeledButton(L10n.Browse.newFolderConfirm)
    }

    /// The trailing "..." toolbar menu (Select / Sort / view toggle / clipboard paste).
    var moreMenu: XCUIElement {
        app.buttons[AccessibilityIdentifiers.Browse.moreMenu]
    }

    /// The Browse root's toolbar Trash button (iPhone; the iPad sidebar lists the Trash instead).
    var trashButton: XCUIElement {
        app.buttons[AccessibilityIdentifiers.Browse.trashButton]
    }

    var selectMenuItem: XCUIElement {
        app.labeledButton(L10n.Common.select)
    }

    var selectAllButton: XCUIElement {
        app.labeledButton(L10n.Select.selectAll)
    }

    var cancelButton: XCUIElement {
        app.labeledButton(L10n.Common.cancel)
    }

    var pasteMenuItem: XCUIElement {
        app.labeledButton(L10n.Browse.actionPaste)
    }

    /// Row context menu actions (surfaced by long pressing a row).
    var renameAction: XCUIElement {
        app.labeledButton(L10n.Browse.actionRename)
    }

    var copyAction: XCUIElement {
        app.labeledButton(L10n.Browse.actionCopy)
    }

    var shareAction: XCUIElement {
        app.labeledButton(L10n.Browse.actionShare)
    }

    var deleteAction: XCUIElement {
        app.labeledButton(L10n.Browse.actionDelete)
    }

    /// The collision prompt's choice that keeps both files, shown when a paste meets a same named item.
    var keepBothButton: XCUIElement {
        app.labeledButton(L10n.Browse.transferConflictKeepBoth)
    }

    var copyProgressPill: XCUIElement {
        app.labeledButton(L10n.Browse.progressCopying)
    }

    /// The floating pill of a running bulk delete.
    var deleteProgressPill: XCUIElement {
        app.labeledButton(L10n.Browse.progressDeleting)
    }

    var availableOfflineAction: XCUIElement {
        app.labeledButton(L10n.Browse.actionAvailableOffline)
    }

    var saveToDeviceAction: XCUIElement {
        app.labeledButton(L10n.Browse.actionSaveToDevice)
    }

    var downloadAction: XCUIElement {
        app.labeledButton(L10n.Browse.actionDownload)
    }

    var removeFromOfflineAction: XCUIElement {
        app.labeledButton(L10n.Browse.actionRemoveFromOffline)
    }

    /// The select mode bar's one menu, holding every action on the selection.
    var selectionActionsMenu: XCUIElement {
        app.buttons.matching(NSPredicate(format: "label == %@", L10n.Common.more)).element(boundBy: 0)
    }

    /// Available Offline inside the selection menu.
    var offlineSelectionButton: XCUIElement {
        app.buttons[L10n.Browse.actionAvailableOffline].firstMatch
    }

    /// The destructive button of the confirmation every Available Offline removal asks.
    var removeOfflineConfirmButton: XCUIElement {
        app.labeledButton(L10n.Offline.removeConfirm)
    }

    var renameNameField: XCUIElement {
        app.textFields[L10n.Browse.renameNamePlaceholder]
    }

    var renameConfirm: XCUIElement {
        app.labeledButton(L10n.Common.save)
    }

    /// Delete confirmation sheet's main button: the mocked server has a trash, so it moves there.
    var deleteConfirmButton: XCUIElement {
        app.labeledButton(L10n.Trash.moveToTrash)
    }

    /// Create share link sheet's submit button (proof the sheet opened).
    var createShareSubmit: XCUIElement {
        app.labeledButton(L10n.CreateShare.submit)
    }

    /// A search filter chip, matched by its category label (e.g. Images).
    func filterChip(_ label: String) -> XCUIElement {
        app.labeledButton(label)
    }

    /// New folder / rename sheet validation error for a name with a path separator.
    var separatorNameError: XCUIElement {
        app.staticTexts[L10n.Browse.nameErrorSeparators]
    }

    /// Row context menu: favorite toggle (folders only).
    var addToFavoritesAction: XCUIElement {
        app.labeledButton(L10n.Browse.actionAddToFavorites)
    }

    var removeFromFavoritesAction: XCUIElement {
        app.labeledButton(L10n.Browse.actionRemoveFromFavorites)
    }

    var compressAction: XCUIElement {
        app.labeledButton(L10n.Browse.actionCompress)
    }

    /// A search section heading ("On device", "Remote"); the list draws it in capitals.
    func sectionHeader(_ title: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", title)).firstMatch
    }

    /// The "..." menu's list/grid view toggle (reads "Grid View" while in list mode).
    var gridViewToggle: XCUIElement {
        app.labeledButton(L10n.Select.gridView)
    }

    /// The "..." menu's Sort entry, which opens the SortSheet.
    var sortMenuItem: XCUIElement {
        app.labeledButton(L10n.Common.sort)
    }

    /// SortSheet header, proof the sheet opened.
    var sortSheetTitle: XCUIElement {
        app.staticTexts[L10n.Sort.sheetTitle]
    }

    /// The SortSheet's "Descending" direction radio row. Its button label aggregates the icon,
    /// title and radio, so match on the title substring.
    var sortDescendingOption: XCUIElement {
        app.buttons.containing(L10n.Sort.descending)
    }

    /// SortSheet's circular close button (DSSheetHeader).
    var sortSheetClose: XCUIElement {
        app.labeledButton(L10n.Common.close)
    }

    /// The toast message; a refresh raises none on either platform.
    var syncCompletedToast: XCUIElement {
        app.staticTexts[AccessibilityIdentifiers.Toast.message]
    }

    /// Delete inside the selection menu.
    var bulkDeleteButton: XCUIElement {
        app.labeledButton(L10n.Browse.actionDelete)
    }
}
