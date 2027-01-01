import ComposableArchitecture
import CoreModels
import DesignSystem
@testable import FolderPickerFeature
import Foundation
import Localization
import Testing
import TestUtils

@MainActor
struct DestinationPickerRowsTests: DestinationPickerTestHelpers {
    private func state() -> DestinationPickerFeature.State {
        DestinationPickerFeature.State(serverURL: serverURL, items: [file(TestFile.aText), file(TestFile.bText)])
    }

    @Test(
        "Only a file pick drops the sidebar and the New Folder button, and only a restore shows its guide",
        arguments: [
            (DestinationPickerFeature.Purpose.move, true, false),
            (.copy, true, false),
            (.upload, true, false),
            (.restore, true, true),
            (.replaceFile, false, false),
            (.launchFolder, true, false),
        ]
    )
    func purposeToggles(purpose: DestinationPickerFeature.Purpose, isFolderPick: Bool, isRestore: Bool) {
        var state = state()
        state.purpose = purpose
        #expect(state.showsSidebar == isFolderPick)
        #expect(state.showsNewFolderButton == isFolderPick)
        #expect(state.showsRestoreGuide == isRestore)
    }

    @Test("The item names read as one list, and an upload leaves them out")
    func itemNames() {
        var state = state()
        #expect(state.itemNamesLine == "\(TestFile.aText) and \(TestFile.bText)")
        #expect(state.showsItemNames)
        state.purpose = .upload
        #expect(!state.showsItemNames)
    }

    @Test("The no match message names the search term")
    func noMatches() {
        var state = state()
        state.searchQuery = PickerConstants.searchTerm
        #expect(state.noSearchMatchesMessage == L10n.EmptyState.noSearchMatches(PickerConstants.searchTerm))
    }

    @Test("Phone rows carry the recents, locations, folders and search results as titles and ids")
    func phoneRows() {
        var state = state()
        state.directoryPath = ""
        state.recents = [PickerConstants.documentsReports]
        state.locations = [folder(TestFolder.work)]
        finishLoad(&state, folders: [folder(SampleName.photos)])
        state.searchResults = [summerFolderResult(path: ""), summerFolderResult(path: TestFolder.work)]

        #expect(state.phoneRecentRows.map(\.id) == [PickerConstants.documentsReports])
        #expect(state.phoneRecentRows.map(\.subtitle) == [PickerConstants.documentsReports])
        #expect(state.phoneLocationRows.map(\.title) == [TestFolder.work])
        #expect(state.phoneFolderRows.map(\.title) == [SampleName.photos])
        #expect(state.phoneSearchRows.map(\.title) == [PickerConstants.summerFolder, PickerConstants.summerFolder])
        #expect(state.phoneSearchRows.map(\.subtitle) == [nil, TestFolder.work])
    }

    @Test("The folders inside an open folder say where they are, the top level and a lone list need no heading")
    func phoneFoldersTitle() {
        var state = state()
        state.locations = [folder(TestFolder.work)]
        state.directoryPath = ""
        #expect(state.phoneFoldersTitle == nil)
        state.directoryPath = TestPath.documentsWork
        #expect(state.phoneFoldersTitle == L10n.Browse.destinationPickerInside(TestFolder.work))
        state.locations = []
        #expect(state.phoneFoldersTitle == nil)
    }

    @Test("Sidebar rows mark the open recent and the location the browser sits inside")
    func sidebarRows() {
        var state = state()
        state.locations = [folder(TestFolder.work)]
        state.recents = [PickerConstants.documentsReports]
        state.directoryPath = PickerConstants.documentsReports
        #expect(state.sidebarRecentRows.map(\.isActive) == [true])
        #expect(state.sidebarLocationRows.map(\.isActive) == [false])
        state.directoryPath = "\(TestFolder.work)/\(PickerConstants.childFolder)"
        #expect(state.sidebarRecentRows.map(\.isActive) == [false])
        #expect(state.sidebarLocationRows.map(\.isActive) == [true])
    }

    @Test("Regular rows list folders with chevrons, search hits with their trail, and files only outside a search")
    func regularRows() {
        var state = state()
        finishLoad(&state, folders: [folder(SampleName.photos)])
        state.files = [file(TestFile.cText)]
        state.searchResults = [summerFolderResult(path: TestFolder.work)]

        #expect(state.folderRows.map(\.name) == [SampleName.photos])
        #expect(state.folderRows.map(\.showsChevron) == [true])
        #expect(state.fileRowsBelowFolders.map(\.name) == [TestFile.cText])
        #expect(state.fileRowsBelowFolders.map(\.isDirectory) == [false])
        #expect(state.searchResultRows.map(\.name) == [PickerConstants.summerFolder])
        #expect(state.searchResultRows.map(\.showsChevron) == [false])
        #expect(state.searchResultRows.map(\.detail) == [PersonalSpace.trail(TestFolder.work)])

        state.searchQuery = PickerConstants.searchTerm
        #expect(state.fileRowsBelowFolders.isEmpty)
    }
}
