@testable import FilesSupport
import Testing
import TestUtils

struct SidebarHelpTests {
    @Test("a row tooltip joins its title and shortcut with two spaces", arguments: [
        (String?.some("⌘1"), "Browse  ⌘1"),
        (nil, "Browse"),
    ])
    func rowTooltip(shortcut: String?, expected: String) {
        #expect(SidebarHelp.row(title: "Browse", shortcut: shortcut) == expected)
    }

    @Test("an account tooltip stacks the name over the server", arguments: [
        (String?.some(TestHost.server), "Frodo\n\(TestHost.server)"),
        (nil, "Frodo"),
    ])
    func accountTooltip(server: String?, expected: String) {
        #expect(SidebarHelp.account(displayName: "Frodo", server: server) == expected)
    }

    @Test("the file kind is the lowercased last extension", arguments: [
        ("Photo.JPG", TestKind.photo),
        ("archive.tar.gz", TestKind.gz),
        ("README", ""),
    ])
    func fileKind(name: String, expected: String) {
        #expect(name.fileKind == expected)
    }
}
