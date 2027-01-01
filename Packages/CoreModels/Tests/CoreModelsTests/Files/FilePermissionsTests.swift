@testable import CoreModels
import Foundation
import Testing
import TestUtils

struct FilePermissionsTests {
    @Test
    func decodesTheBackendShape() throws {
        let json = try CoreModelsFixture.filePermissionsBackendShape.data()

        let perms = try JSONDecoder().decode(FilePermissions.self, from: json)
        #expect(perms.mode == 33261)
        #expect(perms.owner == TestAccount.username)
        #expect(!perms.isDirectory)
    }

    @Test
    func permissionBitsMasksOffTheFileTypeBits() {
        // 33261 = 0o100755 (regular file, rwxr-xr-x)
        let perms = make(mode: 33261)
        #expect(perms.permissionBits == 0o755)
        #expect(perms.octalString == TestMode.standardDirectory)
    }

    @Test
    func octalStringZeroPadsToThreeDigits() {
        #expect(make(mode: 0o004).octalString == "004")
        #expect(make(mode: 0o000).octalString == "000")
        #expect(make(mode: 0o040).octalString == "040")
    }

    @Test
    func canReportsEachRightPerScope() {
        let perms = make(mode: 0o754) // rwx r-x r--
        #expect(perms.can(.owner, .read) && perms.can(.owner, .write) && perms.can(.owner, .execute))
        #expect(perms.can(.group, .read) && !perms.can(.group, .write) && perms.can(.group, .execute))
        #expect(perms.can(.others, .read) && !perms.can(.others, .write) && !perms.can(.others, .execute))
    }

    @Test
    func gridRoundTripsThroughOctalString() {
        let perms = make(mode: 0o640)
        let grid = perms.grid
        #expect(grid[.owner] == [.read, .write])
        #expect(grid[.group] == [.read])
        #expect(grid[.others] == [])
        #expect(FilePermissions.octalString(from: grid) == "640")
    }

    private func make(mode: Int) -> FilePermissions {
        FilePermissions(path: "x", mode: mode, owner: "u", group: "g", uid: 0, gid: 0, isDirectory: false)
    }

    @Test
    func anOctalModeParsesIntoItsGridAndBack() {
        let grid = FilePermissions.grid(fromOctal: "750")
        #expect(grid == [.owner: [.read, .write, .execute], .group: [.read, .execute], .others: []])
        #expect(grid.map(FilePermissions.octalString(from:)) == "750")
        #expect(grid.map(FilePermissions.symbolicString(from:)) == "rwxr-x---")
    }

    @Test(arguments: ["", "75", "7555", "758", "7a5", "-75"])
    func anInvalidOctalModeParsesToNothing(_ text: String) {
        #expect(FilePermissions.grid(fromOctal: text) == nil)
    }
}
