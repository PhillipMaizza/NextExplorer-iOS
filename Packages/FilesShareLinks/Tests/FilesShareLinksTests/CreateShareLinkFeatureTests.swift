import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesShareLinks
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct CreateShareLinkFeatureTests {
    let serverURL = TestHost.serverURL
    let now = MockDate.date

    func makeState() -> CreateShareLinkFeature.State {
        CreateShareLinkFeature.State(
            serverURL: serverURL,
            itemName: TestFile.capitalReportPDF,
            itemPath: SampleName.documents,
            isDirectory: false,
            now: now
        )
    }

    func makeCreated(target: ShareTarget = .anyone, expiresAt: Date? = nil) -> CreatedShare {
        CreatedShare(
            share: Share(
                id: "s1", shareToken: "TOK123", ownerId: "me",
                sourcePath: TestPath.documentsReportPDF, isDirectory: false,
                accessMode: .readonly, sharingType: target, hasPassword: false, expiresAt: expiresAt,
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
                #expect(request.sourcePath == TestPath.documentsReportPDF)
                #expect(request.accessMode == .readonly)
                try await gate.wait()
                return created
            }
        }

        await store
            .send(.accessChoiceChanged(.viewOnly)) { $0.permissions.canDownload = false; $0.accessChoice = .viewOnly }
        await store.send(.createButtonTapped) { $0.step = .creating }
        gate.open()
        await store.receive(\.createResponse.success) {
            $0.step = .created(created)
            $0.$shareLinksRevision.withLock { $0 += 1 }
        }
    }

    // MARK: Error / guard paths

    @Test
    func aPastExpirationDateIsRejectedBeforeAnyRequest() async {
        var state = makeState()
        state.expiryPreset = .custom
        state.expiresAt = now.addingTimeInterval(-3600)

        let store = TestStore(initialState: state) {
            CreateShareLinkFeature()
        } withDependencies: {
            $0.date = .constant(now)
        }

        await store.send(.createButtonTapped) {
            $0.fieldError = .pastExpiration
            $0.refusedSubmits = 1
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

        await store.send(.createButtonTapped) {
            $0.fieldError = .passwordRequired
            $0.refusedSubmits = 1
        }
        await store.send(.passwordChanged(TestAccount.password)) {
            $0.password = TestAccount.password
            $0.fieldError = nil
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
        await store.send(.createButtonTapped)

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

        await store.send(.createButtonTapped) { $0.step = .creating }
        gate.open()
        await store.receive(\.createResponse.success) {
            $0.step = .created(created)
            $0.$shareLinksRevision.withLock { $0 += 1 }
        }
    }

    @Test("A password switched on and left blank before choosing specific users does not stop the share")
    func aBlankPasswordIsIgnoredForSpecificUsers() async {
        let jamie = User.jamieFixture
        let created = makeCreated(target: .users)
        var state = makeState()
        state.target = .users
        state.usersPhase = .loaded
        state.shareableUsers = [jamie]
        state.selectedUserIDs = [jamie.id]
        state.isPasswordEnabled = true
        let store = TestStore(initialState: state) {
            CreateShareLinkFeature()
        } withDependencies: {
            $0.date = .constant(now)
            $0.filesClient.createShareLink = { _, _ in created }
        }

        await store.send(.createButtonTapped) { $0.step = .creating }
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

        await store.send(.createButtonTapped) { $0.step = .creating }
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
            name: TestFile.capitalReportPDF,
            path: SampleName.documents,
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
                BrowseResult(items: [locked], access: BrowseTestSupport.fullAccess, path: SampleName.documents)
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
        calendar.timeZone = MockDate.utc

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
            $0.expiryPreset = .custom
            $0.expiresAt = now.addingTimeInterval(14 * 86_400)
        }
    }
}
