import ComposableArchitecture
import CoreGraphics
import CoreModels
import FilesClient
import FolderPickerFeature
import Foundation
import ShareUploads

public struct ArchiveThumbnail: Equatable, @unchecked Sendable {
    let image: CGImage

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.image === rhs.image
            || (lhs.image.width == rhs.image.width
                && lhs.image.height == rhs.image.height
                && lhs.image.dataProvider?.data == rhs.image.dataProvider?.data)
    }
}

public enum ArchiveEntryText: Equatable, Sendable {
    case loading
    case loaded(text: String, markdownHTML: String)
    case failed
}

extension ArchiveBrowserFeature {
    static let maxThumbnailEntryBytes: Int64 = 20_000_000
    static let maxThumbnailPixel: CGFloat = 480
    static let maxTextPreviewBytes = 5 * ByteSize.mebibyte
    private static let thumbnailFolder = "Thumbnails"
    private static let assetsFolder = "assets"

    static func wantsThumbnail(_ entry: ArchiveListingEntry) -> Bool {
        let item = entry.fileItem
        return !entry.isDirectory && !entry.isEncrypted && item.isImage && !item.isSVG
            && (entry.size ?? .max) <= maxThumbnailEntryBytes
    }

    static func thumbnail(
        for entry: ArchiveListingEntry,
        of archive: FileItem,
        serverURL: URL,
        source: Source
    ) async -> ArchiveThumbnail? {
        guard let destination = SafeDestination.within(
            scratchDirectory(for: archive).appendingPathComponent(thumbnailFolder, isDirectory: true),
            entry.path
        )
        else { return nil }
        defer { try? FileManager.default.removeItem(at: destination) }
        do {
            try await source.write(entry.path, of: archive, serverURL: serverURL, to: destination)
            return ThumbnailRendering.image(at: destination, maxPixel: maxThumbnailPixel).map(ArchiveThumbnail.init)
        } catch {
            return nil
        }
    }

    static func text(at fileURL: URL, rendersMarkdown: Bool) -> ArchiveEntryText {
        guard let handle = try? FileHandle(forReadingFrom: fileURL) else { return .failed }
        defer { try? handle.close() }
        let data = (try? handle.read(upToCount: maxTextPreviewBytes)) ?? Data()
        let text = String(decoding: data, as: UTF8.self)
        return .loaded(text: text, markdownHTML: rendersMarkdown ? MarkdownRenderer.html(from: text) : "")
    }

    static func resolveAsset(
        _ relativePath: String,
        relativeTo directory: String,
        in archive: FileItem,
        serverURL: URL,
        source: Source
    ) async -> URL? {
        guard let resolved = RelativeAssetPath.resolve(relativePath, relativeTo: directory) else { return nil }
        let entryPath = resolved.parent.isEmpty ? resolved.name : "\(resolved.parent)/\(resolved.name)"
        let base = scratchDirectory(for: archive).appendingPathComponent(assetsFolder, isDirectory: true)
        guard let destination = SafeDestination.within(base, entryPath) else { return nil }
        try? FileManager.default.createDirectory(
            at: destination.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? FileManager.default.removeItem(at: destination)
        return await (try? source.write(entryPath, of: archive, serverURL: serverURL, to: destination)) != nil
            ? destination
            : nil
    }
}
