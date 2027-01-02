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
struct FFmpegSettingsFeatureTests {
    private typealias Store = TestStoreOf<FFmpegSettingsFeature>

    private let serverURL = SettingsTestSupport.serverURL
    private let fetchedURLs = LockIsolated<[URL]>([])
    private let patches = LockIsolated<[SystemSettingsPatch]>([])

    private func store(
        state: FFmpegSettingsFeature.State? = nil,
        settings: @escaping @Sendable () throws -> SystemSettings = { SystemSettings(ffmpeg: FFmpegSettings()) },
        update: @escaping @Sendable (SystemSettingsPatch) throws -> SystemSettings = { _ in SystemSettings() },
        tools: @escaping @Sendable () throws -> [ServerCapability] = { [] }
    ) -> Store {
        let fetchedURLs = fetchedURLs
        let patches = patches
        return TestStore(initialState: state ?? FFmpegSettingsFeature.State(serverURL: serverURL)) {
            FFmpegSettingsFeature()
        } withDependencies: {
            $0.filesClient.fetchSystemSettings = { url in
                fetchedURLs.withValue { $0.append(url) }
                return try settings()
            }
            $0.filesClient.fetchCapabilities = { _ in try tools() }
            $0.filesClient.updateSystemSettings = { _, patch in
                patches.withValue { $0.append(patch) }
                return try update(patch)
            }
        }
    }

    private func loadedState(_ ffmpeg: FFmpegSettings = FFmpegSettings()) -> FFmpegSettingsFeature.State {
        var state = FFmpegSettingsFeature.State(serverURL: serverURL)
        state.form.loaded = ffmpeg
        state.form.draft = ffmpeg
        state.form.phase = .loaded
        return state
    }

    // MARK: Loading

    @Test
    func loadingSeedsTheDraft() async {
        let ffmpeg = FFmpegSettings(ffmpegPath: TestPath.ffmpeg, ffprobePath: TestPath.ffprobe)
        let store = store(settings: { SystemSettings(ffmpeg: ffmpeg) })

        await store.send(.onAppear) { $0.form.phase = .loading }
        await store.receive(\.loadResponse.success) {
            $0.form.phase = .loaded
            $0.form.loaded = ffmpeg
            $0.form.draft = ffmpeg
        }
        await store.receive(\.capabilitiesResponse.success)

        #expect(!store.state.isDirty)
        #expect(fetchedURLs.value == [serverURL])
    }

    @Test("The settings load even when the installed versions cannot be read")
    func unreadableVersionsLeaveTheSettings() async {
        let store = store(tools: { throw FilesClientError.offline })

        await store.send(.onAppear) { $0.form.phase = .loading }
        await store.receive(\.loadResponse.success) { $0.form.phase = .loaded
            $0.form.loaded = FFmpegSettings()
            $0.form.draft = FFmpegSettings()
        }
        await store.receive(\.capabilitiesResponse.failure)
    }

    @Test
    func theDetectedVersionComesFromTheServerCapabilities() async {
        let tools = [
            ServerCapability(name: "ffmpeg", isAvailable: true, version: "7.1"),
            ServerCapability(name: "ffprobe", isAvailable: false, version: "6.0"),
        ]
        let store = store(tools: { tools })

        await store.send(.onAppear) { $0.form.phase = .loading }
        await store.receive(\.loadResponse.success) {
            $0.form.phase = .loaded
            $0.form.loaded = FFmpegSettings()
        }
        await store.receive(\.capabilitiesResponse.success) { $0.tools = tools }

        #expect(store.state.detectedVersion(of: "ffmpeg") == "7.1")
        #expect(store.state.detectedVersion(of: "ffprobe") == nil)
    }

    @Test(arguments: [
        (SettingsFormPhase.loaded, true),
        (.saving, true),
        (.unavailable, false),
        (.failed(L10n.Error.offline), false),
    ])
    func theFormShowsOnlyWhenTheServerAnswered(phase: SettingsFormPhase, showsForm: Bool) {
        var state = FFmpegSettingsFeature.State(serverURL: serverURL)
        state.form.phase = phase

        #expect(state.form.showsForm == showsForm)
    }

    @Test
    func aNonAdminResponseIsUnavailable() async {
        let store = store(settings: { SystemSettings() })

        await store.send(.onAppear) { $0.form.phase = .loading }
        await store.receive(\.loadResponse.success) {
            $0.form.phase = .unavailable
        }
        await store.receive(\.capabilitiesResponse.success)
    }

