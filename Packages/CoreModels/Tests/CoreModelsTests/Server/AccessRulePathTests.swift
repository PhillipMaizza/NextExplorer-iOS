@testable import CoreModels
import Testing
import TestUtils

struct AccessRulePathTests {
    @Test(arguments: [
        (TestPath.filesPhotos, TestPath.filesPhotos),
        ("/Files/Photos", TestPath.filesPhotos),
        ("/../Files/zz", "Files/zz"),
        ("Files//a/./b/", "Files/a/b/"),
        ("Files\\a", "Files/a"),
        ("./", "./"),
        ("Files/ zz ", "Files/ zz "),
        ("/", ""),
        (".", ""),
        ("//", ""),
    ] as [(String, String?)])
    func normalizesLikeTheServer(raw: String, expected: String?) {
        #expect(AccessRule.normalizedRelativePath(raw) == expected)
    }

    @Test(arguments: ["..", TestPath.parentEscape, "a/../..", "a/../../b"])
    func refusesATraversal(raw: String) {
        #expect(AccessRule.normalizedRelativePath(raw) == nil)
    }

    @Test(arguments: [
        (TestPath.filesPhotos, true),
        (" zz ", true),
        ("./", true),
        ("/", false),
        ("..", false),
        ("   ", false),
    ])
    func acceptsWhatTheServerSaves(path: String, isAccepted: Bool) {
        #expect(AccessRule(id: "a", path: path, isRecursive: true, permission: .readOnly).isPathAccepted == isAccepted)
    }
}
