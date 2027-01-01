import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseOfficeAvailabilityTests {
    private enum Constants {
        static let webDefaults = ["docx", "doc", "odt", "rtf", "xlsx", "xls", "ods", "csv", "pptx", "ppt", "odp"]
        static let editorKinds = ["docx", "DOCX", "doc", "odt", "rtf", "xlsx", "xls", "ods", "pptx", "ppt", "odp"]
        static let viewerKinds = ["csv", "pdf", "txt", "jpg", "zip"]
        static let spreadsheet = "xlsx"
        static let baseName = "quarterly"
    }

    private let serverURL = BrowseTestSupport.serverURL

    private func item(_ kind: String) -> FileItem {
        FileItem(
            name: "\(Constants.baseName).\(kind)",
            path: TestFolder.docs,
            dateModified: MockDate.date,
            size: 1,
            kind: kind
        )
    }

    private func state(officeExtensions: [String], opensInEditor: Bool) -> BrowseFeature.State {
        var state = BrowseFixtures.state()
        state.officeExtensions = officeExtensions
        state.$shouldOpenOfficeInEditor.withLock { $0 = opensInEditor }
        return state
    }

    @Test(
        "With the web's default types, every office kind the app knows opens in the editor",
        arguments: Constants.editorKinds
    )
    func defaultsOpenEveryOfficeKind(kind: String) {
        #expect(state(officeExtensions: Constants.webDefaults, opensInEditor: true).canOpenInOfficeEditor(item(kind)))
    }

    @Test("Files the app shows itself never go to the editor, listed or not", arguments: Constants.viewerKinds)
    func viewerKindsStayInTheApp(kind: String) {
        #expect(!state(officeExtensions: Constants.webDefaults, opensInEditor: true).canOpenInOfficeEditor(item(kind)))
    }

    @Test(
        "No office kind opens in the editor when the switch is off or the server lists nothing",
        arguments: Constants.editorKinds,
        [
            (officeExtensions: Constants.webDefaults, opensInEditor: false),
            (officeExtensions: [String](), opensInEditor: true),
        ]
    )
    func noEditorWhenOffOrUnlisted(kind: String, setup: (officeExtensions: [String], opensInEditor: Bool)) {
        let state = state(officeExtensions: setup.officeExtensions, opensInEditor: setup.opensInEditor)
        #expect(!state.canOpenInOfficeEditor(item(kind)))
    }

    @Test("A type the server leaves out stays in the preview, even an office one")
    func unlistedTypeStaysInThePreview() {
        let state = state(officeExtensions: [TestKind.word], opensInEditor: true)
        #expect(state.canOpenInOfficeEditor(item(TestKind.word)))
        #expect(!state.canOpenInOfficeEditor(item(Constants.spreadsheet)))
    }

    @Test(
        "The root's answer reaches folders opened later and Favorites or Offline previews, and a newer answer replaces it",
        arguments: [
            (first: [TestKind.word], second: Constants.webDefaults),
            (first: Constants.webDefaults, second: [String]()),
        ]
    )
    func answerIsRememberedForLaterScreens(first: [String], second: [String]) async {
        let cache = JSONCacheStore.inMemory()
        let store = TestStore(initialState: withDependencies {
            $0.jsonCacheStore = cache
        } operation: {
            BrowseFixtures.state()
        }) {
            BrowseFeature()
        } withDependencies: {
            $0.jsonCacheStore = cache
        }

        for answer in [first, second] {
            await store.send(.serverFeaturesResponse(ServerFeatures(officeExtensions: answer))) {
                $0.officeExtensions = answer
            }
            await store.receive(\.delegate.serverFeaturesLoaded)
            await store.receive(\.folderSizes.modeAdopted)
            await store.finish()
        }

        let later = withDependencies {
            $0.jsonCacheStore = cache
        } operation: {
            (
                folder: BrowseFixtures.state(TestFolder.files, title: TestFolder.files),
                host: BrowseFeature.State.previewHost(
                    for: item(TestKind.word),
                    serverURL: serverURL,
                    folderTitle: TestFolder.docs
                )
            )
        }
        #expect(later.folder.officeExtensions == second)
        #expect(later.host.officeExtensions == second)
        #expect(later.host.canOpenInOfficeEditor(item(TestKind.word)) == !second.isEmpty)
    }
}
