import CoreModels
import FilesSupportTestSupport
#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesClient
    @testable import FilesFeature
    import Foundation
    import Testing
    import TestUtils

    @Suite(.isolatedDependencies)
    @MainActor
    struct BrowseTabInspectorCarryTests {
        private let serverURL = BrowseTestSupport.serverURL
        private let photos = BrowseFixtures.folder(SampleName.photos)

        private nonisolated func metadata(of item: FileItem) -> FileMetadata {
            FileMetadata(
                path: item.id,
                name: item.name,
                kind: item.kind,
                size: item.size,
                dateModified: MockDate.date,
                dateCreated: MockDate.date
            )
        }

        private func store(
            _ state: BrowseTabFeature.State,
            metadataGate: AsyncGate,
            usageGate: AsyncGate,
            clock: TestClock<Duration> = TestClock()
        ) -> TestStoreOf<BrowseTabFeature> {
            let photosMetadata = metadata(of: photos)
            return TestStore(initialState: state) {
                BrowseTabFeature()
            } withDependencies: {
                $0.date = .constant(MockDate.date)
                $0.continuousClock = clock
                $0.filesClient.fetchMetadata = { _, _ in
                    try await metadataGate.wait()
                    return photosMetadata
                }
                $0.filesClient.fetchUsage = { _, _ in
                    try await usageGate.wait()
                    return StorageUsage()
                }
            }
        }

        @Test("Opening a folder with the inspector open shows that folder on the new screen")
        func openingAFolderCarriesTheInspector() async {
            var state = BrowseTabFeature.State(serverURL: serverURL)
            state.root.items = [photos]
            state.root.inspector.infoItem = photos
            state.root.inspector.infoPhase = .loaded
            let metadataGate = AsyncGate()
            let usageGate = AsyncGate()
            let store = store(state, metadataGate: metadataGate, usageGate: usageGate)

            await store.send(.root(.delegate(.openFolder(photos)))) {
                $0.path.append(BrowseNavigation.screen(for: photos, serverURL: serverURL, openedFrom: $0.root))
                $0.inspectorLeftOpenPaths = [""]
            }
            await store.receive(\.path[id: 0].inspector.infoButtonTapped) {
                $0.path[id: 0]?.inspector.infoItem = photos
                $0.path[id: 0]?.inspector.infoPhase = .loading
            }
            await store.receive(\.root.inspector.infoDismissed) {
                $0.root.inspector.infoItem = nil
                $0.root.inspector.infoPhase = .idle
            }
            await store.receive(\.path[id: 0].inspector.delegate.tapped)
            metadataGate.open()
            await store.receive(\.path[id: 0].inspector.infoMetadataResponse.success) {
                $0.path[id: 0]?.inspector.infoPhase = .loaded
                $0.path[id: 0]?.inspector.infoMetadata = metadata(of: photos)
            }
            usageGate.open()
            await store.receive(\.path[id: 0].inspector.infoUsageResponse.success)
        }

        @Test("Going back to a folder the inspector followed from selects and shows the folder just left")
        func goingBackCarriesTheInspector() async {
            var state = BrowseTabFeature.State(serverURL: serverURL)
            state.root.items = [photos]
            state.inspectorLeftOpenPaths = [""]
            var pushed = BrowseNavigation.screen(for: photos, serverURL: serverURL)
            pushed.inspector.infoItem = photos
            pushed.inspector.infoPhase = .loaded
            state.path.append(pushed)
            let metadataGate = AsyncGate()
            let usageGate = AsyncGate()
            let store = store(state, metadataGate: metadataGate, usageGate: usageGate)

            await store.send(.goBack) {
                $0.forwardStack = [pushed]
                $0.path.removeAll()
                $0.inspectorLeftOpenPaths = []
            }
            await store.receive(\.root.tableSelectionChanged) {
                $0.root.selectedItemIDs = [photos.id]
            }
            await store.receive(\.root.inspector.infoButtonTapped) {
                $0.root.inspector.infoItem = photos
                $0.root.inspector.infoPhase = .loading
            }
            await store.receive(\.root.inspector.delegate.tapped)
            metadataGate.open()
            await store.receive(\.root.inspector.infoMetadataResponse.success) {
                $0.root.inspector.infoPhase = .loaded
                $0.root.inspector.infoMetadata = metadata(of: photos)
            }
            usageGate.open()
            await store.receive(\.root.inspector.infoUsageResponse.success)
        }

        @Test("Going back to a folder that had no inspector closes it first, then goes back")
        func goingBackClosesTheInspectorFirst() async {
            var state = BrowseTabFeature.State(serverURL: serverURL)
            state.root.items = [photos]
            var pushed = BrowseNavigation.screen(for: photos, serverURL: serverURL)
            pushed.inspector.infoItem = photos
            pushed.inspector.infoPhase = .loaded
            state.path.append(pushed)
            let clock = TestClock()
            let store = store(state, metadataGate: AsyncGate(), usageGate: AsyncGate(), clock: clock)
            var closed = pushed
            closed.inspector.infoItem = nil
            closed.inspector.infoPhase = .idle

            await store.send(.goBack)
            await store.receive(\.path[id: 0].inspector.infoDismissed) {
                $0.path[id: 0] = closed
            }
            await clock.advance(by: .seconds(DSMotion.quickFadeDuration))
            await store.receive(\.inspectorClosedForBack) {
                $0.forwardStack = [closed]
                $0.path.removeAll()
            }
        }

        @Test("A folder opened during the inspector fade stays open")
        func aFolderOpenedDuringTheFadeStaysOpen() async {
            var state = BrowseTabFeature.State(serverURL: serverURL)
            state.root.items = [photos]
            var pushed = BrowseNavigation.screen(for: photos, serverURL: serverURL)
            pushed.inspector.infoItem = photos
            pushed.inspector.infoPhase = .loaded
            state.path.append(pushed)
            let clock = TestClock()
            let store = store(state, metadataGate: AsyncGate(), usageGate: AsyncGate(), clock: clock)
            let inbox = BrowseFixtures.folder(TestFolder.inbox, in: photos.id)

            await store.send(.goBack)
            await store.receive(\.path[id: 0].inspector.infoDismissed) {
                $0.path[id: 0]?.inspector.infoItem = nil
                $0.path[id: 0]?.inspector.infoPhase = .idle
            }
            await store.send(.path(.element(id: 0, action: .delegate(.openFolder(inbox))))) {
                $0.path.append(BrowseNavigation.screen(for: inbox, serverURL: serverURL, openedFrom: $0.path[id: 0]))
            }
            await clock.advance(by: .seconds(DSMotion.quickFadeDuration))
            await store.receive(\.inspectorClosedForBack)
            #expect(store.state.path.last?.directoryPath == inbox.id)
        }

        @Test("Going back with the selection inspector open closes it first, then goes back")
        func goingBackClosesTheSelectionInspectorFirst() async {
            var state = BrowseTabFeature.State(serverURL: serverURL)
            state.root.items = [photos]
            var pushed = BrowseNavigation.screen(for: photos, serverURL: serverURL)
            pushed.inspector.infoSource = .selection
            state.path.append(pushed)
            let clock = TestClock()
            let store = store(state, metadataGate: AsyncGate(), usageGate: AsyncGate(), clock: clock)
            var closed = pushed
            closed.inspector.infoSource = .browse

            await store.send(.goBack)
            await store.receive(\.path[id: 0].inspector.infoDismissed) {
                $0.path[id: 0] = closed
            }
            await clock.advance(by: .seconds(DSMotion.quickFadeDuration))
            await store.receive(\.inspectorClosedForBack) {
                $0.forwardStack = [closed]
                $0.path.removeAll()
            }
        }
    }
#endif
