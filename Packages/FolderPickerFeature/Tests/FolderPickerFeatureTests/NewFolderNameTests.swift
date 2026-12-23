import CoreModels
@testable import FolderPickerFeature
import Testing

struct NewFolderNameTests {
    @Test("A name shows a problem only when it can never be a folder name, and Create follows", arguments: [
        ("", false, false),
        ("   ", false, false),
        ("Reports", true, false),
        ("  Reports  ", true, false),
        (".", false, true),
        ("..", false, true),
        ("a/b", false, true),
        ("a\\b", false, true),
        ("\t\n", false, false),
        ("\u{0}", false, true),
        (".env", true, false),
        ("Été 2024", true, false),
        ("reports 📁", true, false),
        (".nextexplorer", false, true),
    ])
    func theNameRuleDecidesTheProblemAndCreate(name: String, canCreate: Bool, hasProblem: Bool) {
        var state = NewFolderFeature.State()
        state.name = name

        #expect((state.problem != nil) == hasProblem)
        #expect(state.canCreate == canCreate)
    }

    @Test("Create stays disabled while the folder is being created")
    func createIsDisabledWhileLoading() {
        var state = NewFolderFeature.State()
        state.name = "Reports"
        state.phase = .loading

        #expect(!state.canCreate)
    }
}
