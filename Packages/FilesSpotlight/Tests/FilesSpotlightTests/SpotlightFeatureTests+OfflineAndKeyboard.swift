import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesSpotlight
import FilesSupport
import Foundation
import Testing
import TestUtils

extension SpotlightFeatureTests {
    @Test("Without a connection the search answers from the device, never from the server")
    func offlineAnswersFromTheDevice() async {
        let clock = TestClock<Duration>()
        let store = TestStore(initialState: state()) {
            SpotlightFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.offlineFileStore = .inMemory(copyMetadata: [:])
            $0.directoryCacheStore = .inMemory()
            $0.filesClient.search = { _, _, _, _ in throw FilesClientError.offline }
        }

        await store.send(.queryChanged(TestSearch.term)) {
            $0.query = TestSearch.term
            $0.phase = .loading
        }
        await clock.advance(by: .milliseconds(350))
        await store.receive(\.searchResponse)
        await store.receive(\.savedMatchesLoaded) { $0.phase = .loaded }
    }

    @Test("Show more asks at once with the next step, keeping the list while it loads")
    func showMoreWidensWithoutWaiting() async {
        let clock = TestClock<Duration>()
        let asked = LockIsolated<[Ask]>([])
        let first = SearchShortfall.firstOnly(count: FilesClient.searchLimitSteps[0])
        let store = store(
            loaded([fileHit], shortfall: first),
            clock: clock,
            asked: asked,
            page: SearchPage(items: [fileHit, otherHit])
        )

        await store.send(.showMoreButtonTapped) {
            $0.limit = Constants.secondStep
            $0.phase = .loading
        }
        await store.receive(\.searchResponse) {
            $0.results = [fileHit, otherHit]
            $0.shortfall = nil
            $0.phase = .loaded
        }
        await store.receive(\.onDeviceComputed)
        #expect(Set(asked.value.map(\.limit)) == [Constants.secondStep])
    }

    @Test(
        "Show more does nothing without a short answer, at the last step, or after a search that stopped early",
        arguments: [
            (SearchShortfall?.none, FilesClient.searchLimitSteps[0]),
            (.firstOnly(count: Constants.lastStep), Constants.lastStep),
            (.stoppedEarly, FilesClient.searchLimitSteps[0]),
        ]
    )
    func showMoreIsBounded(shortfall: SearchShortfall?, limit: Int) async {
        let store = store(
            loaded([fileHit], shortfall: shortfall, limit: limit),
            clock: TestClock<Duration>(),
            page: SearchPage(items: [])
        )
        await store.send(.showMoreButtonTapped)
    }

    @Test("Arrow keys wrap through the hits, starting from the first, which Return already opens")
    func arrowKeysWrap() async {
        let clock = TestClock<Duration>()
        let store = store(
            loaded([folderHit, fileHit, otherHit]),
            clock: clock,
            page: SearchPage(items: [])
        )

        await store.send(.selectionMoved(.down)) { $0.highlight = .keyboard(1) }
        #expect(store.state.keyboardTarget?.id == store.state.displayed[1].id)
        await store.send(.selectionMoved(.up)) { $0.highlight = .keyboard(0) }
        await store.send(.selectionMoved(.up)) { $0.highlight = .keyboard(2) }
        await store.send(.selectionMoved(.down)) { $0.highlight = .keyboard(0) }
        await store.send(.highlighted(2)) { $0.highlight = .pointer(2) }
        #expect(store.state.keyboardTarget == nil, "the list never scrolls under a resting pointer")
        #expect(store.state.returnTarget?.id == store.state.displayed[2].id)
        await store.send(.highlighted(nil)) { $0.highlight = nil }
        await store.send(.selectionMoved(.up)) { $0.highlight = .keyboard(2) }
    }

    @Test("Arrow keys with no hits do nothing")
    func arrowKeysWithoutHits() async {
        let store = store(loaded([]), clock: TestClock<Duration>(), page: SearchPage(items: []))
        await store.send(.selectionMoved(.down))
        await store.send(.selectionMoved(.up))
    }

    @Test("Return opens the highlighted hit, else the first, else nothing")
    func returnOpensTarget() async {
        let clock = TestClock<Duration>()
        let page = SearchPage(items: [])
        let highlighted = store(
            loaded([folderHit, fileHit], activeIndex: 1),
            clock: clock,
            page: page
        )
        await highlighted.send(.submitted)
        await highlighted.receive(.delegate(.openResult(fileHit)))

        let none = store(loaded([folderHit, fileHit]), clock: clock, page: page)
        await none.send(.submitted)
        await none.receive(.delegate(.openResult(folderHit)))

        let empty = store(loaded([]), clock: clock, page: page)
        await empty.send(.submitted)
    }

    @Test("Return re sending the unchanged text keeps the highlight, so it opens that hit")
    func unchangedQueryKeepsTheHighlight() async {
        let store = store(
            loaded([folderHit, fileHit, otherHit], activeIndex: 2),
            clock: TestClock<Duration>(),
            page: SearchPage(items: [])
        )
        await store.send(.queryChanged(TestSearch.term))
        await store.send(.submitted)
        await store.receive(.delegate(.openResult(otherHit)))
    }

    @Test("Closing cancels the search still waiting and tells the parent")
    func closeCancelsPendingSearch() async {
        let clock = TestClock<Duration>()
        let asked = LockIsolated<[Ask]>([])
        let store = store(state(), clock: clock, asked: asked, page: SearchPage(items: [fileHit]))

        await store.send(.queryChanged(TestSearch.term)) {
            $0.query = TestSearch.term
            $0.phase = .loading
        }
        await store.send(.closeRequested)
        await store.receive(.delegate(.closed))
        await clock.advance(by: .seconds(1))
        #expect(asked.value.isEmpty)
    }
}

extension SpotlightFeatureTests {
    @Test("Clicking a result opens exactly that hit, not the highlighted one")
    func clickingAResultOpensThatHit() async {
        let store = TestStore(initialState: state()) { SpotlightFeature() }

        await store.send(.resultButtonTapped(otherHit))
        await store.receive(.delegate(.openResult(otherHit)))
    }
}
