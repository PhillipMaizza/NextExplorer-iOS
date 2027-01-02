import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct ThumbnailSettingsFeatureTests {
    private typealias Store = TestStoreOf<ThumbnailSettingsFeature>

    private let serverURL = SettingsTestSupport.serverURL
    private let sent = LockIsolated<[ThumbnailSettings]>([])

    private func store(
        state: ThumbnailSettingsFeature.State? = nil,
        fetch: @escaping @Sendable () throws -> SystemSettings = { SystemSettings(thumbnails: ThumbnailSettings()) },
        update: @escaping @Sendable (ThumbnailSettings) throws -> ThumbnailSettings = { $0 }
    ) -> Store {
        let sent = sent
        return TestStore(initialState: state ?? ThumbnailSettingsFeature.State(serverURL: serverURL)) {
            ThumbnailSettingsFeature()
        } withDependencies: {
            $0.filesClient.fetchSystemSettings = { _ in try fetch() }
            $0.filesClient.updateThumbnailSettings = { _, settings in
                sent.withValue { $0.append(settings) }
                return try update(settings)
            }
        }
    }

    private func loadedState(
        _ loaded: ThumbnailSettings = ThumbnailSettings(),
        draft: ThumbnailSettings? = nil
    ) -> ThumbnailSettingsFeature.State {
        var state = ThumbnailSettingsFeature.State(serverURL: serverURL)
        state.form.loaded = loaded
        state.form.draft = draft ?? loaded
        return state
    }

    @Test
    func onAppearSeedsTheDraftFromTheServer() async {
        let loaded = ThumbnailSettings(isEnabled: true, size: 300, quality: 85, concurrency: 8)
        let store = store(fetch: { SystemSettings(thumbnails: loaded) })

        await store.send(.onAppear) { $0.form.phase = .loading }
        await store.receive(\.settingsResponse.success) {
            $0.form.phase = .loaded
            $0.form.loaded = loaded
            $0.form.draft = loaded
        }

        #expect(!store.state.isDirty)
    }

    @Test
    func aResponseWithoutThumbnailsMarksTheScreenUnavailable() async {
        let store = store(fetch: { SystemSettings() })

        await store.send(.onAppear) { $0.form.phase = .loading }
        await store.receive(\.settingsResponse.success) {
            $0.form.phase = .unavailable
        }
    }

    @Test
    func aLoadFailureIsTheFailedPhase() async {
        let store = store(fetch: { throw FilesClientError.offline })

        await store.send(.onAppear) { $0.form.phase = .loading }
        await store.receive(\.settingsResponse.failure) { $0.form.phase = .failed(L10n.Error.offline) }
    }

    @Test
    func reloadingKeepsAnEditInProgress() async {
        let store = store(
            state: loadedState(draft: ThumbnailSettings(quality: 30)),
            fetch: { SystemSettings(thumbnails: ThumbnailSettings(size: 400)) }
        )

        await store.send(.onAppear) { $0.form.phase = .loading }
        await store.receive(\.settingsResponse.success) {
            $0.form.phase = .loaded
            $0.form.loaded = ThumbnailSettings(size: 400)
        }

        #expect(store.state.form.draft == ThumbnailSettings(quality: 30))
    }

    @Test
    func aChangeMakesItDirtyAndSaveSendsTheObjectThenReSeeds() async {
        let echoed = ThumbnailSettings(isEnabled: true, size: 200, quality: 40, concurrency: 10)
        let store = store(state: loadedState(), update: { _ in echoed })

        await store.send(.qualityChanged(40)) { $0.form.draft.quality = 40 }
        #expect(store.state.isDirty)

        await store.send(.saveButtonTapped) { $0.form.phase = .saving }
        await store.receive(\.saveResponse.success) {
            $0.form.phase = .loaded
            $0.form.loaded = echoed
            $0.form.draft = echoed
        }
        await store.receive(.delegate(.saved))

        #expect(sent.value == [ThumbnailSettings(isEnabled: true, size: 200, quality: 40, concurrency: 10)])
        #expect(!store.state.isDirty)
    }

    @Test
    func savingIsOffUntilSomethingChanges() async {
        let store = store(state: loadedState())

        await store.send(.saveButtonTapped)

        #expect(!store.state.isSaveEnabled)
        #expect(sent.value.isEmpty)
    }

    @Test
    func theSwitchEditsTheDraftAndClearsAShownError() async {
        var state = loadedState()
        state.form.failure = .save("Nope")
        let store = store(state: state)

        await store.send(.enabledChanged(false)) {
            $0.form.draft.isEnabled = false
            $0.form.failure = nil
        }
        #expect(store.state.isDirty)
    }

    struct ClampCase: Sendable {
        let action: ThumbnailSettingsFeature.Action
        let expected: ThumbnailSettings
    }

    @Test(arguments: [
        ClampCase(action: .sizeChanged(5000), expected: ThumbnailSettings(size: 1024)),
        ClampCase(action: .sizeChanged(5), expected: ThumbnailSettings(size: 64)),
        ClampCase(action: .sizeChanged(300), expected: ThumbnailSettings(size: 300)),
        ClampCase(action: .qualityChanged(0), expected: ThumbnailSettings(quality: 1)),
        ClampCase(action: .qualityChanged(101), expected: ThumbnailSettings(quality: 100)),
        ClampCase(action: .concurrencyChanged(99), expected: ThumbnailSettings(concurrency: 50)),
        ClampCase(action: .concurrencyChanged(0), expected: ThumbnailSettings(concurrency: 1)),
    ])
    func numericChangesAreClampedToTheServerBounds(_ testCase: ClampCase) async {
        let store = store(state: loadedState())

        await store.send(testCase.action) { $0.form.draft = testCase.expected }
    }

    @Test
    func aSaveFailureSurfacesTheMessageAndKeepsTheDraft() async {
        let store = store(state: loadedState(draft: ThumbnailSettings(quality: 30)), update: { _ in
            throw FilesClientError.serverMessage(statusCode: 403, message: TestFailure.adminRequiredForSystemSettings)
        })

        await store.send(.saveButtonTapped) { $0.form.phase = .saving }
        await store.receive(\.saveResponse.failure) {
            $0.form.phase = .loaded
            $0.form.failure = .save(TestFailure.adminRequiredForSystemSettings)
        }

        #expect(store.state.form.draft == ThumbnailSettings(quality: 30))
        #expect(store.state.isDirty)
    }

    @Test
    func aSaveInFlightIgnoresAReloadAndALateLoadAnswer() async {
        var saving = loadedState()
        saving.form.phase = .saving
        let store = store(state: saving)

        await store.send(.onAppear)
        await store.send(.settingsResponse(.success(SystemSettings(thumbnails: ThumbnailSettings(size: 99)))))
        await store.send(.settingsResponse(.failure(.offline)))
    }

    @Test
    func aLaterLoadWithThumbnailsLeavesTheUnavailableState() async {
        var unavailable = ThumbnailSettingsFeature.State(serverURL: serverURL)
        unavailable.form.phase = .unavailable
        let store = store(state: unavailable)

        await store.send(.onAppear)
        await store.receive(\.settingsResponse.success) {
            $0.form.phase = .loaded
            $0.form.loaded = ThumbnailSettings()
        }
    }

    @Test
    func aFailedReloadKeepsTheNotAnAdminState() async {
        var unavailable = ThumbnailSettingsFeature.State(serverURL: serverURL)
        unavailable.form.phase = .unavailable
        let store = store(state: unavailable)

        await store.send(.settingsResponse(.failure(.offline)))
    }

    @Test
    func aFailedReloadOverEditsKeepsTheFormAndShowsTheMessage() async {
        let store = store(state: loadedState(draft: ThumbnailSettings(size: 123)))

        await store.send(.settingsResponse(.failure(.offline))) {
            $0.form.failure = .load(L10n.Error.offline)
        }
    }

    @Test
    func startingASaveCancelsALoadStillInFlight() async {
        let gate = AsyncGate()
        let store = TestStore(initialState: loadedState()) {
            ThumbnailSettingsFeature()
        } withDependencies: {
            $0.filesClient.fetchSystemSettings = { _ in
                try await gate.wait()
                return SystemSettings(thumbnails: ThumbnailSettings(size: 99))
            }
            $0.filesClient.updateThumbnailSettings = { _, settings in settings }
        }

        await store.send(.onAppear) { $0.form.phase = .loading }
        await store.send(.qualityChanged(40)) { $0.form.draft.quality = 40 }
        await store.send(.saveButtonTapped) { $0.form.phase = .saving }
        await store.receive(\.saveResponse.success) {
            $0.form.phase = .loaded
            $0.form.loaded = ThumbnailSettings(quality: 40)
            $0.form.draft = ThumbnailSettings(quality: 40)
        }
        await store.receive(.delegate(.saved))
        gate.open()
    }
}
