import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

extension CreateShareLinkFeatureTests {
    @Test
    func onAppearLeavesExpiryOffWhenTheUserHasNoDefault() async {
        let store = TestStore(initialState: makeState()) {
            CreateShareLinkFeature()
        } withDependencies: {
            $0.date = .constant(now)
            $0.filesClient.fetchPreferences = { _ in UserPreferences() }
        }

        await store.send(.onAppear)
        await store.receive(\.preferencesResponse)
        #expect(!store.state.isExpiryEnabled)
    }

    @Test
    func aLateArrivingDefaultDoesNotOverrideAManualExpiryChoice() async {
        let store = TestStore(initialState: makeState()) {
            CreateShareLinkFeature()
        } withDependencies: {
            $0.date = .constant(now)
            $0.filesClient.fetchPreferences = { _ in
                UserPreferences(defaultShareExpiration: .init(value: 1, unit: .months))
            }
        }

        await store.send(.expiryEnabledChanged(false)) {
            $0.isExpiryEnabled = false
            $0.hasTouchedExpiry = true
        }
        await store.send(.onAppear)
        await store.receive(\.preferencesResponse)
        #expect(!store.state.isExpiryEnabled)
    }

    @Test
    func aMadeLinkIsNeverMadeAgain() async {
        var state = makeState()
        state.step = .created(makeCreated())
        let store = TestStore(initialState: state) { CreateShareLinkFeature() }
        #expect(!store.state.isCreateEnabled)
        await store.send(.createTapped)
    }

    @Test
    func linksUseTheAccountServerRatherThanTheHostTheServerSawBehindAProxy() {
        var state = makeState()
        state.step = .created(makeCreated())
        #expect(state.shareLink?.absoluteString == "\(TestHost.serverURLString)/share/TOK123")
    }

    @Test(arguments: [CreateShareLinkFeature.CopiedField.shareLink, .directLink])
    func copyFeedbackShowsThenClearsAfterItsDelay(_ field: CreateShareLinkFeature.CopiedField) async {
        let clock = TestClock()
        var state = makeState()
        state.step = .created(makeCreated())
        let store = TestStore(initialState: state) {
            CreateShareLinkFeature()
        } withDependencies: {
            $0.continuousClock = clock
        }

        await store.send(.copyTapped(field)) { $0.copied = field }
        await clock.advance(by: .seconds(CreateShareLinkFeature.copyFeedbackSeconds))
        await store.receive(.copyFeedbackExpired) { $0.copied = nil }
    }

    @Test
    func copyingTheOtherFieldKeepsItsOwnFullDelay() async {
        let clock = TestClock()
        let store = TestStore(initialState: makeState()) {
            CreateShareLinkFeature()
        } withDependencies: {
            $0.continuousClock = clock
        }

        await store.send(.copyTapped(.shareLink)) { $0.copied = .shareLink }
        await clock.advance(by: .seconds(1))
        await store.send(.copyTapped(.directLink)) { $0.copied = .directLink }
        await clock.advance(by: .seconds(CreateShareLinkFeature.copyFeedbackSeconds))
        await store.receive(.copyFeedbackExpired) { $0.copied = nil }
    }

    @Test
    func directLinkAppendsTheModeQuery() {
        var state = makeState()
        state.step = .created(makeCreated())
        state.directLinkMode = .download
        #expect(state.directLink?.absoluteString == "\(TestHost.serverURLString)/api/share/TOK123/file?mode=download")
        state.directLinkMode = .auto
        #expect(state.directLink?.absoluteString == "\(TestHost.serverURLString)/api/share/TOK123/file")
    }

    @Test(arguments: [
        (true, nil as String?, true),
        (true, "access", false),
        (false, nil, false),
    ])
    func aLinkMayEditOnlyWhatTheServerLetsBeWritten(folderCanWrite: Bool, readOnly: String?, isWritable: Bool) {
        var state = BrowseFeature.State(serverURL: serverURL, directoryPath: TestFolder.docs, title: TestFolder.docs)
        state.access = folderCanWrite ? BrowseTestSupport.fullAccess : BrowseTestSupport.readOnlyAccess
        let item = FileItem(
            name: TestFolder.archive,
            path: TestFolder.docs,
            dateModified: now,
            size: 0,
            kind: FileItem.directoryKind,
            readOnly: readOnly
        )
        #expect(state.isWritable(item) == isWritable)
    }
}
