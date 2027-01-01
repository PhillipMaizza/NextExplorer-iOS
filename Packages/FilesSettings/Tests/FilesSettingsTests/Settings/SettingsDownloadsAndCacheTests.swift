import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesSettings
import FilesSettingsTestSupport
import FilesSupport
import Foundation
import NetworkClient
import ShareUploads
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SettingsDownloadsAndCacheTests: SettingsFeatureTestSupport {
    private func download(_ name: String, size: Int64) -> LocalDownload {
        LocalDownload(
            url: URL(fileURLWithPath: "/tmp/\(name)"),
            fileName: name,
            size: size,
            modifiedDate: MockDate.date
        )
    }

    @Test
    func removeAllDownloadsConfirmedDeletesEveryDownloadOfThisAccountAndDelegatesUpward() async {
        var state = makeState()
        state.storage.removeAllDownloadsPhase = .confirming
        state.storage.downloadsSize = 30
        state.$downloadScope.withLock { $0 = Constants.accountA }
        let downloads = [
            download(TestFile.aPDF, size: 10),
            download(TestFile.bPhoto, size: 20),
        ]
        let listedScopes = LockIsolated<[String]>([])
        let deletedURLs = LockIsolated<[URL]>([])
        let store = TestStore(initialState: state) {
            SettingsFeature()
        } withDependencies: {
            $0.localDownloadStore.list = { scope in
                listedScopes.withValue { $0.append(scope) }
                return downloads.filter { !deletedURLs.value.contains($0.url) }
            }
            $0.localDownloadStore.delete = { url in deletedURLs.withValue { $0.append(url) } }
        }

        await store.send(.storage(.removeAllDownloadsConfirmed)) {
            $0.storage.removeAllDownloadsPhase = .running
            $0.storage.downloadsEpoch = 1
        }
        await store.receive(\.storage.removeAllDownloadsResponse) {
            $0.storage.removeAllDownloadsPhase = .idle
            $0.storage.hasDownloads = false
            $0.storage.downloadsSize = 0
        }
        await store.receive(\.storage.delegate)
        await store.receive(\.delegate, .allDownloadsRemoved)

        #expect(listedScopes.value == [Constants.accountA, Constants.accountA])
        #expect(deletedURLs.value == [URL(fileURLWithPath: TestPath.tmpAPDF), URL(fileURLWithPath: TestPath.tmpBPhoto)])
    }

    @Test
    func theCacheSizeCountsOnlyTheAskingAccount() {
        var uploadThumbnails = LocalThumbnailStore.testValue
        uploadThumbnails.totalSizeBytes = {
            CacheAccountScope.current == Constants.accountA ? Constants.uploadThumbnailBytes : Constants.previewBytes
        }
        let preview = PreviewCacheStore(
            size: { $0 == Constants.accountA ? Constants.previewBytes : Constants.uploadThumbnailBytes },
            clear: {},
            clearAccount: { _ in }
        )

        let size = CacheAccountScope.withPinned(Constants.accountB) {
            LocalStorageFeature.cacheSizeBytes(
                scope: Constants.accountA,
                preview: preview,
                directories: .inMemory(),
                lists: .inMemory(),
                uploadThumbnails: uploadThumbnails
            )
        }

        #expect(size == 1536)
    }
}

private enum Constants {
    static let accountA = "account-a"
    static let accountB = "account-b"
    static let previewBytes: Int64 = 1024
    static let uploadThumbnailBytes: Int64 = 512
}
