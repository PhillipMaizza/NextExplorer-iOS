import CoreModels
import FilesSupportTestSupport
#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import FilesClient
    @testable import FilesFeature
    import Foundation
    import Testing
    import TestUtils

    @Suite(.isolatedDependencies)
    @MainActor
    struct SearchElsewhereTests {
        private let elsewhereHit = SearchResultItem(
            name: SampleName.vacationJPG,
            path: SampleName.documents,
            kind: SearchResultItem.fileKind,
            isNameMatch: true
        )
        private let insideHit = SearchResultItem(
            name: SampleName.vacationJPG,
            path: TestPath.photos2026,
            kind: SearchResultItem.fileKind,
            isNameMatch: true
        )

        private func store(
            clock: TestClock<Duration>,
            elsewhere: @escaping @Sendable () async throws -> SearchPage
        ) -> TestStoreOf<BrowseFeature> {
            let state = BrowseFixtures.state(SampleName.photos, title: SampleName.photos)
            return BrowseFixtures.store(state) {
                $0.continuousClock = clock
                $0.filesClient.search = { _, path, _, _ in
                    path.isEmpty ? try await elsewhere() : []
                }
            }
        }

        private func searchFolder(_ store: TestStoreOf<BrowseFeature>, clock: TestClock<Duration>) async {
            await store.send(.search(.searchQueryChanged(TestSearch.term))) {
                $0.search.searchQuery = TestSearch.term
            }
            await store.receiveSearchStart {
                $0.search.searchResults = []
                $0.search.searchPhase = .loading
            }
            await clock.advance(by: FilesClient.searchDebounce)
            await store.receive(\.search.searchResultsResponse) {
                $0.search.searchAnsweredTerm = TestSearch.term
                $0.search.searchPhase = .loaded
                $0.search.elsewherePhase = .loading
            }
        }

        @Test("A folder search that finds nothing looks everywhere and lists what is outside the folder")
        func anEmptyFolderSearchLooksEverywhere() async {
            let clock = TestClock()
            let hits: SearchPage = [elsewhereHit, insideHit]
            let store = store(clock: clock) { hits }

            await searchFolder(store, clock: clock)
            await store.receive(\.search.searchElsewhereResponse) {
                $0.search.elsewhereResults = [elsewhereHit]
                $0.search.elsewherePhase = .loaded
            }
            #expect(store.state.isShowingElsewhereResults)
        }

        @Test("Hidden files found elsewhere show only when hidden files do", arguments: [(false, 1), (true, 2)])
        func hiddenFilesElsewhere(showsHidden: Bool, count: Int) {
            var state = BrowseFixtures.state(SampleName.photos, title: SampleName.photos)
            let hidden = SearchResultItem(name: ".secret", path: TestFolder.docs, kind: SearchResultItem.fileKind)
            state.search.elsewhereResults = [elsewhereHit, hidden]
            state.search.elsewherePhase = .loaded
            state.$preferences.withLock { $0[.showHiddenFiles] = showsHidden }
            #expect(state.elsewhereResults.count == count)
        }

        @Test("A failed look everywhere leaves the folder's no matches with its own button")
        func aFailedLookEverywhereIsSaid() async {
            let clock = TestClock()
            let store = store(clock: clock) { throw FilesClientError.offline }

            await searchFolder(store, clock: clock)
            await store.receive(\.search.searchElsewhereResponse) {
                $0.search.elsewherePhase = .failed(FilesClientError.offline.userMessage)
            }
            #expect(!store.state.isShowingElsewhereResults)
        }

        @Test("A newer term drops the look everywhere still in flight")
        func aNewerTermDropsTheLookEverywhere() async {
            let clock = TestClock()
            let gate = AsyncGate()
            let store = store(clock: clock) {
                try await gate.wait()
                return []
            }

            await searchFolder(store, clock: clock)
            await store.send(.search(.searchQueryChanged(TestSearch.longerTerm))) {
                $0.search.searchQuery = TestSearch.longerTerm
            }
            await store.receiveSearchStart {
                $0.search.searchPhase = .loading
                $0.search.searchAnsweredTerm = nil
                $0.search.elsewherePhase = .idle
            }
            gate.open()
            await clock.advance(by: FilesClient.searchDebounce)
            await store.receive(\.search.searchResultsResponse) {
                $0.search.searchAnsweredTerm = TestSearch.longerTerm
                $0.search.searchPhase = .loaded
                $0.search.elsewherePhase = .loading
            }
            await store.receive(\.search.searchElsewhereResponse) {
                $0.search.elsewherePhase = .loaded
            }
        }

        @Test("Show all results everywhere moves the whole search to Everywhere")
        func showAllMovesTheSearchEverywhere() async {
            let clock = TestClock()
            let hits: SearchPage = [elsewhereHit]
            let store = store(clock: clock) { hits }

            await searchFolder(store, clock: clock)
            await store.receive(\.search.searchElsewhereResponse) {
                $0.search.elsewhereResults = [elsewhereHit]
                $0.search.elsewherePhase = .loaded
            }
            await store.send(.search(.searchScopeChanged(.everywhere))) {
                $0.search.searchScope = .everywhere
            }
            await store.receiveSearchStart {
                $0.search.searchPhase = .loading
                $0.search.searchAnsweredTerm = nil
                $0.search.elsewhereResults = []
                $0.search.elsewherePhase = .idle
            }
            await store.receive(\.search.searchResultsResponse) {
                $0.search.searchPhase = .loaded
                $0.search.searchResults = [elsewhereHit]
                $0.search.searchAnsweredTerm = TestSearch.term
                $0.search.searchAnsweredScope = .everywhere
            }
        }
    }
#endif
