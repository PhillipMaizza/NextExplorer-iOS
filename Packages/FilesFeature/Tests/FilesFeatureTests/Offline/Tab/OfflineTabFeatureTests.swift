import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSettings
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct OfflineTabFeatureTests {
    private func makeDownload(
        fileName: String = SampleName.reportPDF
    ) -> LocalDownload {
        LocalDownload(
            url: URL(fileURLWithPath: "/tmp/SavedEarlier/\(fileName)"),
            fileName: fileName,
            size: 1_024,
            modifiedDate: MockDate.date
        )
    }

    // MARK: Happy path

    @Test("Removing every saved download empties the list without touching the rest")
    func allDownloadsRemovedEmptiesTheList() async {
        var state = OfflineTabFeature.State()
        state.phase = .loaded
        state.downloads = [makeDownload(), makeDownload(fileName: SampleName.notesText)]
        let store = TestStore(initialState: state) { OfflineTabFeature() }

        await store.send(.allDownloadsRemoved) { $0.downloads = [] }
        await store.send(.allDownloadsRemoved)
    }

    @Test
    func onAppearLoadsDownloads() async {
        let download = makeDownload()
        let store = TestStore(initialState: OfflineTabFeature.State()) {
            OfflineTabFeature()
        } withDependencies: {
            $0.localDownloadStore.list = { _ in [download] }
        }

        // The initial scan is local and synchronous: `onAppear` fills the list inline, no
        // async response.
        await store.send(.onAppear) {
            $0.phase = .loaded
            $0.downloads = [download]
        }
    }

    @Test
    func refreshButtonTappedReloadsEvenWhenDownloadsAreAlreadyLoaded() async {
        let existing = makeDownload(fileName: TestFile.oldPDF)
        let refreshed = makeDownload(fileName: TestFile.newPDF)
        var state = OfflineTabFeature.State()
        state.downloads = [existing]

        let store = TestStore(initialState: state) {
            OfflineTabFeature()
        } withDependencies: {
            $0.localDownloadStore.list = { _ in [refreshed] }
        }

        await store.send(.refreshButtonTapped) {
            $0.phase = .loading
        }
        await store.receive(\.downloadsResponse.success) {
            $0.phase = .loaded
            $0.downloads = [refreshed]
        }
    }

    @Test
    func deleteConfirmedRemovesTheDownloadFromDiskAndFromState() async {
        let download = makeDownload()
        var state = OfflineTabFeature.State()
        state.downloads = [download]
        state.savedFile.deleteConfirmationItem = download

        let deletedURLs = LockIsolated<[URL]>([])
        let store = TestStore(initialState: state) {
            OfflineTabFeature()
        } withDependencies: {
            $0.localDownloadStore.delete = { url in deletedURLs.withValue { $0.append(url) } }
        }

        await store.send(.savedFile(.deleteConfirmed)) {
            $0.savedFile.deleteConfirmationItem = nil
        }
        await store.receive(\.savedFile.delegate.removed) {
            $0.downloads = []
        }

        #expect(deletedURLs.value == [download.url])
    }

    // MARK: Error path

    @Test
    func onAppearSurfacesAListFailureAsAReadableErrorMessage() async {
        let store = TestStore(initialState: OfflineTabFeature.State()) {
            OfflineTabFeature()
        } withDependencies: {
            $0.localDownloadStore.list = { _ in throw FilesClientError.network("disk error") }
        }

        await store.send(.onAppear) {
            $0.phase = .failed(FilesClientError.network("disk error").userMessage)
        }
    }

    @Test
    func deleteConfirmedFailureSurfacesAReadableErrorMessageAndKeepsTheItem() async {
        let download = makeDownload()
        var state = OfflineTabFeature.State()
        state.downloads = [download]
        state.savedFile.deleteConfirmationItem = download

        let store = TestStore(initialState: state) {
            OfflineTabFeature()
        } withDependencies: {
            $0.localDownloadStore.delete = { _ in throw FilesClientError.network("permission denied") }
        }

        await store.send(.savedFile(.deleteConfirmed)) {
            $0.savedFile.deleteConfirmationItem = nil
        }
        await store.receive(\.savedFile.delegate.failed) {
            $0.actionErrorMessage = FilesClientError.network("permission denied")
                .message(titled: L10n.Error.deleteFailed)
        }

        #expect(store.state.downloads == [download])
    }

    // MARK: Edge cases

    @Test(
        "Appearing does nothing while a load runs or after one landed",
        arguments: [
            (DataPhase.loading, [String]()),
            (.loaded, []),
            (.loaded, [SampleName.reportPDF]),
            (.loaded, [SampleName.reportPDF, SampleName.notesText])
        ]
    )
    func onAppearIsANoOpOnceALoadStarted(phase: DataPhase, fileNames: [String]) async {
        var state = OfflineTabFeature.State()
        state.downloads = IdentifiedArray(uniqueElements: fileNames.map { makeDownload(fileName: $0) })
        state.phase = phase
        let store = TestStore(initialState: state) {
            OfflineTabFeature()
        }

        await store.send(.onAppear)
    }

    @Test
    func deleteConfirmedWithNoConfirmationItemDoesNothing() async {
        let store = TestStore(initialState: OfflineTabFeature.State()) {
            OfflineTabFeature()
        }

        await store.send(.savedFile(.deleteConfirmed))
    }
}
