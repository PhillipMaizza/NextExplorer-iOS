import DesignSystem
import Foundation
import ShareUploads

/// The seeded thumbnail of a file just shared into the app (`LocalThumbnailStore`), read and
/// decoded off the main actor. A file too old to have a seed returns `nil` without touching the
/// disk, so a folder of older files scrolls exactly as before.
enum SeededThumbnail {
    struct File {
        let path: String
        let size: Int64
        let modified: Date
    }

    static func image(
        from store: LocalThumbnailStore,
        file: File,
        maxPixel: CGFloat,
        priority: TaskPriority,
        now: Date
    ) async -> PlatformImage? {
        guard LocalThumbnailStore.canHaveSeed(modified: file.modified, now: now) else { return nil }
        return await Task.detached(priority: priority) {
            store.thumbnail(file.path, file.size, file.modified).flatMap { ImageDownsampling.image(
                from: $0,
                maxPixelDimension: maxPixel
            ) }
        }.value
    }
}
