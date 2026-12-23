import FilesSupport
import Foundation
import Testing
import TestUtils

/// `SafeDestination.within` is the guard that stops a crafted archive entry name or HTML
/// `src`/`href` value (both attacker influenced) from writing outside its sandbox folder.
struct SafeDestinationTests {
    private enum Constants {
        static let baseName = "SafeDestinationTests"
    }

    private let base = FileManager.default.temporaryDirectory
        .appendingPathComponent(Constants.baseName, isDirectory: true)

    @Test("a plain relative name resolves inside the base directory")
    func plainNameStaysInside() throws {
        let resolved = try #require(SafeDestination.within(base, "style.css"))
        #expect(resolved.path == base.standardizedFileURL.appendingPathComponent("style.css").path)
    }

    @Test("a nested relative path resolves inside the base directory")
    func nestedPathStaysInside() throws {
        let resolved = try #require(SafeDestination.within(base, "assets/js/app.js"))
        #expect(resolved.path.hasPrefix(base.standardizedFileURL.path + "/"))
    }

    @Test("a parent-directory traversal is rejected, also into a sibling sharing the base name", arguments: [
        "../escape.txt",
        "a/../../escape.txt",
        "../../../../etc/passwd",
        "../\(Constants.baseName)-evil/x.txt",
    ])
    func parentTraversalRejected(path: String) {
        #expect(SafeDestination.within(base, path) == nil)
    }

    @Test("a traversal that lands back inside after normalising is allowed")
    func traversalNettingBackInsideIsAllowed() throws {
        let resolved = try #require(SafeDestination.within(base, "a/b/../c.txt"))
        #expect(resolved.lastPathComponent == TestFile.cText)
        #expect(resolved.path.hasPrefix(base.standardizedFileURL.path + "/"))
    }

    @Test("the base directory itself is accepted, an empty component is not a traversal")
    func baseItselfIsAllowed() throws {
        let resolved = try #require(SafeDestination.within(base, ""))
        #expect(resolved.path == base.standardizedFileURL.path)
    }

    @Test("an absolute path never resolves outside the base directory")
    func absolutePathStaysInside() {
        let resolved = SafeDestination.within(base, "/etc/passwd")
        #expect(resolved == nil || resolved?.path.hasPrefix(base.standardizedFileURL.path + "/") == true)
    }
}
