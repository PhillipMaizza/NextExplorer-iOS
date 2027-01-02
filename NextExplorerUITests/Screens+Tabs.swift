import CoreModels
import Localization
import XCTest

@MainActor
struct FavoritesScreen {
    let app: XCUIApplication
    var removeAction: XCUIElement {
        app.labeledButton(L10n.Favorites.actionRemoveFromFavorites)
    }

    func item(_ name: String) -> XCUIElement {
        app.staticTexts[name]
    }
}

@MainActor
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

    var copyLinkButton: XCUIElement {
        app.buttons[L10n.Shared.copyLink].firstMatch
    }

    var closeSheetButton: XCUIElement {
        app.buttons.matching(NSPredicate(
            format: "label == %@ AND identifier != %@",
            L10n.Common.close,
            AccessibilityIdentifiers.Toast.close
        )).firstMatch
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

    func expiryPreset(_ title: String) -> XCUIElement {
        app.labeledButton(title)
    }

    var saveChangesTitle: XCUIElement {
        app.staticTexts[L10n.Dialog.saveChangesTitle]
    }

    var cancelButton: XCUIElement {
        app.labeledButton(L10n.Common.cancel)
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
@MainActor
struct OfflineTabScreen {
    let app: XCUIApplication
    var emptyMessage: XCUIElement {
        app.guideTitle(L10n.EmptyGuide.offlineTitleDevice)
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

    var alertConfirmButton: XCUIElement {
        app.buttons[AccessibilityIdentifiers.Alert.confirm].firstMatch
    }

    /// Only the confirmation shows this: the menu item and the confirm button share the
    /// "Remove from offline" label, so waiting on that label passes while the menu is still closing.
    var removeConfirmMessage: XCUIElement {
        app.staticTexts[L10n.Offline.removeItemMessage].firstMatch
    }

    var removeAction: XCUIElement {
        app.labeledButton(UITestDevice.isPad ? L10n.Common.remove : L10n.Browse.actionRemoveFromOffline)
    }

    func savedFileSwipeAction(_ name: String) -> XCUIElement {
        app.labeledButton(
            UITestDevice.isPad ? L10n.Browse.actionRemoveFromOffline : L10n.Downloads.removeNamed(name)
        )
    }

    var removeConfirmButton: XCUIElement {
        app.labeledButton(L10n.Browse.actionRemoveFromOffline)
    }

    var removeFromOfflineSelectionButton: XCUIElement {
        app.buttons[AccessibilityIdentifiers.Offline.removeSelection]
    }
}

@MainActor
struct TextPreviewScreen {
    nonisolated static let galleryFolder = "Gallery"
    nonisolated static let notesFile = "notes.txt"
    nonisolated static let notesText = "Gallery notes"

    let app: XCUIApplication
    var editButton: XCUIElement {
        app.buttons[L10n.Common.edit].firstMatch
    }

    var saveButton: XCUIElement {
        app.buttons[L10n.Common.save].firstMatch
    }

    var searchButton: XCUIElement {
        app.navigationBars.buttons[L10n.Common.search].firstMatch
    }

    var closeButton: XCUIElement {
        app.navigationBars.buttons[L10n.PreviewToolbar.close].firstMatch
    }

    var findField: XCUIElement {
        app.searchFields.firstMatch
    }

    var findResult: XCUIElement {
        app.staticTexts["find.resultLabel"].firstMatch
    }
}

// The Two Factor Authentication screen, reached from the Security group in Settings, or from the
// sidebar's account popover on iPad.
