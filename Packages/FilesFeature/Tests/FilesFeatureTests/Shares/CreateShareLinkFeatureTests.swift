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
struct CreateShareLinkFeatureTests {
    private let serverURL = TestHost.serverURL
    private let now = MockDate.date

    private func makeState() -> CreateShareLinkFeature.State {
        CreateShareLinkFeature.State(
            serverURL: serverURL,
            itemName: FilesFeatureTestValue.reportName,
            itemPath: TestFolder.documents,
            isDirectory: false,
            now: now
        )
    }

    private func makeCreated(target: ShareTarget = .anyone) -> CreatedShare {
        CreatedShare(
            share: Share(
                id: "s1", shareToken: "TOK123", ownerId: "me",
                sourcePath: "Documents/Report.pdf", isDirectory: false,
                accessMode: .readonly, sharingType: target, hasPassword: false,
                createdAt: now, updatedAt: now
            ),
            shareUrl: URL(string: "http://proxy.internal/share/TOK123")!,
            directFileUrl: URL(string: "http://proxy.internal/api/share/TOK123/file")!
        )
    }

    // MARK: Happy path

    @Test
    func creatingASharePutsTheResultIntoTheCreatedPhase() async {
        let created = makeCreated()
        let gate = AsyncGate()
        let store = TestStore(initialState: makeState()) {
            CreateShareLinkFeature()
        } withDependencies: {
            $0.date = .constant(now)
            $0.filesClient.createShareLink = { url, request in
                #expect(url == serverURL)
                #expect(request.sourcePath == "Documents/Report.pdf")
                #expect(request.accessMode == .readonly)
                try await gate.wait()
                return created
            }
        }

        await store
            .send(.accessChoiceChanged(.viewOnly)) { $0.permissions.canDownload = false; $0.accessChoice = .viewOnly }
        await store.send(.createTapped) { $0.step = .creating }
        gate.open()
        await store.receive(\.createResponse.success) {
            $0.step = .created(created)
            $0.$shareLinksRevision.withLock { $0 += 1 }
        }
    }

    @Test
    func fieldChangesUpdateState() async {
        let store = TestStore(initialState: makeState()) { CreateShareLinkFeature() }

        await store.send(.labelChanged("Bills")) { $0.label = "Bills" }
        await store.send(.accessChoiceChanged(.canEdit)) { $0.accessChoice = .canEdit }
        await store.send(.passwordEnabledChanged(true)) { $0.isPasswordEnabled = true }
        await store.send(.passwordChanged(TestAccount.password)) { $0.password = TestAccount.password }
        await store.send(.expiryEnabledChanged(true)) {
            $0.isExpiryEnabled = true
            $0.hasTouchedExpiry = true
        }
        await store.send(.directLinkModeChanged(.raw)) { $0.directLinkMode = .raw }
    }

    // MARK: Error / guard paths

    @Test
    func aPastExpirationDateIsRejectedBeforeAnyRequest() async {
        var state = makeState()
        state.isExpiryEnabled = true
        state.expiresAt = now.addingTimeInterval(-3600)

        let store = TestStore(initialState: state) {
            CreateShareLinkFeature()
        } withDependencies: {
            $0.date = .constant(now)
        }

        await store.send(.createTapped) {
            $0.errorMessage = L10n.CreateShare.errorPastExpiration
        }
    }

    @Test
    func passwordProtectionOnButBlankIsRejectedBeforeAnyRequest() async {
        var state = makeState()
        state.isPasswordEnabled = true
        state.password = ""

        let store = TestStore(initialState: state) {
            CreateShareLinkFeature()
        } withDependencies: {
            $0.date = .constant(now)
        }

        await store.send(.createTapped) {
            $0.errorMessage = L10n.CreateShare.errorPasswordRequired
        }
        await store.send(.passwordChanged(TestAccount.password)) {
            $0.password = TestAccount.password
            $0.errorMessage = nil
        }
    }

    @Test
    func choosingSpecificUsersLoadsUsersAndBlocksCreationUntilOneIsPicked() async {
        let jamie = User.jamieFixture
        let store = TestStore(initialState: makeState()) {
            CreateShareLinkFeature()
        } withDependencies: {
            $0.date = .constant(now)
            $0.filesClient.shareableUsers = { _ in [jamie] }
        }

        await store.send(.targetChanged(.users)) {
            $0.target = .users
            $0.permissions.showsVersions = true
            $0.permissions.canDownloadVersions = true
            $0.usersPhase = .loading
        }
        await store.receive(\.shareableUsersResponse.success) {
            $0.usersPhase = .loaded
            $0.shareableUsers = [jamie]
        }
        #expect(store.state.isCreateEnabled == false)
        // No effect, no state change while nothing is selected.
        await store.send(.createTapped)

        await store.send(.userToggled(jamie.id)) { $0.selectedUserIDs = [jamie.id] }
        #expect(store.state.isCreateEnabled == true)
    }

