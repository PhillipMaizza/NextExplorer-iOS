@testable import CoreModels
import Foundation
import Testing
import TestUtils

@Suite("FileCategory")
struct FileCategoryTests {
    @Test("a directory buckets as folder regardless of its kind or name", arguments: [
        FileItem.directoryKind,
        TestKind.photo,
    ])
    func directoryIsFolder(kind: String) {
        #expect(FileCategory.of(kind: kind, isDirectory: true) == .folder)
    }

    @Test("a file buckets by its kind, whatever the case", arguments: [
        (TestKind.photo, FileCategory.image),
        (TestKind.png.uppercased(), .image),
        (TestKind.heic, .image),
        (TestKind.dng, .image),
        (TestKind.video, .video),
        (TestKind.mkv.uppercased(), .video),
        (TestKind.mp3, .audio),
        (TestKind.flac, .audio),
        (TestKind.archive, .archive),
        (TestKind.sevenZip, .archive),
        (TestKind.pdf, .document),
        (TestKind.word, .document),
        (TestKind.text, .document),
        (TestKind.swift, .document),
        (TestKind.json.uppercased(), .document),
        (TestKind.exe, .other),
        (TestKind.dylib, .other),
        ("", .other),
        (TestKind.unrecognized, .other),
    ])
    func fileKinds(kind: String, category: FileCategory) {
        #expect(FileCategory.of(kind: kind, isDirectory: false) == category)
    }

    @Test(
        "Every file the text editor opens counts as a document",
        arguments: EditableTextFiles.defaultExtensions.sorted()
    )
    func editableTextIsADocument(kind: String) {
        #expect(FileCategory.of(kind: kind, isDirectory: false) == .document)
    }
}
