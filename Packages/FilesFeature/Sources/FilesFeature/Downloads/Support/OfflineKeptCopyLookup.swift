import CoreModels
import FilesClient
import FilesSettings
import Foundation

struct OfflineKeptCopyLookup: Equatable, Sendable {
    let store: OfflineFileStore

    static func == (_: Self, _: Self) -> Bool {
        true
    }

    func keptCopy(of root: OfflinePinnedRoot) -> @Sendable () -> URL? {
        let store = store
        let item = OfflineDownloadsFeature.fileItem(from: root)
        return { store.localURLIgnoringStaleness(item) }
    }
}
