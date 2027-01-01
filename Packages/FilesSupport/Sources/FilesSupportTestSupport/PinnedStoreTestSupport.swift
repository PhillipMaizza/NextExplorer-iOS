import CoreModels
import FilesClient

public protocol PinnedStoreTestSupport {}

public extension PinnedStoreTestSupport {
    func pinnedStore(_ paths: [String]) -> OfflineFileStore {
        let offline = OfflineFileStore.inMemory()
        offline.setPinnedRoots(paths.map { OfflinePinnedRoot(path: $0, isDirectory: true) })
        return offline
    }
}
