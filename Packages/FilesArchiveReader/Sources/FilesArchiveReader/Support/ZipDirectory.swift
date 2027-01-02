import CoreModels
import Foundation

enum ZipDirectory {
    private enum Signature {
        static let end: UInt32 = 0x0605_4B50
        static let wideLocator: UInt32 = 0x0706_4B50
        static let wideEnd: UInt32 = 0x0606_4B50
        static let entry: UInt32 = 0x0201_4B50
    }

    private enum Length {
        static let end = 22
        static let comment = 65535
        static let wideLocator = 20
        static let wideEnd = 56
        static let entry = 46
        static let extraHeader = 4
        static let directory = UInt64(64 * ByteSize.mebibyte)
    }

    private enum Flag {
        static let encrypted: UInt16 = 1
        static let utf8: UInt16 = 1 << 11
    }

    private static let wideSizeField: UInt16 = 1
    private static let codePage437 = String.Encoding(
        rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.dosLatinUS.rawValue))
    )

    static func entries(of fileURL: URL) throws -> [ArchiveEntry] {
        let file = try FileHandle(forReadingFrom: fileURL)
        defer { try? file.close() }
        let fileSize = try file.seekToEnd()
        let tailSize = min(fileSize, UInt64(Length.end + Length.comment + Length.wideLocator))
        let tail = try ByteReader(file, at: fileSize - tailSize, count: tailSize)
        let directory = try directoryRange(in: tail, of: file, fileSize: fileSize)
        guard directory.size <= min(fileSize, Length.directory), directory.offset <= fileSize - directory.size
        else { throw CocoaError(.fileReadCorruptFile) }
        return try entries(in: ByteReader(file, at: directory.offset, count: directory.size))
    }

    private static func directoryRange(
        in tail: ByteReader, of file: FileHandle, fileSize: UInt64
    ) throws -> (offset: UInt64, size: UInt64) {
        guard let end = stride(from: tail.count - Length.end, through: 0, by: -1).first(where: {
                  tail.integer(at: $0, as: UInt32.self) == Signature.end
              }),
              let size = tail.integer(at: end + 12, as: UInt32.self),
              let offset = tail.integer(at: end + 16, as: UInt32.self)
        else { throw CocoaError(.fileReadCorruptFile) }
        guard size == .max || offset == .max else { return (UInt64(offset), UInt64(size)) }
        let locator = end - Length.wideLocator
        guard tail.integer(at: locator, as: UInt32.self) == Signature.wideLocator,
              let wideOffset = tail.integer(at: locator + 8, as: UInt64.self), wideOffset < fileSize
        else { throw CocoaError(.fileReadCorruptFile) }
        let wideEnd = try ByteReader(file, at: wideOffset, count: UInt64(Length.wideEnd))
        guard wideEnd.integer(at: 0, as: UInt32.self) == Signature.wideEnd,
              let wideSize = wideEnd.integer(at: 40, as: UInt64.self),
              let wideStart = wideEnd.integer(at: 48, as: UInt64.self)
        else { throw CocoaError(.fileReadCorruptFile) }
        return (wideStart, wideSize)
    }

    private static func entries(in directory: ByteReader) -> [ArchiveEntry] {
        var entries: [ArchiveEntry] = []
        var start = 0
        while directory.integer(at: start, as: UInt32.self) == Signature.entry,
              let nameLength = directory.integer(at: start + 28, as: UInt16.self).map(Int.init),
              let extraLength = directory.integer(at: start + 30, as: UInt16.self).map(Int.init),
              let commentLength = directory.integer(at: start + 32, as: UInt16.self).map(Int.init)
        {
            if let entry = entry(at: start, nameLength: nameLength, extraLength: extraLength, in: directory) {
                entries.append(entry)
            }
            start += Length.entry + nameLength + extraLength + commentLength
        }
        return entries
    }

    private static func entry(
        at start: Int, nameLength: Int, extraLength: Int, in directory: ByteReader
    ) -> ArchiveEntry? {
        guard let flags = directory.integer(at: start + 8, as: UInt16.self),
              let time = directory.integer(at: start + 12, as: UInt16.self),
              let day = directory.integer(at: start + 14, as: UInt16.self),
              let size = directory.integer(at: start + 24, as: UInt32.self),
              let name = directory.data(at: start + Length.entry, count: nameLength),
              let path = String(data: name, encoding: flags & Flag.utf8 == 0 ? codePage437 : .utf8)
        else { return nil }
        let extra = start + Length.entry + nameLength
        return ArchiveEntry(
            path: path,
            isDirectory: path.hasSuffix("/"),
            size: size == .max ? wideSize(in: directory, from: extra, to: extra + extraLength) : UInt64(size),
            dateModified: date(day: Int(day), time: Int(time)),
            isEncrypted: flags & Flag.encrypted != 0
        )
    }

    private static func wideSize(in directory: ByteReader, from start: Int, to end: Int) -> UInt64 {
        var field = start
        while field + Length.extraHeader <= end,
              let id = directory.integer(at: field, as: UInt16.self),
              let length = directory.integer(at: field + 2, as: UInt16.self)
        {
            if id == wideSizeField {
                return directory.integer(at: field + Length.extraHeader, as: UInt64.self) ?? UInt64(UInt32.max)
            }
            field += Length.extraHeader + Int(length)
        }
        return UInt64(UInt32.max)
    }

    private static func date(day: Int, time: Int) -> Date? {
        DateComponents(
            calendar: Calendar(identifier: .gregorian), timeZone: .gmt,
            year: 1980 + day >> 9, month: day >> 5 & 15, day: day & 31,
            hour: time >> 11, minute: time >> 5 & 63, second: (time & 31) * 2
        ).date
    }
}

private struct ByteReader {
    private let bytes: Data

    var count: Int {
        bytes.count
    }

    init(_ file: FileHandle, at offset: UInt64, count: UInt64) throws {
        try file.seek(toOffset: offset)
        bytes = try Data(file.read(upToCount: Int(count)) ?? Data())
    }

    func integer<Value: FixedWidthInteger>(at offset: Int, as _: Value.Type) -> Value? {
        data(at: offset, count: MemoryLayout<Value>.size)?.reversed().reduce(Value.zero) { $0 << 8 | Value($1) }
    }

    func data(at offset: Int, count: Int) -> Data? {
        guard offset >= 0, count >= 0, offset <= bytes.count - count else { return nil }
        return bytes.subdata(in: offset ..< offset + count)
    }
}
