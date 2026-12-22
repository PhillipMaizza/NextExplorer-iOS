import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesShareLinks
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
            $0.hasTouchedExpiry = true
        }
        await store.send(.onAppear)
        await store.receive(\.preferencesResponse)
        #expect(!store.state.isExpiryEnabled)
    }

    @Test
    func aPresetSetsItsDateAndCustomKeepsIt() async throws {
        let calendar = Calendar(identifier: .gregorian)
        let tomorrow = try #require(calendar.date(byAdding: .day, value: 1, to: now))
        let store = TestStore(initialState: makeState()) {
            CreateShareLinkFeature()
        } withDependencies: {
            $0.date = .constant(now)
            $0.calendar = calendar
        }

        await store.send(.expiryPresetButtonTapped(.day)) {
            $0.expiryPreset = .day
            $0.expiresAt = tomorrow
            $0.hasTouchedExpiry = true
        }
        let picked = tomorrow.addingTimeInterval(.day)
        await store.send(.expiresAtChanged(picked)) {
            $0.expiresAt = picked
            $0.expiryPreset = .custom
        }
        await store.send(.expiryPresetButtonTapped(.custom))
        #expect(store.state.isExpiryEnabled)
        await store.send(.expiryPresetButtonTapped(.never)) { $0.expiryPreset = .never }
        #expect(!store.state.isExpiryEnabled)
        await store.send(.expiryEnabledChanged(true)) { $0.expiryPreset = .custom }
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
        #expect(state.expiryDetailText == nil)
        state.step = .created(makeCreated())
        #expect(state.expiryDetailText == nil)
        state.step = .created(makeCreated(expiresAt: now))
        #expect(state.expiryDetailText != nil)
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
