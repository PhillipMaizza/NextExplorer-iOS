import CoreModels
import FilesSupportTestSupport
#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import FilesClient
    @testable import FilesFeature
    import FolderPickerFeature
    import Foundation
    import Localization
    import Testing
    import TestUtils

    @MainActor
    @Suite(.isolatedDependencies)
    struct InspectorSelectionTests {
        private let report = BrowseFixtures.file(SampleName.reportPDF, in: TestFolder.docs)
        private let notes = BrowseFixtures.file(SampleName.notesText, in: TestFolder.docs)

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

        private func showingSelection(in path: String = TestFolder.docs) -> BrowseFeature.State {
            var state = BrowseFixtures.state(path, title: TestFolder.docs, items: [report, notes])
            state.selectedItemIDs = [report.id, notes.id]
            state.inspector.infoSource = .selection
            return state
        }

        @Test("Show details is offered in a folder or a search while the details are closed", arguments: [
            (TestFolder.docs, "", true),
            ("", "", false),
            ("", "report", true),
        ])
        func detailsAreOfferedWhereThereIsSomethingToShow(path: String, query: String, isOffered: Bool) {
            var state = BrowseFixtures.state(path, title: TestFolder.docs, items: [report])
            state.search.searchQuery = query
            #expect(state.canShowInspector == isOffered)

            state.inspector.infoSource = .selection
            #expect(!state.canShowInspector)
        }

        @Test("Get Info on several selected items shows the selection, and again closes it")
        func getInfoOnSeveralItemsShowsTheSelection() async {
            var state = BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs, items: [report, notes])
            state.selectedItemIDs = [report.id, notes.id]
            let store = BrowseFixtures.store(state)

            await store.send(.infoSelectionButtonTapped)
            await store.receive(\.inspector.selectionInfoShown) {
                $0.inspector.infoSource = .selection
            }
            await store.send(.infoSelectionButtonTapped)
            await store.receive(\.inspector.infoDismissed) {
                $0.inspector.infoSource = .browse
            }
        }

        @Test("Get Info at the root opens nothing, with or without a selection")
        func getInfoAtTheRootOpensNothing() async {
            var state = BrowseFixtures.state(items: [report, notes])
            let store = BrowseFixtures.store(state)
            await store.send(.infoSelectionButtonTapped)

            state.selectedItemIDs = [report.id]
            let selected = BrowseFixtures.store(state)
            await selected.send(.infoSelectionButtonTapped)
        }

        @Test("An open inspector switches to the selection and drops the item load in flight")
        func anOpenInspectorSwitchesToTheSelection() async {
            let metadataGate = AsyncGate()
            let reportMetadata = metadata(of: report)
            let state = BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs, items: [report, notes])
            let store = BrowseFixtures.store(state) {
                $0.filesClient.fetchMetadata = { _, _ in
                    try await metadataGate.wait()
                    return reportMetadata
                }
            }

            await store.send(.inspector(.infoButtonTapped(report))) {
                $0.inspector.infoItem = report
                $0.inspector.infoPhase = .loading
            }
            await store.receive(\.inspector.delegate.tapped)
            await store.send(.tableSelectionChanged([report.id, notes.id])) {
                $0.selectedItemIDs = [report.id, notes.id]
            }
            await store.receive(\.inspector.selectionInfoShown) {
                $0.inspector.infoItem = nil
                $0.inspector.infoPhase = .idle
                $0.inspector.infoSource = .selection
            }
            metadataGate.open()
        }

        @Test("Narrowing the selection to one row shows that row after the settle delay")
        func narrowingTheSelectionShowsTheRow() async {
            let clock = TestClock()
            let notesMetadata = metadata(of: notes)
            let store = BrowseFixtures.store(showingSelection()) {
                $0.continuousClock = clock
                $0.filesClient.fetchMetadata = { _, _ in notesMetadata }
            }

            await store.send(.tableSelectionChanged([notes.id])) {
                $0.selectedItemIDs = [notes.id]
            }
            await store.receive(\.inspector.infoLoadRequested) {
                $0.inspector.infoSource = .browse
                $0.inspector.infoItem = notes
                $0.inspector.infoPhase = .loading
            }
            await store.receive(\.inspector.delegate.loadStarted)
            await clock.advance(by: BrowseFeature.Constants.inspectorFollowDelay)
            await store.receive(\.inspector.infoMetadataResponse.success) {
                $0.inspector.infoPhase = .loaded
                $0.inspector.infoMetadata = notesMetadata
            }
        }

        @Test("Clearing the selection shows the current folder")
        func clearingTheSelectionShowsTheFolder() async throws {
            let store = BrowseFixtures.store(showingSelection()) {
                $0.filesClient.fetchMetadata = { _, _ in throw FilesClientError.offline }
                $0.filesClient.fetchUsage = { _, _ in throw FilesClientError.offline }
            }
            let folder = try #require(store.state.folderItem(now: MockDate.date))

            await store.send(.tableSelectionChanged([])) {
                $0.selectedItemIDs = []
            }
            await store.receive(\.inspector.infoLoadRequested) {
                $0.inspector.infoSource = .browse
                $0.inspector.infoItem = folder
                $0.inspector.infoPhase = .loading
            }
            await store.receive(\.inspector.delegate.loadStarted)
            await store.receive(\.inspector.infoMetadataResponse.failure) {
                $0.inspector.infoPhase = .failed(L10n.Error.offline)
            }
            await store.receive(\.inspector.infoUsageResponse.failure)
        }

        @Test("Clearing the selection at the root closes the inspector")
        func clearingTheSelectionAtTheRootCloses() async {
            let store = BrowseFixtures.store(showingSelection(in: ""))

            await store.send(.tableSelectionChanged([])) {
                $0.selectedItemIDs = []
            }
            await store.receive(\.inspector.infoDismissed) {
                $0.inspector.infoSource = .browse
            }
        }

        @Test("Favoriting the selected folders keeps the table selection and the selection inspector")
        func favoritingKeepsTheSelectionInspector() async {
            let invoices = BrowseFixtures.folder(TestFolder.archive, in: TestFolder.docs)
            let photos = BrowseFixtures.folder(SampleName.photos, in: TestFolder.docs)
            var state = BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs, items: [invoices, photos])
            state.hasLoadedFavorites = true
            state.selectedItemIDs = [invoices.id, photos.id]
            state.inspector.infoSource = .selection
            let store = BrowseFixtures.store(state) {
                $0.filesClient.addFavorite = { _, path in BrowseFixtures.favorite(path) }
            }

            await store.send(.bulkFavoriteButtonTapped) {
                $0.isBulkActionInFlight = true
            }
            await store.receive(\.bulkFavoriteResponse) {
                $0.isBulkActionInFlight = false
                $0.favoritePaths = [invoices.id, photos.id]
            }
            await store.receive(.delegate(.tab(.favoritesChanged)))
        }

        @Test("Copy To on the selection opens the copy picker for every selected item")
        func copyToOnTheSelectionOpensTheCopyPicker() async {
            var state = showingSelection()
            state.access = BrowseTestSupport.fullAccess
            let store = BrowseFixtures.store(state)

            await store.send(.copySelectionToButtonTapped)
            await store.receive(\.transfer.pickDestination) {
                $0.transfer.destinationPicker = DestinationPickerFeature.State(
                    serverURL: BrowseTestSupport.serverURL,
                    items: [notes, report],
                    isCopy: true
                )
            }
            #expect(store.state.transfer.destinationPicker?.purpose == .copy)
        }

        @Test("Deleting all but one selected row shows the row left")
        func deletingDownToOneRowShowsIt() async {
            let reportMetadata = metadata(of: report)
            let store = BrowseFixtures.store(showingSelection()) {
                $0.filesClient.fetchMetadata = { _, _ in reportMetadata }
            }

            await store.send(.delete(.deleteResponse(.success(BrowseFeature.DeleteResult(removedIDs: [notes.id])))))
            await store.receive(\.delete.delegate.deleted) {
                $0.items = [report]
                $0.selectedItemIDs = [report.id]
            }
            await store.receive(\.delegate.contentsChanged)
            await store.receive(.delegate(.removed))
            await store.receive(\.inspector.infoLoadRequested) {
                $0.inspector.infoSource = .browse
                $0.inspector.infoItem = report
                $0.inspector.infoPhase = .loading
            }
            await store.receive(\.inspector.infoLoadRequested)
            await store.receive(\.inspector.delegate.loadStarted)
            await store.receive(\.inspector.delegate.loadStarted)
            await store.receive(\.inspector.infoMetadataResponse.success) {
                $0.inspector.infoPhase = .loaded
                $0.inspector.infoMetadata = reportMetadata
            }
        }

        @Test("Rows that leave the folder leave the selection, so they come back unselected")
        func rowsThatLeaveLeaveTheSelection() async throws {
            let store = BrowseFixtures.store(showingSelection()) {
                $0.filesClient.fetchMetadata = { _, _ in throw FilesClientError.offline }
                $0.filesClient.fetchUsage = { _, _ in throw FilesClientError.offline }
            }
            let folder = try #require(store.state.folderItem(now: MockDate.date))

            await store.send(.delete(.deleteResponse(.success(BrowseFeature.DeleteResult(removedIDs: [
                report.id,
                notes.id,
            ])))))
            await store.receive(\.delete.delegate.deleted) {
                $0.items = []
                $0.selectedItemIDs = []
            }
            await store.receive(\.delegate.contentsChanged)
            await store.receive(.delegate(.removed))
            await store.receive(\.inspector.infoLoadRequested) {
                $0.inspector.infoSource = .browse
                $0.inspector.infoItem = folder
                $0.inspector.infoPhase = .loading
            }
            await store.receive(\.inspector.infoLoadRequested)
            await store.receive(\.inspector.delegate.loadStarted)
            await store.receive(\.inspector.delegate.loadStarted)
            await store.receive(\.inspector.infoMetadataResponse.failure) {
                $0.inspector.infoPhase = .failed(L10n.Error.offline)
            }
            await store.receive(\.inspector.infoUsageResponse.failure)
        }

        @Test("An inspector on the folder reloads its counts when the rows change")
        func folderInspectorReloadsWhenRowsChange() async throws {
            let clock = TestClock()
            var state = BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs, items: [report, notes])
            let folder = try #require(state.folderItem(now: MockDate.date))
            state.inspector.infoItem = folder
            state.inspector.infoPhase = .loaded
            let store = BrowseFixtures.store(state) {
                $0.continuousClock = clock
                $0.filesClient.fetchMetadata = { _, _ in throw FilesClientError.offline }
                $0.filesClient.fetchUsage = { _, _ in throw FilesClientError.offline }
            }

            await store.send(.delete(.deleteResponse(.success(BrowseFeature.DeleteResult(removedIDs: [notes.id])))))
            await store.receive(\.delete.delegate.deleted) {
                $0.items = [report]
            }
            await store.receive(\.delegate.contentsChanged)
            await store.receive(.delegate(.removed))
            await store.receive(\.inspector.infoLoadRequested) {
                $0.inspector.infoPhase = .loading
            }
            await store.receive(\.inspector.delegate.loadStarted)
            await clock.advance(by: BrowseFeature.Constants.inspectorFollowDelay)
            await store.receive(\.inspector.infoMetadataResponse.failure) {
                $0.inspector.infoPhase = .failed(L10n.Error.offline)
            }
            await clock.advance(by: BrowseFeature.Constants.inspectorFollowDelay)
            await store.receive(\.inspector.infoUsageResponse.failure)
        }
    }
#endif
