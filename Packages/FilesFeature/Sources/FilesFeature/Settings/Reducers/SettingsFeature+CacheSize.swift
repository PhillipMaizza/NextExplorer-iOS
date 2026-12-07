import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import NetworkClient
import ShareUploads

extension SettingsFeature {
    static func cacheSizeBytes(
        scope: String,
        preview: PreviewCacheStore,
        directories: DirectoryCacheStore,
        lists: JSONCacheStore,
        uploadThumbnails: LocalThumbnailStore
    ) -> Int64 {
        CacheAccountScope.withPinned(scope) {
            preview.size(scope) + directories.totalSizeBytes() + lists.totalSizeBytes() + uploadThumbnails
                .totalSizeBytes()
        }
    }
}
