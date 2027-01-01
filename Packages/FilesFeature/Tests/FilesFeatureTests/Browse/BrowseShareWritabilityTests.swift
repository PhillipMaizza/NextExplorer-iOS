import CoreModels
@testable import FilesFeature
import FilesSupportTestSupport
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseShareWritabilityTests {
    @Test(arguments: [
        (true, nil as String?, true),
        (true, "access", false),
        (false, nil, false),
    ])
    func aLinkMayEditOnlyWhatTheServerLetsBeWritten(folderCanWrite: Bool, readOnly: String?, isWritable: Bool) {
        var state = BrowseFeature.State(
            serverURL: TestHost.serverURL,
            directoryPath: TestFolder.docs,
            title: TestFolder.docs
        )
        state.access = folderCanWrite ? BrowseTestSupport.fullAccess : BrowseTestSupport.readOnlyAccess
        let item = FileItem(
            name: TestFolder.archive,
            path: TestFolder.docs,
            dateModified: MockDate.date,
            size: 0,
            kind: FileItem.directoryKind,
            readOnly: readOnly
        )
        #expect(state.isWritable(item) == isWritable)
    }
}
