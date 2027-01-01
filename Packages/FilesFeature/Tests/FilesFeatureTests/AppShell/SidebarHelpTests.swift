@testable import FilesFeature
@testable import FilesSupport
import Testing
import TestUtils

struct SidebarHelpTests {
    @Test
    func aRowTooltipJoinsItsTitleAndShortcutWithTwoSpaces() {
        #expect(SidebarHelp.row(title: "Browse", shortcut: "⌘1") == "Browse  ⌘1")
        #expect(SidebarHelp.row(title: "Browse", shortcut: nil) == "Browse")
    }

    @Test
    func anAccountTooltipStacksTheNameOverTheServer() {
        #expect(SidebarHelp.account(displayName: "Frodo", server: TestHost.server) == "Frodo\n\(TestHost.server)")
        #expect(SidebarHelp.account(displayName: "Frodo", server: nil) == "Frodo")
    }

    @Test
    func theFileKindIsTheLowercasedExtension() {
        #expect("Photo.JPG".fileKind == "jpg")
        #expect("archive.tar.gz".fileKind == "gz")
        #expect("README".fileKind.isEmpty)
    }
}
