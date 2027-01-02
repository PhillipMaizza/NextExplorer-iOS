import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import FilesSupport
import FilesSupportTestSupport
import Foundation
import Localization
import NXTFoundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseViewValuesTests {
    let first = BrowseFixtures.file(TestFile.aText, in: TestFolder.docs, size: 100)
    let second = BrowseFixtures.file(TestFile.aPDF, in: TestFolder.docs, size: 200)
    let folder = BrowseFixtures.folder(TestFolder.reports, in: TestFolder.docs)
    let elsewhere = BrowseFixtures.file(TestFile.bText, in: TestFolder.inbox, size: 1)

    private func stagedState(_ staged: [FileItem], at path: String = TestFolder.docs) -> BrowseFeature.State {
        let state = BrowseFixtures.state(path, items: [first, second])
        state.$clipboard.withLock { $0 = FileClipboard(items: staged, operation: .copy) }
        return state
    }

    @Test("Paste menus show only with something staged, and not at the root", arguments: [
        (true, TestFolder.docs, true),
        (false, TestFolder.docs, false),
        (true, "", false),
    ])
    func pasteMenusShowOnlyWithAStagedItemBelowTheRoot(isStaged: Bool, path: String, isShown: Bool) {
        let state = BrowseFixtures.state(path)
        state.$clipboard.withLock { $0 = isStaged ? FileClipboard(items: [elsewhere], operation: .copy) : nil }

        #expect(state.isClipboardMenuShown == isShown)
    }

    @Test("The paste title counts the staged items from two on", arguments: [
        (0, L10n.Browse.actionPaste),
        (1, L10n.Browse.actionPaste),
        (2, L10n.Browse.actionPasteCount(2)),
    ])
    func thePasteTitleCountsStagedItemsFromTwoOn(count: Int, title: String) {
        let staged = Array([elsewhere, first].prefix(count))
        let state = stagedState(staged)

        #expect(state.pasteActionTitle == title)
    }

    @Test("Only an item staged by Cut is drawn dimmed", arguments: [
        (TransferOperation.move, true),
        (.copy, false),
    ])
    func onlyACutItemIsDimmed(operation: TransferOperation, isCut: Bool) {
        let state = BrowseFixtures.state(TestFolder.docs, items: [first, second])
        state.$clipboard.withLock { $0 = FileClipboard(items: [first], operation: operation) }

        #expect(state.isCut(first) == isCut)
        #expect(!state.isCut(second))
    }

    @Test("My Files is its own row at the root only", arguments: [("", true), (TestFolder.docs, false)])
    func myFilesIsItsOwnRowAtTheRootOnly(path: String, isShown: Bool) {
        var state = BrowseFixtures.state(path, items: [first])
        state.isPersonalSpaceEnabled = true

        #expect(state.isPersonalSpaceRow(.personalSpaceRow) == isShown)
        #expect(!state.isPersonalSpaceRow(first))
    }

    @Test("Paste is enabled only where the folder takes the staged items", arguments: [
        (BrowseTestSupport.fullAccess, true),
        (BrowseTestSupport.readOnlyAccess, false),
    ])
    func pasteIsEnabledOnlyWhereTheFolderTakesTheItems(access: FileAccess, canPaste: Bool) {
        var state = stagedState([elsewhere])
        state.access = access

        #expect(state.canPasteHere == canPaste)
    }

    @Test("The selection summary names each kind once, folders first")
    func theSelectionSummaryNamesEachKindOnce() {
        var state = BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs, items: [first, second, folder])
        state.selectedItemIDs = [first.id, second.id, folder.id]
        let titles = [folder, second, first].map(\.kindTitle)

        #expect(state.selectionSummary.kinds == titles.formatted(.list(type: .and, width: .narrow)))
    }

    @Test("The total waits for a selected folder's size, then adds it")
    func theTotalWaitsForASelectedFoldersSize() {
        var state = BrowseFixtures.state(TestFolder.docs, items: [first, second, folder])
        state.selectedItemIDs = [first.id, folder.id]
        #expect(state.selectionSummary.totalSize == nil)

        state.folderSizing.folderSizes[folder.id] = 50
        #expect(state.selectionSummary.totalSize == FileSizeFormat.string(150))
    }

    @Test("The location is the open folder's title, or nil across folders")
    func theLocationIsTheOpenFoldersTitleOrNilAcrossFolders() {
        var state = BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs, items: [first, second, elsewhere])
        state.selectedItemIDs = [first.id, second.id]
        #expect(state.selectionSummary.location == TestFolder.docs)

        state.selectedItemIDs = [first.id, elsewhere.id]
        #expect(state.selectionSummary.location == nil)
    }

    @Test("The modified range spans the oldest to the newest known date and skips unknown ones")
    func theModifiedRangeSpansTheKnownDates() {
        let older = BrowseFixtures.file(TestFile.aText, in: TestFolder.docs, modified: MockDate.date)
        let newer = BrowseFixtures.file(
            TestFile.aPDF,
            in: TestFolder.docs,
            modified: MockDate.date.addingTimeInterval(.day)
        )
        let unknown = BrowseFixtures.file(TestFile.bText, in: TestFolder.docs, modified: FileItem.unknownDate)
        var state = BrowseFixtures.state(TestFolder.docs, items: [newer, unknown, older])

        state.selectedItemIDs = [newer.id, unknown.id, older.id]
        #expect(state.selectionSummary.modified == MockDate.date ... MockDate.date.addingTimeInterval(.day))

        state.selectedItemIDs = [unknown.id]
        #expect(state.selectionSummary.modified == nil)

        state.selectedItemIDs = [older.id]
        #expect(state.selectionSummary.modified == MockDate.date ... MockDate.date)
    }

    @Test("The grid groups keep the shown items and split them by folder")
    func theGridGroupsKeepTheShownItemsAndSplitThem() {
        let state = BrowseFixtures.state(TestFolder.docs, items: [first, folder, second])
        let groups = state.gridGroups

        #expect(groups.items == state.displayedItems)
        #expect(groups.folders.map(\.name) == [TestFolder.reports])
        #expect(Set(groups.files.map(\.name)) == [TestFile.aText, TestFile.aPDF])
    }
}
