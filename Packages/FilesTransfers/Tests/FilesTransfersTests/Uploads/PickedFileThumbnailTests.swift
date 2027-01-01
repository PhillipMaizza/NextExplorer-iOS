import CoreModels
import FilesSupport
@testable import FilesTransfers
import Foundation
import SampleData
import Testing
import TestUtils

struct PickedFileThumbnailTests {
    private func file(_ name: String, size: Int64 = 1) -> PickedFile {
        PickedFile(fileURL: URL(fileURLWithPath: "/tmp/\(name)"), fileName: name, size: size)
    }

    @Test("A picked file is pictured like the same file in Browse", arguments: [
        ("photo.HEIC", LocalThumbnailKind.image),
        ("clip.MOV", .video),
        (SampleName.reportPDF, .document),
        (TestFile.letter, .document),
        ("emblem.svg", nil),
        ("firmware.bin", nil),
    ] as [(String, LocalThumbnailKind?)])
    func thumbnailKind(name: String, expected: LocalThumbnailKind?) {
        #expect(file(name).thumbnailKind == expected)
    }

    @Test func anEmptyDocumentKeepsItsIcon() {
        #expect(file(SampleName.reportPDF, size: 0).thumbnailKind == nil)
    }
}
