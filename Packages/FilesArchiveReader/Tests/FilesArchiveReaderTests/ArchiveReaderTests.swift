@testable import FilesArchiveReader
import Foundation
import Testing
import TestUtils
import ZIPFoundation

struct ArchiveReaderTests {
    private enum Constants {
        static let folderEntry = "docs/"
        static let nestedEntry = "docs/readme.txt"
        static let rootEntry = "top.bin"
        static let nestedBytes = Data("hello archive".utf8)
        static let rootBytes = Data(repeating: 0x7A, count: 4_096)
        static let directoryPrefix = "archive-reader-"
        static let extractedName = "extracted.bin"
        static let localHeaderSize = 30
        static let nameLengthOffset = 26
        static let extraLengthOffset = 28
        static let corruptByteCount = 4
        static let listedHeaderSize = 46
        static let flagsOffset = 8
        static let encryptedFlag: UInt8 = 1
        static let corruptBytes = Data(repeating: 0xFF, count: corruptByteCount)
    }

    private func makeDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(Constants.directoryPrefix)\(TestID.name())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func makeZip(in directory: URL) throws -> URL {
        let url = directory.appendingPathComponent(TestFile.bundleZip)
        let archive = try Archive(url: url, accessMode: .create)
        try archive.addEntry(with: Constants.folderEntry, type: .directory, uncompressedSize: Int64(0)) { (
            _: Int64,
            _: Int
        ) -> Data in Data() }
        for (path, bytes) in [
            (Constants.nestedEntry, Constants.nestedBytes),
            (Constants.rootEntry, Constants.rootBytes),
        ] {
            try archive.addEntry(with: path, type: .file, uncompressedSize: Int64(bytes.count)) { (
                position: Int64,
                size: Int
            ) -> Data in
                bytes.subdata(in: Int(position) ..< Int(position) + size)
            }
        }
        return url
    }

    @Test
    func aZipListsEveryEntryWithItsKindAndUncompressedSize() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = try ArchiveReader.open(fileURL: makeZip(in: directory), kind: TestKind.archive)

        let entries = try ArchiveReader.entries(from: source)

