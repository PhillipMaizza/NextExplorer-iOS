import DesignSystem
@testable import FilesSupport
import NXTSwiftUI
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

    @Test(
        "a kind too dark to read takes a palette colour, Java archives the archive colour, no extension stays neutral",
        arguments: [
            (TestKind.exe, Color(hex: 0x6366F1)),
            ("jar", Color(hex: 0xF59E0B)),
            ("", Color.secondaryDS),
        ]
    )
    func colour(kind: String, expected: Color) {
        #expect(FileTypeIcon.color(forKind: kind) == expected)
    }
}
