import CoreModels
import Foundation
@testable import ShareUploads
import Testing
import TestUtils
import UniformTypeIdentifiers

extension SharedItemLoaderStagingTests {
    @Test("A placeholder is downloaded before it is read, a local file is simply read")
    func downloadBeforeRead() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent(Constants.textName)
        try Data("body".utf8).write(to: file)
        let downloads = LockedList()

        let placeholder = FileAccess(ubiquityStatus: { _ in .notDownloaded }, startDownload: { downloads.add($0) })
        let read = try placeholder.read(file) { try String(contentsOf: $0, encoding: .utf8) }
        #expect(read == "body")
        #expect(downloads.items == [file])

        let local = FileAccess(ubiquityStatus: { _ in .current }, startDownload: { downloads.add($0) })
        _ = try local.read(file) { $0 }
        let plain = FileAccess(ubiquityStatus: { _ in nil }, startDownload: { downloads.add($0) })
        _ = try plain.read(file) { $0 }
        #expect(downloads.items == [file], "no further download for files already here")
    }

    @Test("A failed download request stops the read and the error is passed on")
    func downloadFailure() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("x-\(TestID.uuid().uuidString)")
        let access = FileAccess(
            ubiquityStatus: { _ in .notDownloaded },
            startDownload: { _ in throw CocoaError(.fileReadNoPermission) }
        )
        #expect(throws: CocoaError.self) {
            try access.read(file) { $0 }
        }
    }

    @Test("A file the body cannot read surfaces the body's error")
    func bodyErrorPropagates() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent(Constants.textName)
        try Data("body".utf8).write(to: file)

        #expect(throws: ShareUploadError.insufficientSpace) {
            try FileAccess(ubiquityStatus: { _ in nil }, startDownload: { _ in }).read(file) { _ -> Int in
                throw ShareUploadError.insufficientSpace
            }
        }
    }

    @Test("Staging a file URL asks for the download first, then writes the envelope from the coordinated read")
    func stagingDownloadsPlaceholders() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent(Constants.cloudName)
        try Data(Constants.cloudBytes.utf8).write(to: file)
        let downloads = LockedList()
        let access = FileAccess(ubiquityStatus: { _ in .notDownloaded }, startDownload: { downloads.add($0) })

        let staged = try await SharedItemLoader.stageFile(at: file, in: batch(in: root), access: access)

        #expect(downloads.items == [file])
        #expect(try envelopeText(staged).contains(Constants.cloudBytes))
        #expect(staged.fileName == Constants.cloudName)
    }
}

final class LockedList: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: [URL] = []

    var items: [URL] {
        lock.withLock { stored }
    }

    func add(_ url: URL) {
        lock.withLock { stored.append(url) }
    }
}

private enum Constants {
    static let cloudBytes = "cloud bytes"
    static let cloudName = "Cloud.pdf"
    static let textName = "doc.txt"
}