        #expect(entries.map(\.path) == [Constants.folderEntry, Constants.nestedEntry, Constants.rootEntry])
        #expect(entries.map(\.isDirectory) == [true, false, false])
        #expect(entries.map(\.size) == [0, UInt64(Constants.nestedBytes.count), UInt64(Constants.rootBytes.count)])
    }

    @Test("A password protected file is listed with its lock, and the files after it stay in the list")
    func aLockedZipEntryKeepsItsPlaceInTheList() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = try makeZip(in: directory)
        let unlocked = try ArchiveReader.entries(from: ArchiveReader.open(fileURL: url, kind: TestKind.archive))
        try lock(Constants.nestedEntry, in: url)

        let entries = try ArchiveReader.entries(from: ArchiveReader.open(fileURL: url, kind: TestKind.archive))

        #expect(entries.map(\.path) == [Constants.folderEntry, Constants.nestedEntry, Constants.rootEntry])
        #expect(entries.map(\.isEncrypted) == [false, true, false])
        #expect(entries.map(\.isDirectory) == [true, false, false])
        #expect(entries.map(\.size) == [0, UInt64(Constants.nestedBytes.count), UInt64(Constants.rootBytes.count)])
        #expect(entries.map(\.dateModified) == unlocked.map(\.dateModified))
    }

    private func lock(_ entryPath: String, in url: URL) throws {
        var bytes = try Data(contentsOf: url)
        let name = try #require(bytes.range(of: Data(entryPath.utf8), options: .backwards))
        bytes[name.lowerBound - Constants.listedHeaderSize + Constants.flagsOffset] |= Constants.encryptedFlag
        try bytes.write(to: url)
    }

    @Test(arguments: [TestKind.archive, "ZIP", "Zip"])
    func theFormatIsMatchedWithoutRegardToCase(_ kind: String) throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let source = try ArchiveReader.open(fileURL: makeZip(in: directory), kind: kind)

        #expect(try ArchiveReader.entries(from: source).count == 3)
    }

    @Test(arguments: [TestKind.sevenZip, TestKind.tar, "", "rarr"])
    func anUnsupportedFormatIsRefusedBeforeTheFileIsTouched(_ kind: String) {
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())

        #expect(throws: ArchiveReaderError.unsupportedFormat) {
            _ = try ArchiveReader.open(fileURL: missing, kind: kind)
        }
    }

    @Test
    func anEntryIsExtractedByteForByteByItsFullPath() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = try ArchiveReader.open(fileURL: makeZip(in: directory), kind: TestKind.archive)
        let nested = directory.appendingPathComponent("nested.out")
        let root = directory.appendingPathComponent("root.out")

        try ArchiveReader.extract(Constants.nestedEntry, from: source, to: nested)
        try ArchiveReader.extract(Constants.rootEntry, from: source, to: root)

        #expect(try Data(contentsOf: nested) == Constants.nestedBytes)
        #expect(try Data(contentsOf: root) == Constants.rootBytes)
    }

    @Test
    func extractingAgainOverwritesTheEarlierFile() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = try ArchiveReader.open(fileURL: makeZip(in: directory), kind: TestKind.archive)
        let destination = directory.appendingPathComponent("out.bin")
        try Data(repeating: 0x01, count: 10_000).write(to: destination)

        try ArchiveReader.extract(Constants.nestedEntry, from: source, to: destination)

        #expect(try Data(contentsOf: destination) == Constants.nestedBytes)
    }

    @Test
    func anEntryThatIsNotInTheArchiveIsNotFoundAndLeavesNoFile() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = try ArchiveReader.open(fileURL: makeZip(in: directory), kind: TestKind.archive)
        let destination = directory.appendingPathComponent("missing.out")

        #expect(throws: ArchiveReaderError.entryNotFound) {
            try ArchiveReader.extract("docs/other.txt", from: source, to: destination)
        }
        #expect(!FileManager.default.fileExists(atPath: destination.path))
    }

    @Test
    func anUnwritableDestinationReportsTheWriteFailureNotAMissingEntry() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = try ArchiveReader.open(fileURL: makeZip(in: directory), kind: TestKind.archive)
        let destination = directory.appendingPathComponent("absent").appendingPathComponent("out.bin")

        #expect(throws: CocoaError.self) {
            try ArchiveReader.extract(Constants.nestedEntry, from: source, to: destination)
        }
    }

    @Test("An entry that fails partway leaves no partial file behind")
    func aFailedExtractionLeavesNoPartialFile() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent(TestFile.bundleZip)
        let archive = try Archive(url: url, accessMode: .create)
        try archive.addEntry(
            with: Constants.rootEntry,
            type: .file,
            uncompressedSize: Int64(Constants.rootBytes.count),
            compressionMethod: .deflate
        ) { (position: Int64, size: Int) -> Data in
            Constants.rootBytes.subdata(in: Int(position) ..< Int(position) + size)
        }
        try corruptFirstEntryData(of: url)
        let source = try ArchiveReader.open(fileURL: url, kind: TestKind.archive)
        let destination = directory.appendingPathComponent(Constants.extractedName)

        #expect(throws: (any Error).self) {
            try ArchiveReader.extract(Constants.rootEntry, from: source, to: destination)
        }
        #expect(!FileManager.default.fileExists(atPath: destination.path))
    }

    /// Overwrites the start of the first entry's deflate stream with a reserved block type, so
    /// inflating it fails after the destination file was created.
    private func corruptFirstEntryData(of url: URL) throws {
        var bytes = try Data(contentsOf: url)
        let nameLength = Int(bytes[Constants.nameLengthOffset]) | Int(bytes[Constants.nameLengthOffset + 1]) << 8
        let extraLength = Int(bytes[Constants.extraLengthOffset]) | Int(bytes[Constants.extraLengthOffset + 1]) << 8
        let dataStart = Constants.localHeaderSize + nameLength + extraLength
        bytes.replaceSubrange(dataStart ..< dataStart + Constants.corruptByteCount, with: Constants.corruptBytes)
        try bytes.write(to: url)
    }

    @Test
    func theEntryPathMustMatchExactlyNotByItsFileName() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = try ArchiveReader.open(fileURL: makeZip(in: directory), kind: TestKind.archive)

        #expect(throws: ArchiveReaderError.entryNotFound) {
            try ArchiveReader.extract(TestFile.readmeText, from: source, to: directory.appendingPathComponent("x.out"))
        }
    }

    @Test(arguments: [ArchiveReader.maxEntrySize + 1, UInt64.max])
    func aDeclaredSizeOverTheCeilingIsRefusedBeforeExtracting(_ size: UInt64) {
        let destination = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())

        #expect(throws: ArchiveReaderError.entryTooLarge) {
            try ArchiveReader.guardExtraction(uncompressedSize: size, destination: destination)
        }
    }

    @Test
    func anEmptyEntryIsAlwaysAllowed() {
        let destination = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())

        #expect(throws: Never.self) {
            try ArchiveReader.guardExtraction(uncompressedSize: 0, destination: destination)
        }
    }
}
