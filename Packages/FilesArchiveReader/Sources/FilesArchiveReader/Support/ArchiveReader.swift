import CoreModels
import Foundation
import Unrar
import ZIPFoundation

/// One entry inside a `.zip`/`.rar`, normalized across both underlying libraries' own
/// `Entry` types: `path` is the entry's full path within the archive (e.g. `"a/b/c.txt"`),
/// same shape whether it came from `ZIPFoundation` or `Unrar.swift`.
public struct ArchiveEntry: Sendable {
    public let path: String
    public let isDirectory: Bool
    public let size: UInt64
    public let dateModified: Date?
    public let isEncrypted: Bool

    public init(path: String, isDirectory: Bool, size: UInt64, dateModified: Date?, isEncrypted: Bool = false) {
        self.path = path
        self.isDirectory = isDirectory
        self.size = size
        self.dateModified = dateModified
        self.isEncrypted = isEncrypted
    }
}

public enum ArchiveReaderError: Error {
    case unsupportedFormat
    case entryNotFound
    case entryTooLarge
}

/// Keeps the archive open (`ZIPFoundation.Archive` holds a live file handle; `Unrar.Archive`
/// reopens per call but this still avoids redownloading) for the lifetime of
/// `ArchiveBrowserView`, so opening an entry for preview: including sibling asset lookups for
/// an in archive HTML/Markdown render: never refetches the archive itself. `rarEntries` is a
/// cache, not part of the "source" concept: `Unrar.Archive.entries()` fully reparses the
/// archive's header list on every call, so without this, previewing an HTML file with N
/// sibling assets inside a `.rar` would reparse the whole archive N+1 times.
/// `@unchecked Sendable`: `ZIPFoundation.Archive` / `Unrar.Archive` aren't thread safe and
/// `cachedRarEntries` is mutable, so every access to the underlying handles goes through
/// `lock`: `entries()`, `extract(_:to:)` and the `rarEntries()` cache are all serialized by
/// the type itself rather than by a caller side gating convention.
public final class ArchiveSource: @unchecked Sendable {
    let kind: Kind
    private let lock = NSLock()
    private var cachedRarEntries: [Unrar.Entry]?

    enum Kind {
        case zip(ZIPFoundation.Archive)
        case rar(Unrar.Archive)
    }

    init(_ kind: Kind) {
        self.kind = kind
    }

    func entries() throws -> [ArchiveEntry] {
        try lock.withLock {
            switch kind {
            case let .zip(archive):
                zipEntries(archive)
            case .rar:
                try rarEntries().map { entry in
                    ArchiveEntry(
                        path: entry.fileName,
                        isDirectory: entry.directory,
                        size: entry.uncompressedSize,
                        dateModified: entry.modified,
                        isEncrypted: entry.encrypted
                    )
                }
            }
        }
    }

    /// Extracts a single entry, by its full in archive path, to `destinationURL`. Both branches
    /// stream to disk rather than buffering the whole entry in memory, and both enforce a hard
    /// size ceiling (`ArchiveReader.guardExtraction` on the declared size, plus a running byte
    /// count on the actual stream) so a crafted archive whose header understates the inflated
    /// size still can't fill the device.
    func extract(_ entryPath: String, to destinationURL: URL) throws {
        try lock.withLock {
            switch kind {
            case let .zip(archive):
                try extractZip(archive, entryPath, to: destinationURL)
            case let .rar(archive):
                try extractRar(archive, entryPath, to: destinationURL)
            }
        }
    }

    private func zipEntries(_ archive: ZIPFoundation.Archive) -> [ArchiveEntry] {
        if let listed = try? ZipDirectory.entries(of: archive.url), listed.contains(where: \.isEncrypted) {
            return listed
        }
        return archive.map { entry in
            ArchiveEntry(
                path: entry.path,
                isDirectory: entry.type == .directory,
                size: entry.uncompressedSize,
                dateModified: entry.fileAttributes[.modificationDate] as? Date
            )
        }
    }

