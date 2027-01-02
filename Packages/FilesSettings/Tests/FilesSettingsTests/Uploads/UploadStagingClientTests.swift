import CoreModels
@testable import FilesSettings
import FilesSupport
import Foundation
import Testing
import TestUtils

struct UploadStagingClientTests {
    @Test("A picked video or photo is staged as a file with its own type and bytes", arguments: ["mov", "png"])
    func pickedMediaIsStagedAsAFile(ext: String) async throws {
        let source = FileManager.default.temporaryDirectory.appendingPathComponent("\(TestID.name()).\(ext)")
        let bytes = Data("x".utf8)
        try bytes.write(to: source)
        defer { source.removeQuietly() }
        let provider = try #require(NSItemProvider(contentsOf: source))

        let media = try await withCheckedThrowingContinuation { continuation in
            _ = provider.loadTransferable(type: PickedMedia.self) { continuation.resume(with: $0) }
        }
        defer { media.fileURL.removeQuietly() }

        #expect(media.fileURL.deletingLastPathComponent().path == UploadStagingLocation.directory.path)
        #expect(media.fileURL.pathExtension == ext)
        #expect(try Data(contentsOf: media.fileURL) == bytes)
    }

    @Test
    func discardDeletesStagedFilesAndIgnoresMissingOnes() async throws {
        let directory = UploadStagingLocation.directory
        let present = directory.appendingPathComponent("\(TestID.name())-present.txt")
        let missing = directory.appendingPathComponent("\(TestID.name())-missing.txt")
        try Data("x".utf8).write(to: present)

        await UploadStagingClient.liveValue.discard([present, missing])

        #expect(FileManager.default.fileExists(atPath: present.path) == false)
    }

    @Test("An old document staged for upload survives the sweep until it was staged before the cutoff", arguments: [
        (Date.distantPast, true),
        (Date.distantFuture, false),
    ])
    func sweepGoesByWhenAFileWasStaged(cutoff: Date, isKept: Bool) throws {
        let directory = try temporaryFolder()
        let staging = try temporaryFolder()
        defer {
            try? FileManager.default.removeItem(at: directory)
            try? FileManager.default.removeItem(at: staging)
        }
        let document = directory.appendingPathComponent(SampleName.reportPDF)
        try Data("x".utf8).write(to: document)
        try FileManager.default.setAttributes([.modificationDate: MockDate.date], ofItemAtPath: document.path)
        let staged = try #require(UploadStagingLocation.stage(document, into: staging).first)

        UploadStagingLocation.sweepStale(in: [staging], olderThan: cutoff)

        #expect(FileManager.default.fileExists(atPath: staged.fileURL.path) == isKept)
    }

    @Test("A document from last month queued in this run is still there after the app comes back")
    func liveSweepKeepsWhatThisRunStaged() async throws {
        let directory = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: directory) }
        let document = directory.appendingPathComponent(SampleName.reportPDF)
        try Data("x".utf8).write(to: document)
        try FileManager.default.setAttributes([.modificationDate: MockDate.date], ofItemAtPath: document.path)
        var staged: [PickedFile] = []
        for await file in UploadStagingClient.liveValue.stageDocuments([document]) {
            staged.append(file)
        }

        await UploadStagingClient.liveValue.sweepStale()

        #expect(staged.map { FileManager.default.fileExists(atPath: $0.fileURL.path) } == [true])
        await UploadStagingClient.liveValue.discard(staged.map(\.fileURL))
    }

    @Test
    func stageCameraCaptureWrapsAnAlreadyWrittenFileWithItsSize() async throws {
        let directory = UploadStagingLocation.directory
        let url = directory.appendingPathComponent("\(TestID.name())-Photo.jpg")
        try Data(count: 128).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        let picked = await UploadStagingClient.liveValue.stageCameraCapture(url)

        #expect(picked?.fileName == url.lastPathComponent)
        #expect(picked?.size == 128)
    }

    private func recording(_ contents: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(TestID.name())-\(TestFile.cameraClip)")
        try Data(contents.utf8).write(to: url)
        return url
    }

    @Test("A recording handed over twice stays staged")
    func aRecordingHandedOverTwiceStaysStaged() throws {
        let movie = try recording(TestValue.mine)

        let staged = try #require(UploadStagingLocation.stageRecording(movie, at: MockDate.date))
        defer { try? FileManager.default.removeItem(at: staged) }
        let again = UploadStagingLocation.stageRecording(movie, at: MockDate.date)

        #expect(again == nil)
        #expect(try Data(contentsOf: staged) == Data(TestValue.mine.utf8))
    }

    @Test("Two recordings that end in the same second are both staged")
    func recordingsOfTheSameSecondAreBothStaged() throws {
        let date = MockDate.date.addingTimeInterval(1)
        let first = try #require(try UploadStagingLocation.stageRecording(recording(TestValue.mine), at: date))
        let second = try #require(try UploadStagingLocation.stageRecording(recording(TestValue.hello), at: date))
        defer {
            try? FileManager.default.removeItem(at: first)
            try? FileManager.default.removeItem(at: second)
        }

        #expect(try Data(contentsOf: first) == Data(TestValue.mine.utf8))
        #expect(try Data(contentsOf: second) == Data(TestValue.hello.utf8))
    }

    @Test
    func filesKeepTheOrderTheyWerePickedInWhateverFinishesFirst() {
        func file(_ name: String) -> PickedFile {
            PickedFile(fileURL: URL(filePath: "/\(name)"), fileName: name, size: 1)
        }
        var order = PickOrder()

        #expect(order.ready(after: [file("c1"), file("c2")], at: 2).isEmpty)
        #expect(order.ready(after: [file("a")], at: 0).map(\.fileName) == ["a"])
        #expect(order.ready(after: [], at: 1).map(\.fileName) == ["c1", "c2"])
        #expect(order.ready(after: [file("d")], at: 3).map(\.fileName) == ["d"])
    }
}
