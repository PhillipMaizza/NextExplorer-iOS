import Foundation
import NXTFoundation
import Testing

struct FileManagerMoveWithoutReplacingTests {
    @Test("Files that land on the same name at the same moment all keep their content")
    func simultaneousMovesNeverReplaceEachOther() async throws {
        let folder = try FileManager.default.url(
            for: .itemReplacementDirectory, in: .userDomainMask,
            appropriateFor: FileManager.default.temporaryDirectory, create: true
        )
        defer { folder.removeQuietly() }
        let landing = folder.appendingPathComponent("landing")
        try FileManager.default.createDirectory(at: landing, withIntermediateDirectories: true)
        let contents = Set((0 ..< Constants.moves).map(String.init))
        for content in contents {
            try Data(content.utf8).write(to: folder.appendingPathComponent(content))
        }

        try await withThrowingTaskGroup(of: Void.self) { group in
            for content in contents {
                group.addTask {
                    _ = try FileManager.default.placeAtFreeName {
                        Self.freeName(in: landing)
                    } place: {
                        try FileManager.default.moveItemWithoutReplacing(
                            at: folder.appendingPathComponent(content), to: $0
                        )
                    }
                }
            }
            try await group.waitForAll()
        }

        let landed = try FileManager.default.contentsOfDirectory(at: landing, includingPropertiesForKeys: nil)
        #expect(try Set(landed.map { try String(contentsOf: $0, encoding: .utf8) }) == contents)
    }

    private static func freeName(in folder: URL) -> URL {
        var index = 0
        while FileManager.default.fileExists(atPath: folder.appendingPathComponent("\(index)").path) {
            index += 1
        }
        return folder.appendingPathComponent("\(index)")
    }
}

private enum Constants {
    static let moves = 200
}
