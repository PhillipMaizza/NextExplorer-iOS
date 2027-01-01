@testable import FilesClient
import Foundation
import NetworkClient
import Testing
import TestUtils

@Suite("SessionScratchStore")
struct SessionScratchStoreTests {
    @Test("Purging removes every scratch folder and stray download, and nothing else")
    func purgeRemovesScratchOnly() throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory.appendingPathComponent(
            "scratch-test-\(TestID.name())",
            isDirectory: true
        )
        defer { try? fileManager.removeItem(at: root) }
        let archive = root.appendingPathComponent(SessionScratchLocation.archiveBrowser)
            .appendingPathComponent("Files_a.zip")
        let uploads = root.appendingPathComponent(SessionScratchLocation.pendingUploads)
        try fileManager.createDirectory(at: archive, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: uploads, withIntermediateDirectories: true)
        try Data(Constants.scratchContent.utf8).write(to: archive.appendingPathComponent("entry.txt"))
        try Data(Constants.scratchContent.utf8).write(to: uploads.appendingPathComponent(TestFile.photo))
        let strayDownload = root.appendingPathComponent("\(NetworkClient.downloadTemporaryFilePrefix)\(TestID.name())")
        try Data(Constants.scratchContent.utf8).write(to: strayDownload)
        let unrelated = root.appendingPathComponent("someone-else.tmp")
        try Data("keep".utf8).write(to: unrelated)
        let html = root.appendingPathComponent(SessionScratchLocation.htmlPreview).appendingPathComponent("doc")
        try fileManager.createDirectory(at: html, withIntermediateDirectories: true)
        try Data(Constants.scratchContent.utf8).write(to: html.appendingPathComponent(TestFile.indexHTML))
        let envelope = root.appendingPathComponent("\(SessionScratchLocation.uploadEnvelopePrefix)x.multipart")
        try Data(Constants.scratchContent.utf8).write(to: envelope)
        let staged = root.appendingPathComponent(SessionScratchLocation.deviceSaveStaging)
            .appendingPathComponent(TestID.name())
        try fileManager.createDirectory(at: staged, withIntermediateDirectories: true)
        try Data(Constants.scratchContent.utf8).write(to: staged.appendingPathComponent(TestFile.aText))

        SessionScratchStore.live(temporaryDirectory: root).purge(.everything)

        #expect(!fileManager.fileExists(atPath: staged.deletingLastPathComponent().path), "staged device saves go")

        #expect(!fileManager.fileExists(atPath: archive.deletingLastPathComponent().path))
        #expect(!fileManager.fileExists(atPath: uploads.path))
        #expect(!fileManager.fileExists(atPath: strayDownload.path))
        #expect(!fileManager.fileExists(atPath: html.deletingLastPathComponent().path))
        #expect(!fileManager.fileExists(atPath: envelope.path))
        #expect(fileManager.fileExists(atPath: unrelated.path))
    }

    @Test("A copy keeps the extension and leaves the original; a missing file copies to nothing; remove deletes")
    func copyAndRemove() throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory.appendingPathComponent(
            "scratch-copy-\(TestID.name())",
            isDirectory: true
        )
        defer { try? fileManager.removeItem(at: root) }
        try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
        let kept = root.appendingPathComponent(TestFile.photo)
        try Data(Constants.scratchContent.utf8).write(to: kept)
        let store = SessionScratchStore.live(temporaryDirectory: root)

        let copy = try #require(store.copy(kept))
        #expect(copy.pathExtension == kept.pathExtension)
        #expect(copy.deletingLastPathComponent().standardizedFileURL == root.standardizedFileURL)
        #expect(try String(contentsOf: copy, encoding: .utf8) == Constants.scratchContent)
        #expect(store.copy(root.appendingPathComponent(TestID.name())) == nil)

        store.remove(copy)
        #expect(!fileManager.fileExists(atPath: copy.path))
        #expect(fileManager.fileExists(atPath: kept.path))
    }

    @Test("A fresh sign in keeps uploads staging and downloads streaming, and clears the rest")
    func purgeKeepsPendingUploads() throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory.appendingPathComponent(
            "scratch-keep-\(TestID.name())",
            isDirectory: true
        )
        defer { try? fileManager.removeItem(at: root) }
        let uploads = root.appendingPathComponent(SessionScratchLocation.pendingUploads)
        try fileManager.createDirectory(at: uploads, withIntermediateDirectories: true)
        try Data("shared in".utf8).write(to: uploads.appendingPathComponent(TestFile.photo))

        let inFlight = root.appendingPathComponent("\(NetworkClient.downloadTemporaryFilePrefix)thumb")
        try Data("streaming".utf8).write(to: inFlight)
        let html = root.appendingPathComponent(SessionScratchLocation.htmlPreview)
        try fileManager.createDirectory(at: html, withIntermediateDirectories: true)

        let envelope = root.appendingPathComponent("\(SessionScratchLocation.uploadEnvelopePrefix)live.multipart")
        try Data("uploading".utf8).write(to: envelope)

        SessionScratchStore.live(temporaryDirectory: root).purge(.keepingActiveTransfers)

        #expect(fileManager.fileExists(atPath: envelope.path))

        #expect(fileManager.fileExists(atPath: uploads.appendingPathComponent(TestFile.photo).path))
        #expect(fileManager.fileExists(atPath: inFlight.path))
        #expect(!fileManager.fileExists(atPath: html.path))
    }

    @Test("Dropped file copies are purged on every kind of session boundary")
    func purgeRemovesDroppedFileCopies() throws {
        let fileManager = FileManager.default
        for scope in [SessionScratchStore.Scope.everything, .keepingActiveTransfers] {
            let root = fileManager.temporaryDirectory.appendingPathComponent(
                "scratch-drop-\(TestID.name())",
                isDirectory: true
            )
            defer { try? fileManager.removeItem(at: root) }
            let dropped = root.appendingPathComponent(SessionScratchLocation.droppedFiles)
                .appendingPathComponent(TestID.name())
            try fileManager.createDirectory(at: dropped, withIntermediateDirectories: true)
            try Data(Constants.scratchContent.utf8).write(to: dropped.appendingPathComponent(TestFile.aText))

            SessionScratchStore.live(temporaryDirectory: root).purge(scope)

            #expect(!fileManager.fileExists(atPath: dropped.deletingLastPathComponent().path))
        }
    }
}

private enum Constants {
    static let scratchContent = "secret"
}
