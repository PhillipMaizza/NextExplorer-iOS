import CoreModels
import FilesSupportTestSupport
#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import FilesClient
    @testable import FilesFeature
    import Foundation
    import Testing
    import TestUtils

    @MainActor
    @Suite(.isolatedDependencies)
    struct InspectorRenameTests {
        enum Inspected: CaseIterable {
            case nothing
            case renamedItem
            case otherItem
        }

        private let report = BrowseFixtures.file(SampleName.reportPDF, in: TestFolder.docs)
        private let notes = BrowseFixtures.file(SampleName.notesText, in: TestFolder.docs)

        private func renaming(while inspected: Inspected) -> BrowseFeature.State {
            var state = BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs, items: [report, notes])
            state.renameSheetItem = report
            switch inspected {
            case .nothing: break
            case .renamedItem: state.inspector.infoItem = report
            case .otherItem: state.inspector.infoItem = notes
            }
            return state
        }

        @Test(
            "Rename edits in the inspector only while it shows the renamed item",
            arguments: [
                (Inspected.nothing, RenameSurface.sheet),
                (.renamedItem, .inspector),
                (.otherItem, .sheet),
            ]
        )
        func renameEditsInTheInspectorOnlyWhileItShowsTheItem(inspected: Inspected, expected: RenameSurface) {
            #expect(renaming(while: inspected).renameSurface == expected)
        }

        @Test(
            "A failed rename in the inspector ends the edit; one from the sheet keeps it open",
            arguments: [Inspected.renamedItem, .nothing]
        )
        func aFailedInspectorRenameEndsTheEdit(inspected: Inspected) async {
            var state = renaming(while: inspected)
            state.isPerformingFileAction = true
            let store = TestStore(initialState: state) {
                BrowseFeature()
            }
            await store.send(.renameResponse(.failure(.offline))) {
                $0.isPerformingFileAction = false
                if inspected == .renamedItem {
                    $0.renameSheetItem = nil
                    $0.toast.raise(.warning(FilesClientError.offline.userMessage))
                }
                $0.fileActionErrorMessage = FilesClientError.offline.userMessage
            }
        }
    }
#endif
