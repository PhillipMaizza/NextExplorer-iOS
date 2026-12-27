import CoreModels
@testable import FilesSettings
import FilesSupport
import Foundation
import Testing
import TestUtils

struct UploadStagingClientTests {
    @Test
    func discardDeletesStagedFilesAndIgnoresMissingOnes() async throws {
        let directory = UploadStagingLocation.directory
        let present = directory.appendingPathComponent("\(TestID.name())-present.txt")
        let missing = directory.appendingPathComponent("\(TestID.name())-missing.txt")
        try Data("x".utf8).write(to: present)

        await UploadStagingClient.liveValue.discard([present, missing])

        #expect(FileManager.default.fileExists(atPath: present.path) == false)
    }

    @Test
    func sweepStaleDeletesOldStagedFilesButKeepsRecentOnes() throws {
        let directory = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: directory) }
        let old = directory.appendingPathComponent(SampleName.notesText)
        let fresh = directory.appendingPathComponent(SampleName.reportPDF)
        try Data("x".utf8).write(to: old)
        try Data("x".utf8).write(to: fresh)
        try FileManager.default.setAttributes(
            [.modificationDate: MockDate.date.addingTimeInterval(-1)],
            ofItemAtPath: old.path
        )
        try FileManager.default.setAttributes(
            [.modificationDate: MockDate.date.addingTimeInterval(1)],
            ofItemAtPath: fresh.path
        )

        UploadStagingLocation.sweepStale(in: [directory], olderThan: MockDate.date)

        #expect(FileManager.default.fileExists(atPath: old.path) == false)
        #expect(FileManager.default.fileExists(atPath: fresh.path) == true)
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
