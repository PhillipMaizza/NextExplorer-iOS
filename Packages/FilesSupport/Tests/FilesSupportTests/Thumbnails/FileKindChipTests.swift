import DesignSystem
@testable import FilesSupport
import SwiftUI
import Testing
import TestUtils

@MainActor
struct FileKindChipTests {
    @Test("an extension always picks the same colour, whatever its case", arguments: [
        (TestKind.exe, 4), (TestKind.exe.uppercased(), 4), ("bin", 1),
    ])
    func paletteIndex(kind: String, expected: Int) {
        #expect(FileTypeIcon.paletteIndex(forKind: kind) == expected)
    }

    @Test("a kind too dark to read takes another colour, Java archives the archive colour, no extension stays neutral")
    func colour() throws {
        let tooDark = try #require(FileTypeIcon.tint(forKind: TestKind.exe))
        let readable = FileTypeIcon.color(forKind: TestKind.exe)
        #expect(readable != tooDark)
        #expect(readable != Color.secondaryDS)
        #expect(FileTypeIcon.color(forKind: "jar") == FileTypeIcon.tint(forKind: TestKind.archive))
        #expect(FileTypeIcon.color(forKind: "") == Color.secondaryDS)
    }
}