    @Test("Specific users are sent, and a password typed before switching to them is not: passwords guard links only")
    func specificUsersAreSentInTheCreateRequest() async {
        let jamie = User.jamieFixture
        let created = makeCreated(target: .users)
        var state = makeState()
        state.target = .users
        state.usersPhase = .loaded
        state.shareableUsers = [jamie]
        state.selectedUserIDs = [jamie.id]
        state.isPasswordEnabled = true
        state.password = TestAccount.password

        let gate = AsyncGate()
        let store = TestStore(initialState: state) {
            CreateShareLinkFeature()
        } withDependencies: {
            $0.date = .constant(now)
            $0.filesClient.createShareLink = { _, request in
                #expect(request.target == .users)
                #expect(request.userIds == ["u2"])
                #expect(request.password == nil)
                try await gate.wait()
                return created
            }
        }

        await store.send(.createTapped) { $0.step = .creating }
        gate.open()
        await store.receive(\.createResponse.success) {
            $0.step = .created(created)
            $0.$shareLinksRevision.withLock { $0 += 1 }
        }
    }

    @Test
    func aServerFailureSurfacesAReadableMessage() async {
        let store = TestStore(initialState: makeState()) {
            CreateShareLinkFeature()
        } withDependencies: {
            $0.date = .constant(now)
            $0.filesClient.createShareLink = { _, _ in throw FilesClientError.server(statusCode: 400) }
        }

        await store.send(.createTapped) { $0.step = .creating }
        await store.receive(\.createResponse.failure) {
            $0.step = .form
            $0.errorMessage = FilesClientError.server(statusCode: 400).userMessage
        }
    }

    // MARK: Default expiration

    @Test
    func aHitFromAnotherFolderLearnsItIsReadOnlyAndDropsEditing() async {
        var state = makeState()
        state.shouldCheckWritability = true
        state.accessChoice = .canEdit
        let locked = FileItem(
            name: FilesFeatureTestValue.reportName,
            path: TestFolder.documents,
            dateModified: now,
            size: 1,
            kind: TestKind.pdf,
            readOnly: "access"
        )
        let store = TestStore(initialState: state) {
            CreateShareLinkFeature()
        } withDependencies: {
            $0.filesClient.fetchPreferences = { _ in UserPreferences() }
            $0.filesClient.browse = { _, _ in
                BrowseResult(items: [locked], access: BrowseTestSupport.fullAccess, path: TestFolder.documents)
            }
        }

        await store.send(.onAppear)
        await store.receive(\.preferencesResponse)
        await store.receive(\.writabilityResponse) {
            $0.isWritable = false
            $0.accessChoice = .canDownload
            $0.permissions = ShareAccessChoice.canDownload.applied(to: state.permissions, from: .canEdit)
        }
    }

    @Test(
        "A folder is asked about itself: a volume at the top can be shared for editing though the top is not writable"
    )
    func aFolderLearnsItsOwnWritability() async {
        let asked = LockIsolated<[String]>([])
        let store = TestStore(initialState: CreateShareLinkFeature.State(
            serverURL: serverURL,
            itemName: TestFolder.files,
            itemPath: "",
            isDirectory: true,
            isWritable: false,
            shouldCheckWritability: true,
            now: now
        )) {
            CreateShareLinkFeature()
        } withDependencies: {
            $0.filesClient.fetchPreferences = { _ in UserPreferences() }
            $0.filesClient.browse = { _, path in
                asked.withValue { $0.append(path) }
                return BrowseResult(items: [], access: BrowseTestSupport.fullAccess, path: path)
            }
        }

        await store.send(.onAppear)
        await store.receive(\.preferencesResponse)
        await store.receive(\.writabilityResponse) {
            $0.isWritable = true
        }
        #expect(asked.value == [TestFolder.files])
    }

    @Test
    func onAppearAppliesTheUsersDefaultShareExpiration() async {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!

        let store = TestStore(initialState: makeState()) {
            CreateShareLinkFeature()
        } withDependencies: {
            $0.date = .constant(now)
            $0.calendar = calendar
            $0.filesClient.fetchPreferences = { _ in
                UserPreferences(defaultShareExpiration: .init(value: 2, unit: .weeks))
            }
        }

        await store.send(.onAppear)
        await store.receive(\.preferencesResponse) {
            $0.isExpiryEnabled = true
            $0.expiresAt = now.addingTimeInterval(14 * 86_400)
        }
    }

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
