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
        let report = download("report.txt")
        var state = OfflineTabFeature.State(serverURL: TestHost.serverURL)
        state.downloads = IdentifiedArray(uniqueElements: [download("a.txt"), report, download("b.txt")])
        state.selectedDownloadIDs = Set(state.downloads.map(\.id))
        let store = TestStore(initialState: state) { OfflineTabFeature() }

        await store.send(.searchQueryChanged("rep")) {
            $0.searchQuery = "rep"
            $0.selectedDownloadIDs = [report.id]
        }
    }

    @Test("The list follows the sort and its direction, and the search narrows it")
    func theListFollowsTheSortSearchAndDirection() {
        func download(_ name: String, size: Int64) -> LocalDownload {
            LocalDownload(
                url: URL(fileURLWithPath: "/saved/\(name)"),
                fileName: name,
                size: size,
                modifiedDate: MockDate.date
            )
        }
        var state = OfflineTabFeature.State(serverURL: TestHost.serverURL)
        state.downloads = IdentifiedArray(uniqueElements: [
            download("b.txt", size: 30), download("a.txt", size: 20), download("report.txt", size: 10),
        ])

        #expect(state.displayedDownloads.map(\.fileName) == ["a.txt", "b.txt", "report.txt"])

        state.sortDirection = .descending
        #expect(state.displayedDownloads.map(\.fileName) == ["report.txt", "b.txt", "a.txt"])

        state.sortOption = .size
        #expect(state.displayedDownloads.map(\.fileName) == ["b.txt", "a.txt", "report.txt"])

        state.searchQuery = "rep"
        #expect(state.displayedDownloads.map(\.fileName) == ["report.txt"])
    }
}