    @Test
    func aLoadFailureIsTheFailedPhase() async {
        let store = store(settings: { throw FilesClientError.offline })

        await store.send(.onAppear) { $0.form.phase = .loading }
        await store.receive(\.loadResponse.failure) { $0.form.phase = .failed(L10n.Error.offline) }
        await store.receive(\.capabilitiesResponse.success)
    }

    @Test
    func aReloadFailureKeepsTheFormAndShowsTheMessage() async {
        let store = store(
            state: loadedState(FFmpegSettings(ffmpegPath: "/a")),
            settings: { throw FilesClientError.timedOut }
        )

        await store.send(.onAppear)
        await store.receive(\.loadResponse.failure) { $0.form.failure = .load(L10n.Error.timedOut) }
        await store.receive(\.capabilitiesResponse.success)
    }

    @Test
    func reloadingKeepsAnEditInProgress() async {
        var state = loadedState()
        state.form.draft.ffmpegPath = "/typed"
        let store = store(state: state, settings: { SystemSettings(ffmpeg: FFmpegSettings(ffprobePath: "/server")) })

        await store.send(.onAppear)
        await store.receive(\.loadResponse.success) {
            $0.form.loaded = FFmpegSettings(ffprobePath: "/server")
        }
        await store.receive(\.capabilitiesResponse.success)

        #expect(store.state.form.draft == FFmpegSettings(ffmpegPath: "/typed"))
    }

    @Test
    func nothingReloadsWhileASaveIsInFlight() async {
        var state = loadedState()
        state.form.phase = .saving
        let store = store(state: state)

        await store.send(.onAppear)
        await store.send(.loadResponse(.success(SystemSettings(ffmpeg: FFmpegSettings(ffmpegPath: "/stale")))))

        #expect(fetchedURLs.value.isEmpty)
    }

    // MARK: Typing

