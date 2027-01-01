import CoreModels
import Foundation

/// What the preview already fetched for the file it opened on, so that page shows it at once
/// instead of asking the server again.
public struct GalleryPreload: Equatable {
    var itemID: String?
    var fileURL: URL?
    var text: String?

    public init(
        itemID: String? = nil,
        fileURL: URL? = nil,
        text: String? = nil
    ) {
        self.itemID = itemID
        self.fileURL = fileURL
        self.text = text
    }

    func fileURL(for item: FileItem) -> URL? {
        item.id == itemID ? fileURL : nil
    }

    func text(for item: FileItem) -> String? {
        item.id == itemID ? text : nil
    }
}
