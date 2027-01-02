import ComposableArchitecture
import CoreGraphics
import CoreModels
import FilesClient
import FilesSupport
import FilesTextViewer
import Foundation
import ShareUploads

public struct ArchiveThumbnail: Equatable, Sendable {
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

extension ArchiveBrowserFeature.State {
    mutating func keep(_ thumbnail: ArchiveThumbnail, at path: String) {
        if thumbnails.updateValue(thumbnail, forKey: path) == nil {
            thumbnailOrder.append(path)
        }
        if thumbnailOrder.count > ArchiveBrowserFeature.maxThumbnails {
            thumbnails[thumbnailOrder.removeFirst()] = nil
        }
    }
}

extension ArchiveBrowserFeature {
    static let maxThumbnailEntryBytes: Int64 = 20_000_000
    static let maxThumbnails = 200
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
            thumbnailDirectory(for: archive),
            entry.path
        )
        else { return nil }
        @Dependency(\.sessionScratchStore) var sessionScratchStore
        defer { sessionScratchStore.remove(destination) }
        do {
            try await source.write(entry.path, of: archive, serverURL: serverURL, to: destination)
            return ThumbnailRendering.image(at: destination, maxPixel: maxThumbnailPixel).map(ArchiveThumbnail.init)
        } catch {
            return nil
        }
    }

    static func thumbnailDirectory(for archive: FileItem) -> URL {
        let scratch = scratchDirectory(for: archive)
        return scratch.deletingLastPathComponent()
            .appendingPathComponent(scratch.lastPathComponent + thumbnailFolder, isDirectory: true)
    }

    func requestText(_ state: State, rendersMarkdown: Bool) -> Effect<Action> {
        guard let entry = state.entry, case let .loaded(url) = entry.phase else { return .none }
        return .run { send in
            let text = Self.text(at: url, rendersMarkdown: rendersMarkdown)
            guard !Task.isCancelled else { return }
            await send(.textResponse(path: entry.path, text))
        }
        .cancellable(id: CancelID.text, cancelInFlight: true)
    }

    static func text(at fileURL: URL, rendersMarkdown: Bool) -> ArchiveEntryText {
        guard let handle = try? FileHandle(forReadingFrom: fileURL) else { return .failed }
        defer { try? handle.close() }
        let data = (try? handle.read(upToCount: maxTextPreviewBytes)) ?? Data()
        let text = String(decoding: data, as: UTF8.self)
        return .loaded(text: text, markdownHTML: rendersMarkdown ? MarkdownRenderer.html(from: text) : "")
    }

    func requestAsset(_ relativePath: String, in state: State) -> Effect<Action> {
        guard let entry = state.entry else { return .none }
        let directory = (entry.path as NSString).deletingLastPathComponent
        let archive = state.archive
        let serverURL = state.serverURL
        let source = state.source
        return .run { send in
            let url = await Self.resolveAsset(
                relativePath,
                relativeTo: directory,
                in: archive,
                serverURL: serverURL,
                source: source
            )
            await send(.assetResolved(entry: entry.path, relativePath: relativePath, url))
        }
        .cancellable(id: CancelID.asset)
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
        @Dependency(\.sessionScratchStore) var sessionScratchStore
        sessionScratchStore.prepare(destination)
        return await (try? source.write(entryPath, of: archive, serverURL: serverURL, to: destination)) != nil
            ? destination
            : nil
    }
}
