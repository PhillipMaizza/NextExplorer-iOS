import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSettings
import Foundation
import Testing
import TestUtils

@Suite("Offline item info", .isolatedDependencies)
@MainActor
struct OfflineInfoFeatureTests {
    private let root = OfflinePinnedRoot(path: TestFolder.docs, isDirectory: true)
    private var item: FileItem {
        OfflineDownloadsFeature.fileItem(from: root, dateModified: .distantPast)
    }

    private nonisolated static let metadata = FileMetadata(
        path: TestFolder.docs,
        name: TestFolder.docs,
        kind: FileItem.directoryKind,
        size: 10,
        dateModified: MockDate.date,
        dateCreated: MockDate.date
    )

    private func store(
        serverURL: URL? = TestHost.serverURL,
        phase: OfflineInfoFeature.State.Phase = .closed,
        usageGate: AsyncGate = AsyncGate(),
        metadata: @escaping @Sendable () async throws -> FileMetadata = { Self.metadata }
    ) -> TestStoreOf<OfflineInfoFeature> {
        TestStore(initialState: .init(serverURL: serverURL, phase: phase)) {
            OfflineInfoFeature()
        } withDependencies: {
            $0.filesClient.fetchMetadata = { _, _ in try await metadata() }
            $0.filesClient.fetchUsage = { _, _ in
                try await usageGate.wait()
                throw FilesClientError.offline
            }
        }
    }

    @Test("Get info opens the sheet at once and fills it when the server answers")
    func load() async {
        let usageGate = AsyncGate()
        let store = store(usageGate: usageGate)

        await store.send(.infoButtonTapped(root)) { $0.phase = .loading(item) }
        await store.receive(\.metadataResponse.success) { $0.phase = .loaded(item, Self.metadata) }
        usageGate.open()
        await store.receive(\.usageResponse.failure)
        #expect(store.state.usage == nil)
    }

    @Test("A failed load says why, and Try again loads again")
    func failure() async {
        let attempts = LockIsolated(0)
        let usageGate = AsyncGate()
        let store = store(usageGate: usageGate) {
            if attempts.withValue({ $0 += 1; return $0 }) == 1 {
                throw FilesClientError.offline
            }
            return Self.metadata
        }

        await store.send(.infoButtonTapped(root)) { $0.phase = .loading(item) }
        await store.receive(\.metadataResponse.failure) {
            $0.phase = .failed(item, FilesClientError.offline.userMessage)
        }
        await store.send(.retryButtonTapped) { $0.phase = .loading(item) }
        await store.receive(\.metadataResponse.success) { $0.phase = .loaded(item, Self.metadata) }
        usageGate.open()
        await store.receive(\.usageResponse.failure)
    }

    @Test("Closing the sheet stops the load, and a late answer does not open it again")
    func dismiss() async {
        let store = store(phase: .loading(item))

        await store.send(.dismissed) { $0.phase = .closed }
        await store.send(.metadataResponse(.success(Self.metadata)))
        await store.send(.retryButtonTapped)
    }

    @Test("Without a server there is nothing to ask")
    func noServer() async {
        await store(serverURL: nil).send(.infoButtonTapped(root))
    }

    @Test("Usage is shown only when it says something")
    func usage() async {
        let store = store(phase: .loaded(item, Self.metadata))
        let usage = StorageUsage(path: TestFile.aPhoto, size: 10, free: 90, total: 100)

        await store.send(.usageResponse(.success(usage))) { $0.usage = usage }
        await store.send(.usageResponse(.failure(.offline))) { $0.usage = nil }
    }
}
