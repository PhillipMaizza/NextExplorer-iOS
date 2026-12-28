import CoreModels
@testable import FilesSettings
import Foundation
import Testing
import TestUtils

struct UploadStagingFolderTests {
    private func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    @Test
    func aDroppedFolderExpandsIntoItsFilesWithRelativeNames() throws {
        let source = try temporaryFolder().appendingPathComponent(TestFolder.trip, isDirectory: true)
        try write("a", to: source.appendingPathComponent(TestFile.aText))
        try write("b", to: source.appendingPathComponent("Day 1/b.txt"))
        try write("hidden", to: source.appendingPathComponent(".DS_Store"))
        let staging = try temporaryFolder()

        let files = UploadStagingLocation.stage(source, into: staging)

        #expect(Set(files.map(\.fileName)) == ["Trip/a.txt", "Trip/Day 1/b.txt"])
        for file in files {
            #expect(file.fileURL.deletingLastPathComponent().standardizedFileURL == staging.standardizedFileURL)
            #expect(file.size == 1)
        }
    }

    @Test
    func aSingleFileKeepsItsPlainName() throws {
        let folder = try temporaryFolder()
        let file = folder.appendingPathComponent(SampleName.reportPDF)
        try write("pdf", to: file)

        let files = try UploadStagingLocation.stage(file, into: temporaryFolder())

        #expect(files.map(\.fileName) == [SampleName.reportPDF])
    }

    @Test("The staged copy is named by the app, so even the longest name fits and only its extension stays")
    func theStagedCopyDoesNotCarryTheName() throws {
        let name = String(repeating: "n", count: 250) + "." + TestKind.pdf
        let file = try temporaryFolder().appendingPathComponent(name)
        try write("pdf", to: file)

        let staged = try #require(try UploadStagingLocation.stage(file, into: temporaryFolder()).first)

        #expect(staged.fileName == name)
        #expect(staged.fileURL.pathExtension == TestKind.pdf)
        #expect(UUID(uuidString: staged.fileURL.deletingPathExtension().lastPathComponent) != nil)
    }
}
