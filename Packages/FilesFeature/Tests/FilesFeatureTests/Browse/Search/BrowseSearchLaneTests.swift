import ComposableArchitecture
import CoreModels
import DesignSystem
@testable import FilesFeature
import FilesSupport
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

@MainActor
struct BrowseSearchLaneTests {
    private let myHit = SearchResultItem(
        name: "Trip plan.txt",
        path: TestPath.personalSpace,
        kind: "file",
        isNameMatch: true
    )
    private let volumeHit = SearchResultItem(
        name: "Project plan.pdf",
        path: TestFolder.files,
        kind: "file",
        isNameMatch: true
    )

    private func state(searchScope: BrowseFeature.SearchScope = .everywhere) -> BrowseFeature.State {
        var state = BrowseFixtures.state(TestPath.personalDocs)
        state.search.searchScope = searchScope
        return state
    }

    @Test("Outside My Files and the volumes there are no lanes")
    func noLanesOutsideTheSplitSearch() {
        var narrowed = state(searchScope: .thisFolder)
        narrowed.search.volumeSearch.results = [volumeHit]
        #expect(narrowed.searchLanes(send: { _ in }).isEmpty)

        var elsewhere = BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs)
        elsewhere.search.searchScope = .everywhere
        elsewhere.search.volumeSearch.results = [volumeHit]
        #expect(elsewhere.searchLanes(send: { _ in }).isEmpty)
    }

    @Test("My Files and Volumes each get a lane, and only a lane with rows or a pending phase is shown")
    func lanesShowWhenTheyHaveSomethingToSay() {
        var state = state()
        let idle = state.searchLanes(send: { _ in })
        #expect(idle.map(\.title) == [L10n.Browse.myFiles, L10n.Search.volumes])
        #expect(idle.map(\.isShown) == [false, false])

        state.search.searchResults = [myHit]
        state.search.volumeSearch.phase = .loading
        let loading = state.searchLanes(send: { _ in })
        #expect(loading.map(\.isShown) == [true, true])
        #expect(loading[0].rows == [myHit])
        #expect(loading[1].phase == .loading)

        state.search.volumeSearch.phase = .loaded
        state.search.volumeSearch.results = [volumeHit]
        let loaded = state.searchLanes(send: { _ in })
        #expect(loaded[1].rows == [volumeHit])
    }

    @Test("Retry and Show More send the actions of their own lane")
    func laneButtonsSendTheirActions() {
        let sent = LockIsolated<[BrowseFeature.Action]>([])
        var state = state()
        state.search.volumeSearch.shortfall = .firstOnly(count: 100)
        let lanes = state.searchLanes(send: { action in sent.withValue { $0.append(action) } })

        lanes[1].onRetry?()
        lanes[1].onShowMore?()

        #expect(sent.value == [.search(.searchRetryButtonTapped), .search(.searchVolumesShowMoreButtonTapped)])
    }

    @Test("Moving to the trash is undoable on a Mac only")
    func undoingTheTrashing() {
        let photo = FileItem(
            name: TestFile.photo,
            path: TestFolder.docs,
            dateModified: MockDate.date,
            size: 0,
            kind: "jpg"
        )
        var state = state()
        #expect(!state.canUndoTrashing)
        state.$undoStack.withLock { $0 = [FileUndoEntry(.trashed([.init(item: photo, trashID: "1")]))] }
        #if os(macOS)
            #expect(state.canUndoTrashing)
        #else
            #expect(!state.canUndoTrashing)
        #endif
        state.$undoStack.withLock { $0 = [FileUndoEntry(.renamed(photo, previousName: TestFile.aText))] }
        #expect(!state.canUndoTrashing)
    }
}
