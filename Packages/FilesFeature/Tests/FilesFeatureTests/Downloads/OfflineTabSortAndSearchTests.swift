import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import FilesSettings
import FilesSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct OfflineTabSortAndSearchTests {
    private func store() -> TestStoreOf<OfflineTabFeature> {
        TestStore(initialState: OfflineTabFeature.State(serverURL: TestHost.serverURL)) { OfflineTabFeature() }
    }

    @Test("Typing a search, choosing a sort and flipping its direction are each kept as set")
    func searchAndSortAreKept() async {
        let store = store()

        await store.send(.searchQueryChanged("rep")) { $0.searchQuery = "rep" }
        await store.send(.sortChanged(.size, .ascending)) { $0.sortOption = .size }
        await store.send(.sortChanged(.size, .descending)) { $0.sortDirection = .descending }
        await store.send(.searchQueryChanged("")) { $0.searchQuery = "" }
    }

    @Test("A search drops the selected downloads it hides, so a bulk delete only reaches what is shown")
    func aSearchDropsTheHiddenSelection() async {
        func download(_ name: String) -> LocalDownload {
            LocalDownload(
                url: URL(fileURLWithPath: "/saved/\(name)"), fileName: name, size: 1, modifiedDate: MockDate.date
            )
        }
        let report = download(TestFile.reportText)
        var state = OfflineTabFeature.State(serverURL: TestHost.serverURL)
        state.downloads = IdentifiedArray(uniqueElements: [download(TestFile.aText), report, download(TestFile.bText)])
        state.selectedDownloadIDs = Set(state.downloads.map(\.id))
        let store = TestStore(initialState: state) { OfflineTabFeature() }

        await store.send(.searchQueryChanged("rep")) {
            $0.searchQuery = "rep"
            $0.selectedDownloadIDs = [report.id]
        }
    }
}
