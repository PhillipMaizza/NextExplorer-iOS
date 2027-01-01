import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesPreview
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct OfficeEditorFeatureTests {
    private typealias State = OfficeEditorFeature.State

    enum Call: Hashable, Sendable {
        case open(OfficeEditorMode, OfficeEditorTheme)
        case heartbeat(String)
        case forceSave(String, OfficeSaveReason)
        case end(String)
    }

    private let clock = TestClock()
    private let calls = LockIsolated<[Call]>([])
    private let serverURL = URL(string: TestHost.serverURLString)!
    private let item = FileItem(
        name: TestFile.letter,
        path: SampleName.documents,
        dateModified: MockDate.date,
        size: 4096,
        kind: TestKind.word
    )

    private nonisolated static func launch(sessionID: String?) -> OfficeLaunch {
        OfficeLaunch(
            documentServerURL: URL(string: Constants.documentServer)!,
            config: Data(Constants.config.utf8),
            sessionID: sessionID
        )
    }

    private func makeStore(
        _ state: State? = nil,
        open: @escaping @Sendable () throws -> OfficeLaunch
    ) -> TestStoreOf<OfficeEditorFeature> {
        let calls = calls
        return TestStore(initialState: state ?? State(item: item, serverURL: serverURL)) {
            OfficeEditorFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.filesClient.openOfficeDocument = { _, _, mode, theme in
                calls.withValue { $0.append(.open(mode, theme)) }
                return try open()
            }
            $0.filesClient.heartbeatOfficeSession = { _, _, session in
                calls.withValue { $0.append(.heartbeat(session)) }
            }
            $0.filesClient.forceSaveOfficeDocument = { _, _, session, reason in
                calls.withValue { $0.append(.forceSave(session, reason)) }
            }
            $0.filesClient.endOfficeSession = { _, _, session in
                calls.withValue { $0.append(.end(session)) }
            }
        }
    }

    private func loaded(sessionID: String?) -> State {
        var state = State(item: item, serverURL: serverURL)
        state.launch = Self.launch(sessionID: sessionID)
        state.phase = .loaded
        return state
    }

    @Test("Opening asks for an edit session in the screen's theme")
    func opensForEditingInTheme() async {
        let launch = Self.launch(sessionID: Constants.session)
        let store = makeStore { launch }

        await store.send(.task(.dark)) {
            $0.theme = .dark
            $0.phase = .loading
        }
        await store.receive(\.launchResponse.success) {
            $0.launch = launch
            $0.phase = .loaded
        }
        #expect(calls.value == [.open(.edit, .dark)])
    }

    @Test("Offline hands the file back to the preview")
    func offlineFallsBack() async {
        let store = makeStore { throw FilesClientError.offline }

        await store.send(.task(.light)) {
            $0.phase = .loading
        }
        await store.receive(\.launchResponse.failure)
        await store.receive(.delegate(.unavailableOffline))
    }

    @Test("The editor beats every minute once ready, and Done saves, ends the session, then closes")
    func heartbeatThenClose() async {
        let store = makeStore(loaded(sessionID: Constants.session)) { Self.launch(sessionID: Constants.session) }

        await store.send(.editor(.ready))
        await clock.advance(by: OfficeEditorFeature.Timing.heartbeat)
        #expect(calls.value == [.heartbeat(Constants.session), .heartbeat(Constants.session)])

        await store.send(.closeButtonTapped) {
            $0.isClosing = true
        }
        await clock.advance(by: OfficeEditorFeature.Timing.closeFlush)
        await store.receive(.delegate(.closed))
        #expect(calls.value.suffix(2) == [.forceSave(Constants.session, .close), .end(Constants.session)])
    }

    @Test("A saved change asks the server to store it once typing settles")
    func savedChangeForcesSave() async {
        let store = makeStore(loaded(sessionID: Constants.session)) { Self.launch(sessionID: Constants.session) }

        await store.send(.editor(.documentStateChanged(isModified: true))) {
            $0.saveState = .saving
        }
        await store.send(.editor(.documentStateChanged(isModified: false)))
        await clock.advance(by: OfficeEditorFeature.Timing.autoSave)
        await store.receive(\.autoSaveResponse) { $0.saveState = .saved }
        #expect(calls.value == [.forceSave(Constants.session, .auto)])
    }

    @Test("A save the server did not take is never shown as saved")
    func aRefusedSaveShows() async {
        let store = makeStore(loaded(sessionID: Constants.session)) { Self.launch(sessionID: Constants.session) }
        store.dependencies.filesClient.forceSaveOfficeDocument = { _, _, _, _ in throw FilesClientError.offline }

        await store.send(.editor(.documentStateChanged(isModified: true))) { $0.saveState = .saving }
        await store.send(.editor(.documentStateChanged(isModified: false)))
        await clock.advance(by: OfficeEditorFeature.Timing.autoSave)
        await store.receive(\.autoSaveResponse) { $0.saveState = .failed }
    }

    @Test("Editing a new document takes its creation off the undo list")
    func editingForgetsTheCreationOfTheDocument() async {
        @Shared(.inMemory(FileUndoEntry.sharedKey)) var undoStack: [FileUndoEntry] = []
        $undoStack.withLock { $0 = [FileUndoEntry(.madeNew(item))] }
        var initial = State(item: item, serverURL: serverURL)
        initial.launch = Self.launch(sessionID: Constants.session)
        initial.phase = .loaded
        let store = makeStore(initial) { Self.launch(sessionID: Constants.session) }

        await store.send(.editor(.documentStateChanged(isModified: true))) { $0.saveState = .saving }

        #expect(undoStack.isEmpty)
    }

    @Test("Closing before the pending save drops it for the closing save")
    func closeReplacesPendingSave() async {
        let store = makeStore(loaded(sessionID: Constants.session)) { Self.launch(sessionID: Constants.session) }

        await store.send(.editor(.documentStateChanged(isModified: false)))
        await store.send(.closeButtonTapped) {
            $0.isClosing = true
        }
        await clock.advance(by: OfficeEditorFeature.Timing.autoSave)
        await store.receive(.delegate(.closed))
        #expect(calls.value == [.forceSave(Constants.session, .close), .end(Constants.session)])
    }

    @Test("View only has no session: nothing to beat or save, closing is immediate")
    func viewOnlyClosesAtOnce() async {
        let store = makeStore(loaded(sessionID: nil)) { Self.launch(sessionID: nil) }

        await store.send(.editor(.ready))
        await store.send(.editor(.documentStateChanged(isModified: false)))
        await store.send(.closeButtonTapped) {
            $0.isClosing = true
        }
        await store.receive(.delegate(.closed))
        #expect(calls.value.isEmpty)
        #expect(store.state.isViewOnly)
    }

    @Test("A newer version on the server ends this session and opens the file again")
    func outdatedReopens() async {
        let fresh = Self.launch(sessionID: Constants.nextSession)
        let store = makeStore(loaded(sessionID: Constants.session)) { fresh }

        await store.send(.editor(.outdatedVersion)) {
            $0.launch = nil
            $0.phase = .loading
        }
        await store.receive(\.launchResponse.success) {
            $0.launch = fresh
            $0.phase = .loaded
        }
        #expect(Set(calls.value) == [.end(Constants.session), .open(.edit, .light)])
    }

    @Test("An editor that cannot load ends its session and offers Retry, which opens the file again")
    func aFailedEditorOffersRetry() async {
        let fresh = Self.launch(sessionID: Constants.nextSession)
        let store = makeStore(loaded(sessionID: Constants.session)) { fresh }

        await store.send(.editor(.failed)) {
            $0.launch = nil
            $0.phase = .failed(L10n.Error.network)
        }
        await store.send(.retryButtonTapped) { $0.phase = .loading }
        await store.receive(\.launchResponse.success) {
            $0.launch = fresh
            $0.phase = .loaded
        }
        #expect(Set(calls.value) == [.end(Constants.session), .open(.edit, .light)])
    }

    @Test("A failure while the editor closes changes nothing")
    func aFailureWhileClosingIsIgnored() async {
        var state = loaded(sessionID: Constants.session)
        state.isClosing = true
        let store = makeStore(state) { throw FilesClientError.offline }

        await store.send(.editor(.failed))
        #expect(calls.value.isEmpty)
    }

    @Test("The title bar says view only, or how saving is going, once the editor has launched", arguments: [
        (false, String?.none, OfficeEditorFeature.SaveState.saved, String?.none),
        (true, nil, .saving, L10n.OfficeEditor.viewOnly),
        (true, Constants.session, .saved, L10n.OfficeEditor.saved),
        (true, Constants.session, .saving, L10n.OfficeEditor.saving),
        (true, Constants.session, .failed, L10n.Common.saveFailedTitle),
    ])
    func statusSubtitle(
        isLaunched: Bool,
        sessionID: String?,
        saveState: OfficeEditorFeature.SaveState,
        expected: String?
    ) {
        var state = State(item: item, serverURL: serverURL)
        state.launch = isLaunched ? Self.launch(sessionID: sessionID) : nil
        state.saveState = saveState
        #expect(state.statusSubtitle == expected)
    }
}

