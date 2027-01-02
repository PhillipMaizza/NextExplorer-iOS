import FilesClient
import Foundation
import Testing
import TestUtils

@Suite("Protected cache directory")
struct ProtectedCacheDirectoryTests {
    private enum Constants {
        static let name = "Cache"
        static let entryBytes = 100
        static let accountPrefix = "account-a-"
        static let otherPrefix = "account-b-"
        static let otherExtension = "tmp"
        static let writeEntryCap = 2
        static let roomyEntryCap = 20
    }

    private func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("ProtectedCache-\(TestID.uuid().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// Writes `name.json` of `Constants.entryBytes`, last modified `age` seconds after `MockDate.date`.
    private func write(
        _ name: String,
        in directory: ProtectedCacheDirectory,
        age: TimeInterval,
        extension fileExtension: String = TestKind.json
    ) throws {
        let url = directory.url.appendingPathComponent(name).appendingPathExtension(fileExtension)
        try Data(count: Constants.entryBytes).write(to: url)
        try FileManager.default.setAttributes(
            [.modificationDate: MockDate.date.addingTimeInterval(age)],
            ofItemAtPath: url.path
        )
    }

    private func names(in directory: ProtectedCacheDirectory) -> [String] {
        directory.entriesByAge().map { $0.url.deletingPathExtension().lastPathComponent }
    }

    @Test("The folder is created, excluded from backup")
    func theFolderIsCreatedAndExcludedFromBackup() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let directory = try #require(ProtectedCacheDirectory(
            name: Constants.name,
            base: root,
            fileExtension: TestKind.json
        ))

        let values = try directory.url.resourceValues(forKeys: [.isDirectoryKey, .isExcludedFromBackupKey])
        #expect(values.isDirectory == true)
        #expect(values.isExcludedFromBackup == true)
    }

    @Test("Entries list oldest first and count only the store's own extension")
    func entriesAreOldestFirstAndOnlyTheStores() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let directory = try #require(ProtectedCacheDirectory(
            name: Constants.name,
            base: root,
            fileExtension: TestKind.json
        ))
        try write("new", in: directory, age: 20)
        try write("old", in: directory, age: 10)
        try write(TestValue.other, in: directory, age: 0, extension: Constants.otherExtension)

        #expect(names(in: directory) == ["old", "new"])
        #expect(directory.totalSizeBytes(withPrefix: "") == 200)
    }

    @Test("Past the entry cap the oldest entries go first")
    func evictionByCountDropsTheOldest() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let directory = try #require(ProtectedCacheDirectory(
            name: Constants.name,
            base: root,
            fileExtension: TestKind.json
        ))
        for (age, name) in ["a", "b", "c"].enumerated() {
            try write(name, in: directory, age: TimeInterval(age))
        }

        directory.evict(maxEntries: 2, maxTotalBytes: .max)

        #expect(names(in: directory) == ["b", "c"])
    }

    @Test("Past the byte cap the oldest entries go until the rest fit")
    func evictionByBytesDropsTheOldest() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let directory = try #require(ProtectedCacheDirectory(
            name: Constants.name,
            base: root,
            fileExtension: TestKind.json
        ))
        for (age, name) in ["a", "b", "c"].enumerated() {
            try write(name, in: directory, age: TimeInterval(age))
        }

        directory.evict(maxEntries: .max, maxTotalBytes: 150)

        #expect(names(in: directory) == ["c"])
    }

    /// Writes `name.json` through the store's own `write` under an entry cap of two, then dates it
    /// `age` seconds after `MockDate.date`; `nil` leaves it dated now, newer than every dated entry.
    private func put(_ name: String, in directory: ProtectedCacheDirectory, age: TimeInterval?) throws {
        let url = directory.url.appendingPathComponent(name).appendingPathExtension(TestKind.json)
        try directory.write(
            Data(count: Constants.entryBytes),
            to: url,
            maxEntries: Constants.writeEntryCap,
            maxTotalBytes: .max
        )
        if let age {
            try FileManager.default.setAttributes(
                [.modificationDate: MockDate.date.addingTimeInterval(age)],
                ofItemAtPath: url.path
            )
        }
    }

    @Test("A write past the entry cap evicts the oldest; replacing an entry does not count twice")
    func writesKeepTheEntryCap() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let directory = try #require(ProtectedCacheDirectory(
            name: Constants.name,
            base: root,
            fileExtension: TestKind.json
        ))
        try put("a", in: directory, age: 0)
        try put("b", in: directory, age: 1)
        try put("b", in: directory, age: 1)

        #expect(names(in: directory) == ["a", "b"])

        try put("c", in: directory, age: nil)

        #expect(names(in: directory) == ["b", "c"])
    }

    @Test("A full cache makes room for several writes at once, so the next one lists nothing", arguments: [
        (entries: Constants.roomyEntryCap, bytes: Int64.max),
        (entries: .max, bytes: Int64(Constants.roomyEntryCap * Constants.entryBytes)),
    ])
    func aFullCacheMakesRoomForSeveralWrites(cap: (entries: Int, bytes: Int64)) throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let directory = try #require(ProtectedCacheDirectory(
            name: Constants.name,
            base: root,
            fileExtension: TestKind.json
        ))
        for index in 0 ... Constants.roomyEntryCap {
            try write("\(index)", in: directory, age: TimeInterval(index))
        }

        directory.evict(maxEntries: cap.entries, maxTotalBytes: cap.bytes)

        #expect(names(in: directory) == (3 ... Constants.roomyEntryCap).map(String.init))
    }

    @Test("An entry removed by other means never makes a write evict a live one")
    func removedEntriesAreNotMadeUpFor() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let directory = try #require(ProtectedCacheDirectory(
            name: Constants.name,
            base: root,
            fileExtension: TestKind.json
        ))
        try put("a", in: directory, age: 0)
        try put("b", in: directory, age: 1)
        try FileManager.default.removeItem(
            at: directory.url.appendingPathComponent("a").appendingPathExtension(TestKind.json)
        )

        try put("c", in: directory, age: nil)

        #expect(names(in: directory) == ["b", "c"])
    }

    @Test("One account's entries can be removed, keeping the other's")
    func removingOneAccountKeepsTheOther() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let directory = try #require(ProtectedCacheDirectory(
            name: Constants.name,
            base: root,
            fileExtension: TestKind.json
        ))
        try write(Constants.accountPrefix + "1", in: directory, age: 0)
        try write(Constants.otherPrefix + "1", in: directory, age: 1)

        directory.removeEntries(withPrefix: Constants.accountPrefix)

        #expect(names(in: directory) == [Constants.otherPrefix + "1"])
    }

    @Test("Removing everything empties the folder, other files included")
    func removeAllEmptiesTheFolder() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let directory = try #require(ProtectedCacheDirectory(
            name: Constants.name,
            base: root,
            fileExtension: TestKind.json
        ))
        try write("a", in: directory, age: 0)
        try write(TestValue.other, in: directory, age: 0, extension: Constants.otherExtension)

        directory.removeAll()

        #expect(try FileManager.default.contentsOfDirectory(atPath: directory.url.path).isEmpty)
    }
}
