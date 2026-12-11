import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct OfflineTabInspectorTests {
    private let pinnedFile = OfflineTableRow.pinned(OfflinePinnedRootUsage(
        root: OfflinePinnedRoot(path: TestPath.photosPhoto, isDirectory: false),
        sizeBytes: 10
    ))
    private let pinnedFolder = OfflineTableRow.pinned(OfflinePinnedRootUsage(
        root: OfflinePinnedRoot(path: SampleName.photos, isDirectory: true),
        sizeBytes: 10
    ))

    private func inspectedState(_ row: OfflineTableRow) -> OfflineTabFeature.State {
        var state = OfflineTabFeature.State(serverURL: BrowseTestSupport.serverURL)
        state.tableSelection = [row.id]
        return state
    }

    @Test(arguments: [
        OfflineDownloadProgress.Phase.preparing, .downloading, .completed, .waitingForNetwork, .failed("x"),
    ])
    func theRunPhaseIsKeptPerChange(phase: OfflineDownloadProgress.Phase) async {
        let store = TestStore(initialState: OfflineTabFeature.State()) { OfflineTabFeature() }

        await store.send(.offlineRunPhaseChanged(phase)) { $0.offlineRunPhase = phase }
        await store.send(.offlineRunPhaseChanged(.idle)) { $0.offlineRunPhase = .idle }
    }

    @Test
    func aPinnedFileResolvesFromTheOfflineStoreAndFillsTheRowsCopy() async {
        let kept = URL(fileURLWithPath: "/kept/a.jpg")
        let row = pinnedFile
        let store = TestStore(initialState: inspectedState(row)) { OfflineTabFeature() } withDependencies: {
            $0.offlineFileStore.localURLIgnoringStaleness = { $0.name == "a.jpg" ? kept : nil }
        }

        #expect(store.state.inspectedLocalFileURL == nil)
        await store.send(.inspectedLocalFileRequested(row))
        await store.receive(\.inspectedLocalFileResolved) {
            $0.inspectedLocalFile = OfflineTabFeature.InspectedLocalFile(rowID: row.id, url: kept)
        }
        #expect(store.state.inspectedLocalFileURL == kept)
    }

    @Test
    func aPinnedFolderHasNoLocalFileAndNeverAsksTheStore() async {
        let row = pinnedFolder
        let store = TestStore(initialState: inspectedState(row)) { OfflineTabFeature() } withDependencies: {
            $0.offlineFileStore.localURLIgnoringStaleness = { _ in URL(fileURLWithPath: "/never") }
        }

        await store.send(.inspectedLocalFileRequested(row))
        await store.receive(\.inspectedLocalFileResolved) {
            $0.inspectedLocalFile = OfflineTabFeature.InspectedLocalFile(rowID: row.id, url: nil)
        }
        #expect(store.state.inspectedLocalFileURL == nil)
    }

    @Test
    func aSavedFileResolvesOnlyWhileItExistsOnDisk() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let present = directory.appendingPathComponent("present.pdf")
        try Data("x".utf8).write(to: present)
        let missing = directory.appendingPathComponent("missing.pdf")
        let presentRow = OfflineTableRow.saved(
            LocalDownload(url: present, fileName: "present.pdf", size: 1, modifiedDate: MockDate.date)
        )
        let missingRow = OfflineTableRow.saved(
            LocalDownload(url: missing, fileName: "missing.pdf", size: 1, modifiedDate: MockDate.date)
        )
        let store = TestStore(initialState: inspectedState(presentRow)) { OfflineTabFeature() }

        await store.send(.inspectedLocalFileRequested(presentRow))
        await store.receive(\.inspectedLocalFileResolved) {
            $0.inspectedLocalFile = OfflineTabFeature.InspectedLocalFile(rowID: presentRow.id, url: present)
        }
        await store.send(.inspectedLocalFileRequested(missingRow)) { $0.inspectedLocalFile = nil }
        await store.receive(\.inspectedLocalFileResolved) {
            $0.inspectedLocalFile = OfflineTabFeature.InspectedLocalFile(rowID: missingRow.id, url: nil)
        }
    }

    @Test
    func aCopyFoundForAnotherRowIsNotShown() {
        var state = inspectedState(pinnedFile)
        state.inspectedLocalFile = OfflineTabFeature.InspectedLocalFile(
            rowID: pinnedFolder.id,
            url: URL(fileURLWithPath: "/kept/other")
        )

        #expect(state.inspectedLocalFileURL == nil)
    }

    @Test
    func theKeptCopyLookupAsksTheStoreItWasMadeWith() {
        let kept = URL(fileURLWithPath: "/kept/a.jpg")
        let state = withDependencies {
            $0.offlineFileStore.localURLIgnoringStaleness = { $0.name == "a.jpg" ? kept : nil }
        } operation: {
            OfflineTabFeature.State()
        }

        let found = state.keptCopyLookup.keptCopy(of: OfflinePinnedRoot(path: TestPath.photosPhoto, isDirectory: false))
        let other = state.keptCopyLookup.keptCopy(of: OfflinePinnedRoot(path: TestPath.docsNote, isDirectory: false))

        #expect(found() == kept)
        #expect(other() == nil)
    }
}
