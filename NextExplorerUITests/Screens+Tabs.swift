import CoreModels
import Localization
import XCTest

struct FavoritesScreen {
    let app: XCUIApplication
    var removeAction: XCUIElement {
        app.labeledButton(L10n.Favorites.actionRemoveFromFavorites)
    }

    func item(_ name: String) -> XCUIElement {
        app.staticTexts[name]
    }

    /// The long pressable row, whose label bundles the name with its details.
    func row(_ name: String) -> XCUIElement {
        app.buttons.containing(name)
    }
}

struct SharedScreen {
    let app: XCUIApplication
    var withMeSegment: XCUIElement {
        app.buttons[L10n.Shared.segmentWithMe].firstMatch
    }

    func item(_ name: String) -> XCUIElement {
        app.staticTexts[name]
    }

    /// A circle in the people row, by `AccessibilityIdentifiers.Shared.filter` suffix.
    func filter(_ suffix: String) -> XCUIElement {
        app.descendants(matching: .any)[AccessibilityIdentifiers.Shared.filter(suffix)].firstMatch
    }

    func tapFilter(_ suffix: String) {
        let circle = filter(suffix)
        let row = app.scrollViews
            .containing(NSPredicate(format: "identifier == %@", AccessibilityIdentifiers.Shared.filter("all")))
            .allElementsBoundByIndex
            .min { $0.frame.height < $1.frame.height }
        var swipes = 0
        while circle.exists, !app.frame.contains(circle.frame), let row, swipes < UITestTimeout.revealSwipes {
            let limit = row.frame.width * UITestTimeout.menuDragShare
            let shift = max(-limit, min(limit, circle.frame.midX - app.frame.midX))
            let start = row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            start.press(
                forDuration: UITestTimeout.dragPress,
                thenDragTo: start.withOffset(CGVector(dx: -shift, dy: 0)),
                withVelocity: .slow,
                thenHoldForDuration: UITestTimeout.dragPress
            )
            swipes += 1
        }
        circle.tap()
    }

    /// The item sheet's main action, on a share page.
    var copyLinkButton: XCUIElement {
        app.buttons[L10n.Shared.copyLink].firstMatch
    }

    var closeSheetButton: XCUIElement {
        app.buttons[L10n.Common.close].firstMatch
    }

    /// A pushed share page offers Back; Close sits on the sheet's first page.
    var backButton: XCUIElement {
        app.navigationBars.buttons.firstMatch
    }

    var deleteShareButton: XCUIElement {
        app.buttons[AccessibilityIdentifiers.Shared.deleteShare].firstMatch
    }

    /// The delete alert's confirm button, which shares its title with the page's Delete.
    var confirmDeleteButton: XCUIElement {
        app.buttons.matching(NSPredicate(
            format: "label == %@ AND identifier != %@",
            L10n.Common.delete,
            AccessibilityIdentifiers.Shared.deleteShare
        )).firstMatch
    }

    /// The share page's Edit, which pushes the edit page.
    var editShareButton: XCUIElement {
        app.labeledButton(L10n.Common.edit)
    }

    var labelField: XCUIElement {
        app.textFields[AccessibilityIdentifiers.Shared.editLabel].firstMatch
    }

    /// The edit page's Save check, enabled once something changed.
    var saveEditButton: XCUIElement {
        app.buttons[AccessibilityIdentifiers.Shared.saveEdit].firstMatch
    }

    /// The edit page's Back, which asks first while there are unsaved changes.
    var backEditButton: XCUIElement {
        app.labeledButton(L10n.Common.back)
    }

    /// An expiry choice on the edit page, by its title.
    func expiryPreset(_ title: String) -> XCUIElement {
        app.labeledButton(title)
    }

    var discardTitle: XCUIElement {
        app.staticTexts[L10n.EditShare.discardTitle]
    }

    var keepEditingButton: XCUIElement {
        app.labeledButton(L10n.EditShare.keepEditing)
    }

    var savedToast: XCUIElement {
        app.staticTexts[L10n.EditShare.saved]
    }

    var expiredHeader: XCUIElement {
        app.staticTexts[L10n.Shared.sectionExpired.uppercased()].exists
            ? app.staticTexts[L10n.Shared.sectionExpired.uppercased()]
            : app.staticTexts[L10n.Shared.sectionExpired]
    }
}

/// The Offline tab: pinned files and folders, plus files an earlier version saved into the app.
struct OfflineTabScreen {
    let app: XCUIApplication
    var emptyMessage: XCUIElement {
        app.staticTexts[L10n.EmptyGuide.offlineTitleDevice]
    }

    var savedEarlierHeader: XCUIElement {
        app.staticTexts[L10n.Offline.sectionSavedEarlier.uppercased()].exists
            ? app.staticTexts[L10n.Offline.sectionSavedEarlier.uppercased()]
            : app.staticTexts[L10n.Offline.sectionSavedEarlier]
    }

    func row(_ name: String) -> XCUIElement {
        app.staticTexts[name].firstMatch
    }

    var backButton: XCUIElement {
        app.navigationBars.buttons.firstMatch
    }

    var deleteAction: XCUIElement {
        app.labeledButton(L10n.Common.delete)
    }

    /// Only the delete confirmation shows this: the menu item and the confirm button share the
    /// "Delete" label, so waiting on that label passes while the menu is still closing.
    var deleteConfirmMessage: XCUIElement {
        app.staticTexts[L10n.Downloads.deleteSingleMessage].firstMatch
    }

    var removeAction: XCUIElement {
        app.labeledButton(L10n.Common.remove)
    }

    var removeConfirmButton: XCUIElement {
        app.labeledButton(L10n.Offline.removeConfirm)
    }

    /// The select mode bar's Remove from Offline, for the picked pinned items.
    var removeFromOfflineSelectionButton: XCUIElement {
        app.buttons[AccessibilityIdentifiers.Offline.removeSelection]
    }
}

struct TextPreviewScreen {
    let app: XCUIApplication
    var editButton: XCUIElement {
        app.buttons[L10n.Common.edit].firstMatch
    }

    var saveButton: XCUIElement {
        app.buttons[L10n.Common.save].firstMatch
    }
}

// The Two Factor Authentication screen, reached from the Security group in Settings, or from the
// sidebar's account popover on iPad.
