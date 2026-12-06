import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct ActivityLogFeatureTests {
    typealias Store = TestStoreOf<ActivityLogFeature>
    typealias State = ActivityLogFeature.State

    struct PageCall: Equatable, Sendable {
        let filter: ActivityFilter
        let before: String?
    }

    let serverURL = SettingsTestSupport.serverURL
    let enabledSettings = ActivitySettings(isEnabled: true, retentionDays: 30)
    let pageGate = AsyncGate()
    let pageCalls = LockIsolated<[PageCall]>([])
    let clock = TestClock()
    let patches = LockIsolated<[SystemSettingsPatch]>([])
    let settingsFetches = LockIsolated(0)
    let clearCalls = LockIsolated(0)

    func event(
        _ id: String,
        at: String = "2026-11-11T07:00:00.000Z",
        action: String = "sign-in"
    ) -> ActivityEvent {
        ActivityEvent(id: id, at: at, action: action, actor: TestAccount.username)
    }

    /// The settings read and the first page start together, so a test that loads both holds the
    /// page behind `pageGate` and receives the settings answer first.
    func makeStore(
        _ state: State? = nil,
        settings: @escaping @Sendable () async throws -> SystemSettings = { SystemSettings(activity: ActivitySettings(
            isEnabled: true,
            retentionDays: 30
        )) },
        page: @escaping @Sendable (ActivityFilter, String?) async throws -> ActivityPage = { _, _ in
            ActivityPage(isEnabled: true)
        },
        update: @escaping @Sendable (SystemSettingsPatch) throws -> SystemSettings = { _ in SystemSettings() },
        clear: @escaping @Sendable () throws -> Void = {}
    ) -> Store {
        let pageCalls = pageCalls
        let patches = patches
        let settingsFetches = settingsFetches
        let clearCalls = clearCalls
        return TestStore(initialState: state ?? State(serverURL: serverURL)) {
            ActivityLogFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.filesClient.fetchSystemSettings = { _ in
                settingsFetches.withValue { $0 += 1 }
                return try await settings()
            }
            $0.filesClient.fetchActivity = { _, filter, before in
                pageCalls.withValue { $0.append(PageCall(filter: filter, before: before)) }
                return try await page(filter, before)
            }
            $0.filesClient.updateSystemSettings = { _, patch in
                patches.withValue { $0.append(patch) }
                return try update(patch)
            }
            $0.filesClient.clearActivity = { _ in
                clearCalls.withValue { $0 += 1 }
                try clear()
            }
        }
    }

    func loadedState(_ settings: ActivitySettings = ActivitySettings(isEnabled: true, retentionDays: 30))
        -> State
    {
        var state = State(serverURL: serverURL)
        state.loadedSettings = settings
        state.draft.isEnabled = settings.isEnabled
        state.draft.retentionText = String(settings.retentionDays)
        state.phase = .loaded
        return state
    }

    // MARK: Loading

    @Test
    func loadingSeedsTheSettingsAndTheFirstPage() async {
        let first = event("1")
        let store = makeStore(page: { [pageGate] _, _ in
            try await pageGate.wait()
            return ActivityPage(events: [first], nextBefore: "cursor", isEnabled: true, actions: ["sign-in"])
        })

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.settingsResponse.success) {
            $0.loadedSettings = ActivitySettings(isEnabled: true, retentionDays: 30)
            $0.draft.isEnabled = true
            $0.draft.retentionText = "30"
        }
        pageGate.open()
        await store.receive(\.pageResponse) {
            $0.phase = .loaded
            $0.events = [first]
            $0.actions = ["sign-in"]
            $0.isLogEnabled = true
            $0.nextBefore = "cursor"
        }
        #expect(pageCalls.value == [PageCall(filter: ActivityFilter(), before: nil)])
    }

    @Test
    func aNonAdminResponseWithoutActivitySettingsIsUnavailable() async {
        let store = makeStore(settings: { SystemSettings() }, page: { [pageGate] _, _ in
            try await pageGate.wait()
            return ActivityPage()
        })

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.settingsResponse.success) { $0.settingsStatus = .unavailable }
        pageGate.open()
        await store.receive(\.pageResponse) { $0.phase = .loaded }
    }

    @Test
    func aSettingsReadThatLaterFindsActivityClearsTheUnavailableFlag() async {
        var state = loadedState()
        state.settingsStatus = .unavailable
        let store = makeStore(state)

        await store
            .send(.settingsResponse(.success(SystemSettings(activity: enabledSettings)))) { $0.settingsStatus = .ready }
    }

    @Test
    func aFailedSettingsReadShowsTheMessage() async {
        let store = makeStore(loadedState())

        await store.send(.settingsResponse(.failure(.offline))) { $0.settingsError = L10n.Error.offline }
    }

    @Test
    func aFirstPageFailureIsTheFailedPhase() async {
        let store = makeStore(page: { [pageGate] _, _ in
            try await pageGate.wait()
            throw FilesClientError.server(statusCode: 403)
        })

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.settingsResponse.success) {
            $0.loadedSettings = ActivitySettings(isEnabled: true, retentionDays: 30)
            $0.draft.isEnabled = true
            $0.draft.retentionText = "30"
        }
        pageGate.open()
        await store.receive(\.pageResponse) { $0.phase = .failed(L10n.Error.server(403)) }
    }

    @Test
    func aLaterFailureKeepsWhatWasLoaded() async {
        var state = loadedState()
        state.events = [event("1")]
        let store = makeStore(state, page: { _, _ in throw FilesClientError.offline })

        await store.send(.refreshTapped) { $0.refreshPhase = .running }
        await store.receive(.pageResponse(.failure(.offline), isMore: false)) {
            $0.listError = L10n.Error.offline
            $0.refreshPhase = .idle
        }
        #expect(store.state.events.map(\.id) == ["1"])
        #expect(store.state.phase == .loaded)
    }

    @Test
    func aRefreshShowsDoneThenSettlesBack() async {
        let store = makeStore(loadedState())

        await store.send(.refreshTapped) { $0.refreshPhase = .running }
        await store.receive(.pageResponse(.success(ActivityPage(isEnabled: true)), isMore: false)) {
            $0.refreshPhase = .done
            $0.isLogEnabled = true
        }
        await clock.advance(by: .seconds(1.2))
        await store.receive(.refreshSettled) { $0.refreshPhase = .idle }
    }

    @Test
    func reloadingKeepsSettingsBeingEdited() async {
        var state = loadedState()
        state.draft.retentionText = "999"
        let store = makeStore(
            state,
            settings: { SystemSettings(activity: ActivitySettings(isEnabled: false, retentionDays: 7)) },
            page: { [pageGate] _, _ in
                try await pageGate.wait()
                return ActivityPage()
            }
        )

        await store.send(.onAppear)
        await store.receive(\.settingsResponse.success) { $0.loadedSettings = ActivitySettings(
            isEnabled: false,
            retentionDays: 7
        ) }
        pageGate.open()
        await store.receive(\.pageResponse)
        #expect(store.state.draft.retentionText == "999")
        #expect(store.state.draft.isEnabled)
    }

    @Test
    func openingTheScreenWhileASaveIsRunningLoadsNothing() async {
        var state = loadedState()
        state.settingsStatus = .saving
        let store = makeStore(state)

        await store.send(.onAppear)
        #expect(settingsFetches.value == 0)
        #expect(pageCalls.value.isEmpty)
    }

    @Test
    func aSettingsReloadThatLandsDuringASaveIsIgnored() async {
        var state = loadedState()
        state.settingsStatus = .saving
        let store = makeStore(state)

        await store.send(.settingsResponse(.success(SystemSettings(activity: ActivitySettings(
            isEnabled: false,
            retentionDays: 1
        )))))
        #expect(store.state.loadedSettings == enabledSettings)
    }

    // MARK: Paging

    @Test
    func showMoreAppendsTheNextPageFromTheCursor() async {
        var state = loadedState()
        state.events = [event("1")]
        state.nextBefore = "cursor-1"
        let second = ActivityEvent(id: "2", at: "2026-11-11T06:00:00.000Z", action: "sign-out")
        let page = ActivityPage(events: [second], nextBefore: nil, isEnabled: true)
        let store = makeStore(state, page: { _, _ in page })

        await store.send(.loadMoreTapped) { $0.morePhase = .loading }
        await store.receive(.pageResponse(.success(page), isMore: true)) {
            $0.morePhase = .idle
            $0.events = [event("1"), second]
            $0.isLogEnabled = true
            $0.nextBefore = nil
        }
        #expect(pageCalls.value == [PageCall(filter: ActivityFilter(), before: "cursor-1")])
    }

    @Test
    func showMoreDoesNothingAtTheEnd() async {
        let store = makeStore(loadedState())

        await store.send(.loadMoreTapped)
        #expect(!store.state.canLoadMore)
        #expect(pageCalls.value.isEmpty)
    }

    @Test
    func showMoreIsIgnoredWhileAPageIsAlreadyLoading() async {
        var state = loadedState()
        state.nextBefore = "cursor"
        state.morePhase = .loading
        let store = makeStore(state)

        await store.send(.loadMoreTapped)
        #expect(!store.state.canLoadMore)
        #expect(pageCalls.value.isEmpty)
    }

    @Test
    func aFailedShowMoreKeepsTheListAndAllowsRetry() async {
        var state = loadedState()
        state.events = [event("1")]
        state.nextBefore = "cursor"
        let store = makeStore(state, page: { _, _ in throw FilesClientError.offline })

        await store.send(.loadMoreTapped) { $0.morePhase = .loading }
        await store.receive(.pageResponse(.failure(.offline), isMore: true)) {
            $0.morePhase = .failed(L10n.Error.offline)
        }
        #expect(store.state.events.map(\.id) == ["1"])
        #expect(store.state.nextBefore == "cursor")
        #expect(store.state.canLoadMore)
    }

    // MARK: Filters

    // MARK: Settings

    // MARK: Emptying the log

    // MARK: Admin only
}
