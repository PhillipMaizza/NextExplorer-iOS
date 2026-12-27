import CoreModels
import FilesSupportTestSupport
import TestUtils
#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import FilesClient
    @testable import FilesFeature
    @testable import FilesTransfers
    import Foundation
    import Localization
    import NetworkClient
    import Testing

    @MainActor
    @Suite(.isolatedDependencies)
    struct MacDownloadTests {
        let serverURL = BrowseTestSupport.serverURL
        let access = BrowseTestSupport.fullAccess

        func screen(_ path: String, title: String) -> BrowseFeature.State {
            var state = BrowseFeature.State(serverURL: serverURL, directoryPath: path, title: title)
            state.access = access
            return state
        }

        @Test("Cancelling the save panel queues nothing")
        func cancellingTheSavePanelQueuesNothing() async {
            let item = FileItem(
                name: SampleName.reportPDF,
                path: TestFolder.docs,
                dateModified: MockDate.date,
                size: 10,
                kind: TestKind.pdf
            )
            let suggested = LockIsolated<[String]>([])
            let store = TestStore(initialState: screen(TestFolder.docs, title: TestFolder.docs)) {
                BrowseFeature()
            } withDependencies: {
                $0.saveLocationPicker.chooseFile = { name in
                    suggested.withValue { $0.append(name) }
                    return nil
                }
            }

            await store.send(.downloadButtonTapped(item))
            await store.finish()

            #expect(suggested.value == [SampleName.reportPDF])
        }

        @Test("A chosen place goes to the download queue without blocking file actions")
        func aChosenPlaceGoesToTheDownloadQueueWithoutBlockingFileActions() async throws {
            let item = FileItem(
                name: SampleName.reportPDF,
                path: TestFolder.docs,
                dateModified: MockDate.date,
                size: 10,
                kind: TestKind.pdf
            )
            let target = try temporaryFolder().appendingPathComponent("Saved report.pdf")
            let store = TestStore(initialState: screen(TestFolder.docs, title: TestFolder.docs)) {
                BrowseFeature()
            } withDependencies: {
                $0.saveLocationPicker.chooseFile = { _ in target }
            }

            await store.send(.downloadButtonTapped(item))
            await store.receive(.delegate(.tab(.saveRequested([DownloadSaveRequest(
                item: item,
                target: .replacing(target)
            )]))))
        }

        @Test("Several items go into the picked folder")
        func severalItemsGoIntoThePickedFolder() async throws {
            let first = FileItem(
                name: TestFile.aText,
                path: TestFolder.docs,
                dateModified: MockDate.date,
                size: 1,
                kind: TestKind.text
            )
            let second = FileItem(
                name: TestFile.bText,
                path: TestFolder.docs,
                dateModified: MockDate.date,
                size: 1,
                kind: TestKind.text
            )
            let folder = try temporaryFolder()
            var state = screen(TestFolder.docs, title: TestFolder.docs)
            state.items = [first, second]
            state.isSelecting = true
            state.selectedItemIDs = [first.id, second.id]
            let store = TestStore(initialState: state) {
                BrowseFeature()
            } withDependencies: {
                $0.saveLocationPicker.chooseFolder = { folder }
            }

            await store.send(.bulkDownloadButtonTapped) {
                $0.isSelecting = false
                $0.selectedItemIDs = []
            }
            await store.receive(.delegate(.tab(.saveRequested([
                DownloadSaveRequest(item: first, target: .into(folder)),
                DownloadSaveRequest(item: second, target: .into(folder)),
            ]))))
        }
    }

#endif
