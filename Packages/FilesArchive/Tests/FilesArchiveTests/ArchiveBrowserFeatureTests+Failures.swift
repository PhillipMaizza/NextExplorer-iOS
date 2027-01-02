import ComposableArchitecture
import CoreModels
@testable import FilesArchive
import FilesClient
import Foundation
import Testing
import TestUtils

extension ArchiveBrowserFeatureTests {
    @Test("An archive that can be neither browsed nor downloaded says why instead of loading forever")
    func unreachableArchiveFails() async {
        let store = store {
            $0.filesClient.serverFeatures = { _ in ServerFeatures() }
            $0.filesClient.downloadRawFile = { _, _ in throw FilesClientError.offline }
        }

        await store.send(.task) { $0.phase = .loading }
        await store.receive(\.sourceResolved.failure) {
            $0.phase = .failed(ArchiveBrowserFeature.failure(for: FilesClientError.offline).message)
        }
    }

    @Test("An entry that cannot be read says so on its own page")
    func unreadableEntryFails() async {
        let store = store {
            $0.filesClient.downloadArchiveEntry = { _, _, _ in throw FilesClientError.offline }
        }
        await openRoot(store)

        await store.send(.fileOpened(notes)) { $0.entry = .init(path: SampleName.notesText, phase: .loading) }
        await store.receive(\.entryResponse) {
            $0.entry?.phase = .failed(ArchiveBrowserFeature.failure(for: FilesClientError.offline).message)
        }
    }
}