    @Test
    func pathsAreKeptAsTypedAndTrimmedWhenSent() async {
        let store = store(state: loadedState())

        await store.send(.ffmpegPathChanged("  /usr/bin/ffmpeg ")) { $0.form.draft.ffmpegPath = "  /usr/bin/ffmpeg " }
        await store.send(.ffprobePathChanged("\t/usr/bin/ffprobe")) { $0.form.draft.ffprobePath = "\t/usr/bin/ffprobe" }

        #expect(store.state.trimmedDraft == FFmpegSettings(
            ffmpegPath: TestPath.ffmpeg,
            ffprobePath: TestPath.ffprobe
        ))
    }

    @Test
    func typingClearsAShownError() async {
        var state = loadedState()
        state.form.failure = .save("Both paths must be absolute.")
        let store = store(state: state)

        await store.send(.ffprobePathChanged("/p")) {
            $0.form.draft.ffprobePath = "/p"
            $0.form.failure = nil
        }
    }

    @Test(arguments: ["ffmpeg", "bin/ffmpeg", "./ffmpeg"])
    func aRelativePathIsInvalidAndCannotBeSaved(path: String) async {
        let store = store(state: loadedState())

        await store.send(.ffmpegPathChanged(path)) { $0.form.draft.ffmpegPath = path }
        await store.send(.saveButtonTapped)

        #expect(!store.state.isValid)
        #expect(!store.state.isSaveEnabled)
        #expect(patches.value.isEmpty)
    }

    @Test
    func emptyPathsAreValidSoAnOverrideCanBeCleared() async {
        let store = store(state: loadedState(FFmpegSettings(ffmpegPath: TestPath.ffmpeg)))

        await store.send(.ffmpegPathChanged("")) { $0.form.draft.ffmpegPath = "" }

        #expect(store.state.isValid)
        #expect(store.state.isSaveEnabled)
    }

    // MARK: Saving

    @Test
    func savingSendsOnlyTheChangedPathAndAdoptsTheEcho() async {
        let echoed = FFmpegSettings(ffmpegPath: TestPath.optFFmpeg, ffprobePath: "")
        let store = store(state: loadedState(), update: { _ in SystemSettings(ffmpeg: echoed) })

        await store.send(.ffmpegPathChanged(TestPath.optFFmpeg)) { $0.form.draft.ffmpegPath = TestPath.optFFmpeg }
        await store.send(.saveButtonTapped) { $0.form.phase = .saving }
        await store.receive(\.saveResponse.success) {
            $0.form.phase = .loaded
            $0.form.loaded = echoed
            $0.form.draft = echoed
        }
        await store.receive(.delegate(.saved))

        #expect(patches.value.map(\.ffmpeg) == [SystemSettingsPatch.FFmpegPatch(ffmpegPath: TestPath.optFFmpeg)])
        #expect(patches.value.map(\.uploads) == [nil])
        #expect(!store.state.isDirty)
    }

    @Test
    func savingIsOffUntilSomethingChanges() async {
        let store = store(state: loadedState(FFmpegSettings(ffmpegPath: "/a")))

        await store.send(.saveButtonTapped)

        #expect(!store.state.isSaveEnabled)
        #expect(patches.value.isEmpty)
    }

    @Test
    func aFailedSaveKeepsTheDraftAndShowsTheMessage() async {
        let store = store(state: loadedState(), update: { _ in
            throw FilesClientError.serverMessage(statusCode: 400, message: "Both paths must be absolute.")
        })

        await store.send(.ffmpegPathChanged("/a")) { $0.form.draft.ffmpegPath = "/a" }
        await store.send(.saveButtonTapped) { $0.form.phase = .saving }
        await store.receive(\.saveResponse.failure) {
            $0.form.phase = .loaded
            $0.form.failure = .save("Both paths must be absolute.")
        }

        #expect(store.state.isDirty)
    }

    @Test
    func anEchoWithoutFFmpegIsAFailedSave() async {
        let store = store(state: loadedState(), update: { _ in SystemSettings() })

        await store.send(.ffmpegPathChanged("/a")) { $0.form.draft.ffmpegPath = "/a" }
        await store.send(.saveButtonTapped) { $0.form.phase = .saving }
        await store.receive(\.saveResponse.failure) {
            $0.form.phase = .loaded
            $0.form.failure = .save(L10n.Error.decoding)
        }
    }

    // MARK: Derived state

    struct TrimCase: Sendable {
        let draft: FFmpegSettings
        let trimmed: FFmpegSettings
    }

    @Test(arguments: [
        TrimCase(
            draft: FFmpegSettings(ffmpegPath: "  /usr/bin/ffmpeg ", ffprobePath: ""),
            trimmed: FFmpegSettings(ffmpegPath: TestPath.ffmpeg, ffprobePath: "")
        ),
        TrimCase(
            draft: FFmpegSettings(ffmpegPath: "/a", ffprobePath: "\t/b\t"),
            trimmed: FFmpegSettings(ffmpegPath: "/a", ffprobePath: "/b")
        ),
        TrimCase(
            draft: FFmpegSettings(ffmpegPath: " /opt/my tools/ffmpeg", ffprobePath: ""),
            trimmed: FFmpegSettings(ffmpegPath: "/opt/my tools/ffmpeg", ffprobePath: "")
        ),
    ])
    func spacesAroundAPathAreTrimmedOnlyWhenItIsSent(_ testCase: TrimCase) {
        var state = loadedState()
        state.form.draft = testCase.draft

        #expect(state.trimmedDraft == testCase.trimmed)
        #expect(state.isDirty)
        #expect(state.isSaveEnabled)
    }

    struct PatchCase: Sendable {
        let loaded: FFmpegSettings
        let draft: FFmpegSettings
        let patch: SystemSettingsPatch.FFmpegPatch
    }

    @Test(arguments: [
        PatchCase(
            loaded: FFmpegSettings(ffmpegPath: "/gone/ffmpeg", ffprobePath: TestPath.ffprobe),
            draft: FFmpegSettings(ffmpegPath: "/gone/ffmpeg", ffprobePath: "/opt/ffprobe"),
            patch: SystemSettingsPatch.FFmpegPatch(ffprobePath: "/opt/ffprobe")
        ),
        PatchCase(
            loaded: FFmpegSettings(ffmpegPath: TestPath.ffmpeg, ffprobePath: ""),
            draft: FFmpegSettings(ffmpegPath: "", ffprobePath: ""),
            patch: SystemSettingsPatch.FFmpegPatch(ffmpegPath: "")
        ),
    ])
    func onlyTheChangedPathIsSent(_ testCase: PatchCase) {
        var state = loadedState(testCase.loaded)
        state.form.draft = testCase.draft

        #expect(state.patch == testCase.patch)
    }
}
