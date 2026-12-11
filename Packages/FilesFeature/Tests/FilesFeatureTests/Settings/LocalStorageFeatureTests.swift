import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import Testing

@Suite(.isolatedDependencies)
@MainActor
struct LocalStorageFeatureTests {
    private func state() -> LocalStorageFeature.State {
        LocalStorageFeature.State(
            hasDownloads: true,
            downloadsSize: 0,
            cacheSize: 0,
            removeAllDownloadsPhase: .idle,
            clearCachePhase: .idle
        )
    }

    @Test
    func theConfirmationsAskAndCancelWithoutTouchingTheStores() async {
        let store = TestStore(initialState: state()) {
            LocalStorageFeature()
        }

        await store.send(.removeAllDownloadsTapped) {
            $0.removeAllDownloadsPhase = .confirming
        }
        await store.send(.removeAllDownloadsCancelled) {
            $0.removeAllDownloadsPhase = .idle
        }
        await store.send(.cacheSizeResponse(7)) {
            $0.cacheSize = 7
        }
        await store.send(.clearCacheTapped) {
            $0.clearCachePhase = .confirming
        }
        await store.send(.clearCacheCancelled) {
            $0.clearCachePhase = .idle
        }
    }
}