    private func extractZip(_ archive: ZIPFoundation.Archive, _ entryPath: String, to destinationURL: URL) throws {
        guard let entry = archive[entryPath] else { throw ArchiveReaderError.entryNotFound }
        let fileHandle = try Self.openDestination(for: entry.uncompressedSize, at: destinationURL)
        defer { try? fileHandle.close() }
        var written: UInt64 = 0
        _ = try archive.extract(entry, bufferSize: ByteSize.mebibyte, skipCRC32: true) { chunk in
            written += UInt64(chunk.count)
            guard written <= ArchiveReader.maxEntrySize else { throw ArchiveReaderError.entryTooLarge }
            try fileHandle.write(contentsOf: chunk)
        }
    }

    private func extractRar(_ archive: Unrar.Archive, _ entryPath: String, to destinationURL: URL) throws {
        guard let entry = try rarEntries().first(where: { $0.fileName == entryPath }) else {
            throw ArchiveReaderError.entryNotFound
        }
        let fileHandle = try Self.openDestination(for: entry.uncompressedSize, at: destinationURL)
        defer { try? fileHandle.close() }
        var written: UInt64 = 0
        var hasOverflowed = false
        var writeError: (any Error)?
        // `Unrar`'s handler can't throw, so once the running count passes the ceiling or a write
        // fails (a full disk) we stop writing and report afterward: the decoder keeps running
        // but nothing more hits disk.
        try archive.extract(entry) { chunk, _ in
            guard !hasOverflowed, writeError == nil else { return }
            written += UInt64(chunk.count)
            if written > ArchiveReader.maxEntrySize {
                hasOverflowed = true
                return
            }
            do {
                try fileHandle.write(contentsOf: chunk)
            } catch {
                writeError = error
            }
        }
        if hasOverflowed {
            throw ArchiveReaderError.entryTooLarge
        }
        if let writeError {
            throw writeError
        }
    }

    private static func openDestination(for size: UInt64, at destinationURL: URL) throws -> FileHandle {
        try ArchiveReader.guardExtraction(uncompressedSize: size, destination: destinationURL)
        try Data().write(to: destinationURL)
        return try FileHandle(forWritingTo: destinationURL)
    }

    private func rarEntries() throws -> [Unrar.Entry] {
        guard case let .rar(archive) = kind else { return [] }
        if let cachedRarEntries {
            return cachedRarEntries
        }
        let entries = try archive.entries()
        cachedRarEntries = entries
        return entries
    }
}

/// Reads a downloaded archive's contents entirely on device: there's no server endpoint for
/// this (`POST /api/files/zip/extract` only fully unpacks to disk), so this is the only way
/// to show what's inside without materializing every archive a user taps.
public enum ArchiveReader {
    /// Hard ceiling on a single extracted entry. A crafted archive (a "zip bomb") can declare a
    /// tiny compressed size yet inflate to hundreds of gigabytes; without a cap the streaming
    /// writer would fill the device before the write ever failed.
    static let maxEntrySize: UInt64 = .init(2 * ByteSize.gibibyte)

    public static func open(fileURL: URL, kind: String) throws -> ArchiveSource {
        switch kind.lowercased() {
        case "zip": try ArchiveSource(.zip(ZIPFoundation.Archive(url: fileURL, accessMode: .read)))
        case "rar": try ArchiveSource(.rar(Unrar.Archive(fileURL: fileURL)))
        default: throw ArchiveReaderError.unsupportedFormat
        }
    }

    public static func entries(from source: ArchiveSource) throws -> [ArchiveEntry] {
        try source.entries()
    }

    /// A failed extraction (too large, a full disk, a corrupt entry) leaves no partial file behind.
    public static func extract(_ entryPath: String, from source: ArchiveSource, to destinationURL: URL) throws {
        do {
            try source.extract(entryPath, to: destinationURL)
        } catch {
            try? FileManager.default.removeItem(at: destinationURL)
            throw error
        }
    }

    /// Rejects an extraction before it starts when the declared size exceeds the ceiling or the
    /// volume's available space, so an honest but huge entry never begins filling the disk.
    static func guardExtraction(uncompressedSize: UInt64, destination: URL) throws {
        guard uncompressedSize <= maxEntrySize else { throw ArchiveReaderError.entryTooLarge }
        if let available = availableCapacity(at: destination.deletingLastPathComponent()),
           uncompressedSize > available
        {
            throw ArchiveReaderError.entryTooLarge
        }
    }

    private static func availableCapacity(at url: URL) -> UInt64? {
        guard let capacity = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
            .volumeAvailableCapacityForImportantUsage else { return nil }
        return capacity >= 0 ? UInt64(capacity) : nil
    }
}
