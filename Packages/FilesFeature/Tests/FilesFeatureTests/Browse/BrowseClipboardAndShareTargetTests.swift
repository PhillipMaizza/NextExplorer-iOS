import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import FilesSupportTestSupport
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseClipboardAndShareTargetTests {
    private let item = BrowseFixtures.file(TestFile.aText, in: SampleName.documents)

    @Test("Clearing the clipboard empties what a copy or cut staged")
    func clearingTheClipboardEmptiesIt() async {
        let store = BrowseFixtures.store(BrowseFixtures.loadedState(SampleName.documents, items: [item]))
        await store.send(.copyButtonTapped(item)) { state in
            state.$clipboard.withLock { $0 = FileClipboard(items: [item], operation: .copy) }
            state.clipboardStagedMessage = L10n.Browse.clipboardCopiedOne(TestFile.aText)
            #if os(iOS)
                state.toast.raise(.clipboardStaged(L10n.Browse.clipboardCopiedOne(TestFile.aText), isInPreview: false))
            #endif
        }

        await store.send(.clipboardCleared) { $0.$clipboard.withLock { $0 = nil } }
    }

    @Test("Choosing and then dropping a share target keeps the sheet's item in the state")
    func theShareTargetFollowsTheChoice() async {
        let store = BrowseFixtures.store(BrowseFixtures.loadedState(SampleName.documents, items: [item]))

        await store.send(.shareTargetChanged(item)) { $0.shareTarget = item }
        await store.send(.shareTargetChanged(nil)) { $0.shareTarget = nil }
    }

    @Test("Closing the rename sheet from its binding clears the item, a non-nil value keeps it")
    func theRenameSheetBindingOnlyClosesIt() async {
        var state = BrowseFixtures.loadedState(SampleName.documents, items: [item])
        state.renameSheetItem = item
        let store = BrowseFixtures.store(state)

        await store.send(.renameSheetChanged(item))
        await store.send(.renameSheetChanged(nil)) { $0.renameSheetItem = nil }
    }
}
