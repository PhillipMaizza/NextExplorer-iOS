import CoreModels
import Foundation

/// A file the user picked (document picker / Photos / camera), already copied to an app owned
/// temp location, but not yet assigned a destination: that's chosen next in the destination
/// picker, which turns each of these into a `PendingUpload`.
public struct PickedFile: Equatable, Sendable, Identifiable {
    public let id: UUID
    public let fileURL: URL
    public let fileName: String
    public let size: Int64

    public init(id: UUID = UUID(), fileURL: URL, fileName: String, size: Int64) {
        self.id = id
        self.fileURL = fileURL
        self.fileName = fileName
        self.size = size
    }

    public var pickerItem: FileItem {
        let kind = (fileName as NSString).pathExtension.lowercased()
        return FileItem(
            name: fileName,
            path: id.uuidString,
            dateModified: FileItem.unknownDate,
            size: size,
            kind: kind.isEmpty ? FileItem.unknownKind : kind
        )
    }
}

/// One file the user picked to upload, already copied to a temp location the app owns (the
/// document picker's security scoped URLs and Photos data don't outlive the picker callback).
/// Carries the destination folder it was requested from, so uploads started in one folder
/// finish there even after the user navigates away.
public struct PendingUpload: Equatable, Sendable, Identifiable {
    public let id: UUID
    public let fileURL: URL
    public let fileName: String
    public let destination: String
    public let size: Int64?

    public init(id: UUID = UUID(), fileURL: URL, fileName: String, destination: String, size: Int64? = nil) {
        self.id = id
        self.fileURL = fileURL
        self.fileName = fileName
        self.destination = destination
        self.size = size
    }
}
