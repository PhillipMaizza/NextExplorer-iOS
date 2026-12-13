import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Localization
import NXTFoundation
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
        await store.send(.createButtonTapped)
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

        await store.send(.copyButtonTapped(field)) { $0.copied = field }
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

        await store.send(.copyButtonTapped(.shareLink)) { $0.copied = .shareLink }
        await clock.advance(by: .seconds(1))
        await store.send(.copyButtonTapped(.directLink)) { $0.copied = .directLink }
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

    @Test(arguments: [
        (CreateShareLinkFeature.CopiedField.shareLink, "\(TestHost.serverURLString)/share/TOK123"),
        (.directLink, "\(TestHost.serverURLString)/api/share/TOK123/file?mode=download"),
    ])
    func copyingAFieldPutsExactlyItsLinkOnThePasteboard(
        field: CreateShareLinkFeature.CopiedField,
        expected: String
    ) async {
        let clock = TestClock()
        let copied = LockIsolated<[String]>([])
        var state = makeState()
        state.step = .created(makeCreated())
        state.directLinkMode = .download
        let store = TestStore(initialState: state) {
            CreateShareLinkFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.pasteboard = PasteboardClient(copy: { text in copied.withValue { $0.append(text) } })
        }

        await store.send(.copyButtonTapped(field)) { $0.copied = field }
        await clock.advance(by: .seconds(CreateShareLinkFeature.copyFeedbackSeconds))
        await store.receive(.copyFeedbackExpired) { $0.copied = nil }
        #expect(copied.value == [expected])
    }

    @Test
    func theSummaryNamesTheChosenPeopleOrFallsBackToSpecificPeople() {
        var state = makeState()
        #expect(state.recipientNames == L10n.CreateShare.summarySpecificPeople)
        state.shareableUsers = [.janeDoeFixture, .jamieFixture]
        state.selectedUserIDs = [User.jamieFixture.id]
        #expect(state.recipients == [.jamieFixture])
        #expect(state.recipientNames == "Jamie")
        state.selectedUserIDs = [User.jamieFixture.id, User.janeDoeFixture.id]
        #expect(state.recipients == [.janeDoeFixture, .jamieFixture])
    }

    @Test
    func theSummaryShowsAnExpiryOnlyWhenTheCreatedLinkHasOne() {
        var state = makeState()
        #expect(state.expiryText == nil)
        state.step = .created(makeCreated())
        #expect(state.expiryText == nil)
        state.step = .created(makeCreated(expiresAt: now))
        #expect(state.expiryText?.contains("2023") == true)
        #expect(state.shareLinkText == "\(TestHost.serverURLString)/share/TOK123")
    }

    @Test(arguments: [(0.0, true), (60.0, true), (TimeInterval.day, false)])
    func theChipShowsTheTimeOnlyForALinkThatExpiresTheSameDay(offset: TimeInterval, showsTime: Bool) {
        let expiresAt = now.addingTimeInterval(offset)
        let share = makeCreated(expiresAt: expiresAt).share
        let dateOnly = expiresAt.formatted(date: .abbreviated, time: .omitted)

        let text = share.expiryChipText(now: now)

        #expect((text != dateOnly) == showsTime)
        #expect(makeCreated().share.expiryChipText(now: now) == nil)
    }
}