private enum Constants {
    static let session = TestSession.firstID
    static let nextSession = "session-2"
    static let documentServer = TestHost.office
    static let config = "signed-config"
}

extension OfficeEditorFeatureTests {
    @Test("Going to the background saves the open document so nothing is lost if the app is suspended")
    func backgroundingForceSavesTheSession() async {
        let store = makeStore(loaded(sessionID: Constants.session)) { Self.launch(sessionID: Constants.session) }

        await store.send(.backgrounded).finish()

        #expect(calls.value == [.forceSave(Constants.session, .auto)])
    }

    @Test("Going to the background with no session open saves nothing")
    func backgroundingWithoutASessionDoesNothing() async {
        let store = makeStore(loaded(sessionID: nil)) { Self.launch(sessionID: nil) }

        await store.send(.backgrounded)

        #expect(calls.value.isEmpty)
    }
}

extension OfficeEditorFeatureTests {
    @Test("A launch that fails shows the server's message instead of an editor")
    func aFailedLaunchShowsTheMessage() async {
        let error = FilesClientError.server(statusCode: 500)
        var state = State(item: item, serverURL: serverURL)
        state.phase = .loading
        let store = makeStore(state) { throw error }

        await store.send(.launchResponse(.failure(error))) { $0.phase = .failed(error.userMessage) }
        #expect(calls.value.isEmpty)
    }
}
