import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
import Foundation
import Localization
import Testing
import TestUtils

extension ActivityLogFeatureTests {
    @Test
    func showMoreKeepsTheSearchTheListWasFetchedWith() async {
        var state = loadedState()
        state.nextBefore = "cursor"
        state.events = [event("1")]
        state.filter.query = "typed but not submitted"
        let second = ActivityEvent(id: "2", at: TestValue.timestampNov10, action: "sign-in")
        let page = ActivityPage(events: [second], isEnabled: true)
        let store = makeStore(state, page: { _, _ in page })

        await store.send(.loadMoreButtonTapped) { $0.morePhase = .loading }
        await store.receive(.pageResponse(.success(page), isMore: true)) {
            $0.morePhase = .idle
            $0.events = [event("1"), second]
            $0.isLogEnabled = true
            $0.nextBefore = nil
        }
        #expect(pageCalls.value == [PageCall(filter: ActivityFilter(), before: "cursor")])
    }

    @Test
    func changingFiltersReloadsFromTheTopWithThatFilter() async {
        var state = loadedState()
        state.events = [event(TestValue.outdated)]
        state.nextBefore = TestValue.stale
        let fresh = ActivityEvent(id: "new", at: TestValue.timestampNov11, action: TestActivity.fileDelete)
        let page = ActivityPage(events: [fresh], isEnabled: true)
        let store = makeStore(state, page: { _, _ in page })

        await store.send(.actionFilterChanged(TestActivity.fileDelete)) {
            $0.filter.action = TestActivity.fileDelete
            $0.submittedFilter.action = TestActivity.fileDelete
            $0.nextBefore = nil
        }
        await store.receive(.pageResponse(.success(page), isMore: false)) {
            $0.events = [fresh]
            $0.isLogEnabled = true
        }
        await store.send(.outcomeFilterChanged(.refused)) {
            $0.filter.outcome = .refused
            $0.submittedFilter.outcome = .refused
        }
        await store.receive(.pageResponse(.success(page), isMore: false))

        #expect(pageCalls.value == [
            PageCall(filter: ActivityFilter(action: TestActivity.fileDelete), before: nil),
            PageCall(filter: ActivityFilter(action: TestActivity.fileDelete, outcome: .refused), before: nil),
        ])
    }

    @Test
    func choosingAnyActionDropsTheActionFilter() async {
        var state = loadedState()
        state.filter = ActivityFilter(action: TestActivity.fileDelete, outcome: .ok)
        state.submittedFilter = state.filter
        let page = ActivityPage(isEnabled: true)
        let store = makeStore(state, page: { _, _ in page })

        await store.send(.actionFilterChanged(nil)) {
            $0.filter.action = nil
            $0.submittedFilter.action = nil
        }
        await store.receive(.pageResponse(.success(page), isMore: false)) { $0.isLogEnabled = true }
        #expect(pageCalls.value == [PageCall(filter: ActivityFilter(outcome: .ok), before: nil)])
    }

    @Test("Resetting the filters shows every kind of event again and keeps the typed search")
    func resettingTheFiltersKeepsTheSearch() async {
        var state = loadedState()
        state.filter = ActivityFilter(action: TestActivity.fileDelete, outcome: .ok, query: TestValue.report)
        state.submittedFilter = state.filter
        let page = ActivityPage(isEnabled: true)
        let store = makeStore(state, page: { _, _ in page })
        let expected = ActivityFilter(query: TestValue.report)

        await store.send(.filtersReset) {
            $0.filter = expected
            $0.submittedFilter = expected
        }
        await store.receive(.pageResponse(.success(page), isMore: false)) { $0.isLogEnabled = true }
        #expect(pageCalls.value == [PageCall(filter: expected, before: nil)])
    }

    @Test
    func typingASearchAsksTheServerOnceTheTypingPauses() async {
        let page = ActivityPage(isEnabled: true)
        let store = makeStore(loadedState(), page: { _, _ in page })

        await store.send(.queryChanged("rep")) { $0.filter.query = "rep" }
        await clock.advance(by: FilesClient.searchDebounce / 2)
        await store.send(.queryChanged(TestValue.report)) { $0.filter.query = TestValue.report }
        await clock.advance(by: FilesClient.searchDebounce / 2)
        #expect(pageCalls.value.isEmpty)
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.searchSubmitted) { $0.submittedFilter.query = TestValue.report }
        await store.receive(.pageResponse(.success(page), isMore: false)) { $0.isLogEnabled = true }
        #expect(pageCalls.value == [PageCall(filter: ActivityFilter(query: TestValue.report), before: nil)])
    }

    @Test(arguments: ["", "0", "3651", "99999"])
    func aRetentionOutsideOneToThreeThousandSixHundredFiftyCannotBeSaved(text: String) async {
        let store = makeStore(loadedState())

        await store.send(.retentionChanged(text)) { $0.draft.retentionText = text }
        await store.send(.saveSettingsButtonTapped)

        #expect(!store.state.isRetentionValid)
        #expect(!store.state.isSaveSettingsEnabled)
        #expect(patches.value.isEmpty)
    }

    @Test(arguments: ["1", "90", "3650"])
    func aRetentionInRangeIsValidAndEnablesSaving(text: String) async {
        let store = makeStore(loadedState())

        await store.send(.retentionChanged(text)) { $0.draft.retentionText = text }

        #expect(store.state.isRetentionValid)
        #expect(store.state.isSaveSettingsEnabled)
    }

    @Test
    func retentionKeepsOnlyDigits() async {
        let store = makeStore(loadedState())

        await store.send(.retentionChanged("1a2-3 ")) { $0.draft.retentionText = "123" }
    }

    @Test
    func editingTheSettingsClearsAShownError() async {
        var state = loadedState()
        state.settingsError = TestValue.outdated
        let store = makeStore(state)

        await store.send(.enabledChanged(false)) {
            $0.draft.isEnabled = false
            $0.settingsError = nil
        }
    }

    @Test
    func savingIsOffUntilSomethingChanges() async {
        let store = makeStore(loadedState())

        await store.send(.saveSettingsButtonTapped)
        #expect(!store.state.isSaveSettingsEnabled)
        #expect(patches.value.isEmpty)
    }

    @Test
    func savingSendsBothFieldsAndReloadsTheLog() async {
        let echoed = ActivitySettings(isEnabled: false, retentionDays: 14)
        let reloaded = ActivityPage(events: [event(TestValue.fresh)], isEnabled: false)
        let store = makeStore(
            loadedState(),
            page: { _, _ in reloaded },
            update: { _ in SystemSettings(activity: echoed) }
        )

        await store.send(.enabledChanged(false)) { $0.draft.isEnabled = false }
        await store.send(.retentionChanged("14")) { $0.draft.retentionText = "14" }
        await store.send(.saveSettingsButtonTapped) { $0.settingsStatus = .saving }
        await store.receive(\.saveSettingsResponse.success) {
            $0.settingsStatus = .ready
            $0.loadedSettings = echoed
        }
        await store.receive(.delegate(.saved))
        await store.receive(.pageResponse(.success(reloaded), isMore: false)) { $0.events = [event(TestValue.fresh)] }

        #expect(patches.value == [SystemSettingsPatch(activity: ActivitySettings(isEnabled: false, retentionDays: 14))])
        #expect(!store.state.isSettingsDirty)
        #expect(pageCalls.value.count == 1)
    }

    @Test
    func aFailedSaveKeepsTheDraftAndShowsTheMessage() async {
        let store = makeStore(
            loadedState(),
            update: { _ in throw FilesClientError.serverMessage(statusCode: 400, message: "Bad retention.") }
        )

        await store.send(.retentionChanged("14")) { $0.draft.retentionText = "14" }
        await store.send(.saveSettingsButtonTapped) { $0.settingsStatus = .saving }
        await store.receive(\.saveSettingsResponse.failure) {
            $0.settingsStatus = .ready
            $0.settingsError = "Bad retention."
        }
        #expect(store.state.draft.retentionText == "14")
        #expect(store.state.isSettingsDirty)
    }

    @Test
    func anEchoWithoutActivityIsAFailedSave() async {
        let store = makeStore(loadedState(), update: { _ in SystemSettings() })

        await store.send(.enabledChanged(false)) { $0.draft.isEnabled = false }
        await store.send(.saveSettingsButtonTapped) { $0.settingsStatus = .saving }
        await store.receive(\.saveSettingsResponse.failure) {
            $0.settingsStatus = .ready
            $0.settingsError = L10n.Error.decoding
        }
    }

    @Test
    func emptyingTheLogAsksFirstAndCancelLeavesItAlone() async {
        let store = makeStore(loadedState())

        await store.send(.clearButtonTapped) { $0.clearPhase = .confirming }
        await store.send(.clearCancelled) { $0.clearPhase = .idle }
        #expect(clearCalls.value == 0)
    }

    @Test
    func confirmingEmptiesTheLogThenReloadsIt() async {
        var state = loadedState()
        state.events = [event("1")]
        let empty = ActivityPage(events: [], isEnabled: true)
        let store = makeStore(state, page: { _, _ in empty })

        await store.send(.clearButtonTapped) { $0.clearPhase = .confirming }
        await store.send(.clearConfirmed) {
            $0.clearPhase = .running
        }
        await store.receive(\.clearResponse.success) { $0.clearPhase = .idle }
        await store.receive(.pageResponse(.success(empty), isMore: false)) {
            $0.events = []
            $0.isLogEnabled = true
        }
        #expect(clearCalls.value == 1)
        #expect(pageCalls.value.count == 1)
    }

    @Test
    func aFailedClearKeepsTheListAndShowsTheError() async {
        var state = loadedState()
        state.events = [event("1")]
        state.clearPhase = .confirming
        let store = makeStore(state, clear: { throw FilesClientError.server(statusCode: 500) })

        await store.send(.clearConfirmed) { $0.clearPhase = .running }
        await store.receive(\.clearResponse.failure) {
            $0.clearPhase = .idle
            $0.listError = L10n.Error.server(500)
        }
        #expect(store.state.events.map(\.id) == ["1"])
        #expect(pageCalls.value.isEmpty)
    }
}
