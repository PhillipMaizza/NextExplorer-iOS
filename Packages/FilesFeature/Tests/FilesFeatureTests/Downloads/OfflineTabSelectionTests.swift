import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import FilesSettings
import Foundation
import Testing
import TestUtils

struct OfflineTabSelectionTests {
    private func download(_ name: String) -> LocalDownload {
        LocalDownload(url: URL(fileURLWithPath: "/saved/\(name)"), fileName: name, size: 1, modifiedDate: MockDate.date)
    }

    private func state(selecting: [String], pinned: Set<String> = []) -> OfflineTabFeature.State {
        var state = OfflineTabFeature.State(serverURL: TestHost.serverURL)
        state.downloads = IdentifiedArray(uniqueElements: [download(TestFile.aText), download(TestFile.bText)])
        state.selectedDownloadIDs = Set(selecting.map { download($0).id })
        state.selectedPinnedPaths = pinned
        return state
    }

    @Test("The selected downloads are handed over by address, in the order of the list")
    func selectedDownloadURLsFollowTheSelection() {
        #expect(state(selecting: [TestFile.bText]).selectedDownloadURLs == [URL(fileURLWithPath: "/saved/b.txt")])
        #expect(state(selecting: []).selectedDownloadURLs.isEmpty)
        #expect(state(selecting: [TestFile.aText, TestFile.bText]).selectedDownloadURLs
            == [URL(fileURLWithPath: "/saved/a.txt"), URL(fileURLWithPath: "/saved/b.txt")])
    }

    @Test("Select All reads as on only when every download and every kept folder is selected", arguments: [
        ([TestFile.aText, TestFile.bText], Set([TestFolder.docs]), 1, true),
        ([TestFile.aText], Set([TestFolder.docs]), 1, false),
        ([TestFile.aText, TestFile.bText], Set<String>(), 1, false),
        ([], Set<String>(), 0, false),
        ([TestFile.aText, TestFile.bText], Set<String>(), 0, true),
    ])
    func selectAllNeedsEverything(selected: [String], pinned: Set<String>, pinnedCount: Int, isAll: Bool) {
        #expect(state(selecting: selected, pinned: pinned).isAllSelected(pinnedCount: pinnedCount) == isAll)
    }

    @Test("An empty Offline list is never all selected, even though nothing is missing")
    func anEmptyListIsNeverAllSelected() {
        let state = OfflineTabFeature.State(serverURL: TestHost.serverURL)

        #expect(!state.isAllSelected(pinnedCount: 0))
    }
}
