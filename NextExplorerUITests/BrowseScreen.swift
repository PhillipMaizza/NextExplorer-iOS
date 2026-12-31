import CoreModels
import Localization
import XCTest

extension XCUIApplication {
    var hittableSearchField: XCUIElement {
        let fields = textFields.matching(identifier: AccessibilityIdentifiers.Search.field)
        return fields.allElementsBoundByIndex.first { $0.isHittable } ?? fields.firstMatch
    }
}

@MainActor
struct BrowseScreen {
    let app: XCUIApplication
    func folderNavigationBar(_ name: String) -> XCUIElement {
        UITestDevice.isPad ? app.staticTexts[name] : app.navigationBars[name].firstMatch
    }

    func listedRow(_ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "\(name), ")).firstMatch
    }

    var backButton: XCUIElement {
        UITestDevice.isPad ? app.buttons["BackButton"] : app.navigationBars.buttons.firstMatch
    }

    var searchButton: XCUIElement {
        app.labeledButton(L10n.Common.search)
    }

    func revealSearchField() {
        if UITestDevice.isPad, !searchField.exists {
            searchButton.tap()
        }
    }

    var searchField: XCUIElement {
        app.textFields[AccessibilityIdentifiers.Search.field]
    }

    var uploadMenu: XCUIElement {
        let matches = app.buttons.matching(identifier: AccessibilityIdentifiers.Browse.uploadMenu)
        return matches.allElementsBoundByIndex.first { $0.isHittable } ?? matches.firstMatch
    }

    var emptyStateMessage: XCUIElement {
        app.staticTexts[L10n.EmptyState.folderEmpty]
    }

    var noVolumesMessage: XCUIElement {
        app.guideTitle(L10n.EmptyGuide.browseRootNoVolumesTitle)
    }

    var retryButton: XCUIElement {
        app.buttons[L10n.Common.retry].firstMatch
    }

    var previewBackButton: XCUIElement {
        app.buttons["xmark"].firstMatch
    }

    func item(_ name: String) -> XCUIElement {
        app.staticTexts[name]
    }

    func row(_ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(
            format: "label CONTAINS[c] %@ AND identifier != %@",
            name,
            AccessibilityIdentifiers.Browse.filterChip
        )).firstMatch
    }

    var newFolderMenuItem: XCUIElement {
        UITestDevice.isPad
            ? app.collectionViews.buttons.labeled(L10n.Browse.actionNewFolder)
            : app.labeledButton(L10n.Browse.actionNewFolder)
    }

    var newFolderNameField: XCUIElement {
        app.textFields[L10n.Browse.newFolderPlaceholder]
    }

    var newFolderConfirm: XCUIElement {
        app.labeledButton(L10n.Browse.newFolderConfirm)
    }

    var moreMenu: XCUIElement {
        let matches = app.buttons.matching(identifier: AccessibilityIdentifiers.Browse.moreMenu)
        return matches.allElementsBoundByIndex.first { $0.isHittable } ?? matches.firstMatch
    }

    var gridSettingsMenuItem: XCUIElement {
        app.labeledButton(L10n.Grid.settingsButton)
    }

    var showDetailsMenuItem: XCUIElement {
        app.labeledButton(L10n.EmptyGuide.showDetails)
    }

    var hideDetailsButton: XCUIElement {
        app.labeledButton(L10n.Menu.hideInspector)
    }

    var showThumbnailsSwitch: XCUIElement {
        app.switches[L10n.Settings.toggleShowThumbnails].firstMatch
    }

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
        app.labeledButton(UITestDevice.isPad ? L10n.Common.done : L10n.Common.cancel)
    }

    var pasteMenuItem: XCUIElement {
        app.labeledButton(L10n.Browse.actionPaste)
    }

    var pasteHereButton: XCUIElement {
        app.labeledButton(L10n.Browse.actionPasteHere)
    }

    var versionsAction: XCUIElement {
        app.labeledButton(L10n.Browse.actionVersions)
    }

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

    var keepBothButton: XCUIElement {
        app.labeledButton(L10n.Browse.transferConflictKeepBoth)
    }

    func copyProgressPill(_ name: String) -> XCUIElement {
        progressPill(L10n.Browse.progressCopyingNamed(name))
    }

    var deleteProgressPill: XCUIElement {
        progressPill(L10n.Browse.progressDeleting)
    }

    private func progressPill(_ title: String) -> XCUIElement {
        app.staticTexts.labeled(title)
    }

    var progressCancelButton: XCUIElement {
        app.buttons[AccessibilityIdentifiers.Toast.cancel]
    }

    var availableOfflineAction: XCUIElement {
        app.labeledButton(L10n.Browse.actionKeepOffline)
    }

    var saveToDeviceAction: XCUIElement {
        app.labeledButton(L10n.Browse.actionDownload)
    }

    var removeFromOfflineAction: XCUIElement {
        app.labeledButton(L10n.Browse.actionRemoveFromOffline)
    }

    var offlineSelectionButton: XCUIElement {
        app.buttons[L10n.Browse.actionKeepOffline].firstMatch
    }

    var removeOfflineConfirmButton: XCUIElement {
        app.labeledButton(L10n.Browse.actionRemoveFromOffline)
    }

    var renameNameField: XCUIElement {
        app.textFields[L10n.Browse.renameLabel]
    }

    var renameConfirm: XCUIElement {
        app.labeledButton(L10n.Common.save)
    }

    var deleteConfirmButton: XCUIElement {
        app.labeledButton(L10n.Trash.moveToTrash)
    }

    var createShareSubmit: XCUIElement {
        app.labeledButton(L10n.CreateShare.submit)
    }

    func filterChip(_ label: String) -> XCUIElement {
        app.labeledButton(label)
    }

    var separatorNameError: XCUIElement {
        UITestDevice.isPad
            ? app.staticTexts.containing(L10n.Browse.nameErrorSeparators)
            : app.staticTexts[L10n.Browse.nameErrorSeparators]
    }

    var addToFavoritesAction: XCUIElement {
        app.labeledButton(L10n.Browse.actionAddToFavorites)
    }

    var removeFromFavoritesAction: XCUIElement {
        app.labeledButton(L10n.Browse.actionRemoveFromFavorites)
    }

    var compressAction: XCUIElement {
        app.labeledButton(L10n.Browse.actionCompress)
    }

    func sectionHeader(_ title: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", title)).firstMatch
    }

    var listViewToggle: XCUIElement {
        app.labeledButton(L10n.Select.listView)
    }

    var gridViewToggle: XCUIElement {
        app.labeledButton(L10n.Select.gridView)
    }

    var sortMenuItem: XCUIElement {
        app.labeledButton(L10n.Common.sort)
    }

    var nameColumnHeader: XCUIElement {
        app.labeledButton(L10n.Sort.name)
    }

    var sortSheetTitle: XCUIElement {
        app.staticTexts[L10n.Sort.sheetTitle]
    }

    var sortDescendingOption: XCUIElement {
        app.buttons.containing(L10n.Sort.descending)
    }

    var sortSheetClose: XCUIElement {
        app.labeledButton(L10n.Common.close)
    }

    var syncCompletedToast: XCUIElement {
        app.staticTexts[AccessibilityIdentifiers.Toast.message]
    }

    var bulkDeleteButton: XCUIElement {
        app.labeledButton(L10n.Browse.actionDelete)
    }
}
