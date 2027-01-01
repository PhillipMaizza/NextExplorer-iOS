import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesPermissions
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct PermissionsFeatureTests {
    typealias Store = TestStoreOf<PermissionsFeature>

    struct ChmodCall: Equatable, Sendable {
        let path: String
        let mode: String
        let isRecursive: Bool
    }

    struct ChownCall: Equatable, Sendable {
        let path: String
        let owner: String?
        let group: String?
    }

    let serverURL = SettingsTestSupport.serverURL
    let chmodCalls = LockIsolated<[ChmodCall]>([])
    let chownCalls = LockIsolated<[ChownCall]>([])

    func file(
        _ name: String = SampleName.reportPDF,
        path: String = SampleName.documents,
        kind: String = TestKind.pdf
    ) -> FileItem {
        FileItem(name: name, path: path, dateModified: MockDate.date, size: 10, kind: kind)
    }

    /// `stat` mode 33261 = `0o100755`: a regular file with `rwxr-xr-x`.
    nonisolated func permissions(
        path: String = TestPath.documentsLowercaseReportPDF,
        mode: Int = 0o100_755,
        owner: String = TestAccount.username,
        group: String = TestUser.staff,
        isDirectory: Bool = false
    ) -> FilePermissions {
        FilePermissions(path: path, mode: mode, owner: owner, group: group, uid: 501, gid: 20, isDirectory: isDirectory)
    }

    func loadedState(_ perms: FilePermissions, item: FileItem? = nil) -> PermissionsFeature.State {
        var state = PermissionsFeature.State(serverURL: serverURL, item: item ?? file())
        state.phase = .loaded
        state.permissions = perms
        state.grid = perms.grid
        state.numericDraft = perms.octalString
        state.ownerDraft = perms.owner
        state.groupDraft = perms.group
        return state
    }

    func makeStore(
        _ state: PermissionsFeature.State,
        fetch: @escaping @Sendable () async throws -> FilePermissions = { throw FilesClientError.offline },
        chmod: @escaping @Sendable () async throws -> Void = { throw FilesClientError.offline },
        chown: @escaping @Sendable () async throws -> Void = { throw FilesClientError.offline }
    ) -> Store {
        let chmodCalls = chmodCalls
        let chownCalls = chownCalls
        return TestStore(initialState: state) {
            PermissionsFeature()
        } withDependencies: {
            $0.filesClient.fetchPermissions = { _, _ in try await fetch() }
            $0.filesClient.changePermissions = { _, path, mode, isRecursive in
                chmodCalls.withValue { $0.append(ChmodCall(path: path, mode: mode, isRecursive: isRecursive)) }
                try await chmod()
            }
            $0.filesClient.changeOwnership = { _, path, owner, group in
                chownCalls.withValue { $0.append(ChownCall(path: path, owner: owner, group: group)) }
                try await chown()
            }
        }
    }

    // MARK: Loading

    @Test
    func retryTappedFetchesThePermissionsAgain() async {
        let perms = permissions()
        var state = PermissionsFeature.State(serverURL: serverURL, item: file())
        state.phase = .failed("offline")
        let store = makeStore(state, fetch: { perms })

        await store.send(.retryButtonTapped) { $0.phase = .loading }
        await store.receive(\.permissionsResponse.success) {
            $0.phase = .loaded
            $0.permissions = perms
            $0.grid = [.owner: [.read, .write, .execute], .group: [.read, .execute], .others: [.read, .execute]]
            $0.numericDraft = TestMode.standardDirectory
            $0.ownerDraft = TestAccount.username
            $0.groupDraft = TestUser.staff
        }
    }

    @Test
    func onAppearLoadsPermissionsAndSeedsTheGridAndDrafts() async {
        let perms = permissions()
        let store = makeStore(PermissionsFeature.State(serverURL: serverURL, item: file()), fetch: { perms })

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.permissionsResponse.success) {
            $0.phase = .loaded
            $0.permissions = perms
            $0.grid = [.owner: [.read, .write, .execute], .group: [.read, .execute], .others: [.read, .execute]]
            $0.numericDraft = TestMode.standardDirectory
            $0.ownerDraft = TestAccount.username
            $0.groupDraft = TestUser.staff
        }
        #expect(store.state.octalString == TestMode.standardDirectory)
        #expect(!store.state.isModeDirty)
        #expect(!store.state.isOwnershipDirty)
    }

    @Test
    func aLoadFailureSurfacesAReadableMessage() async {
        let store = makeStore(
            PermissionsFeature.State(serverURL: serverURL, item: file()),
            fetch: { throw FilesClientError.sessionExpired }
        )

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.permissionsResponse.failure) { $0.phase = .failed(L10n.Error.sessionExpired) }
    }

    // MARK: Mode

    @Test
    func togglingABitMakesTheModeDirtyAndTogglingItBackCleansIt() async {
        let store = makeStore(loadedState(permissions()))

        // Dropping the group execute bit turns r-x into r--, so 755 becomes 745.
        await store.send(.toggle(.group, .execute)) {
            $0.grid[.group] = [.read]
            $0.numericDraft = TestMode.groupReadOnly
        }
        #expect(store.state.octalString == TestMode.groupReadOnly)
        #expect(store.state.isModeDirty)

        await store.send(.toggle(.group, .execute)) {
            $0.grid[.group] = [.read, .execute]
            $0.numericDraft = TestMode.standardDirectory
        }
        #expect(store.state.octalString == TestMode.standardDirectory)
        #expect(!store.state.isModeDirty)
    }

    @Test
    func typingAValidNumericModeUpdatesTheGrid() async {
        let store = makeStore(stateShowingAnError())

        await store.send(.numericChanged("64")) { $0.numericDraft = "64" }
        await store.send(.numericChanged("640")) {
            $0.numericDraft = "640"
            $0.grid = [.owner: [.read, .write], .group: [.read], .others: []]
            $0.actionError = nil
        }
        #expect(store.state.isModeDirty)
    }

    @Test
    func typingAnInvalidNumericModeLeavesTheGrid() async {
        let store = makeStore(loadedState(permissions()))

        await store.send(.numericChanged("798")) { $0.numericDraft = "798" }
        await store.send(.numericChanged("7555")) { $0.numericDraft = "7555" }
        #expect(store.state.octalString == TestMode.standardDirectory)
    }

    @Test
    func saveIsOffWhileTheNumericModeIsIncomplete() async {
        let store = makeStore(loadedState(permissions()))

        await store.send(.numericChanged("640")) {
            $0.numericDraft = "640"
            $0.grid = [.owner: [.read, .write], .group: [.read], .others: []]
        }
        #expect(store.state.isDirty)
        await store.send(.numericChanged("64")) { $0.numericDraft = "64" }
        #expect(!store.state.isDirty)
    }

    @Test(arguments: [
        ("www-data", true),
        ("_svc.1", true),
        ("John Doe", false),
        ("-root", false),
        (TestFile.hiddenFile, false),
        ("caf\u{E9}", false)
    ])
    func anOwnerTheServerRefusesTurnsSaveOff(name: String, isAccepted: Bool) async {
        let store = makeStore(loadedState(permissions()))

        await store.send(.ownerDraftChanged(name)) { $0.ownerDraft = name }
        #expect(store.state.isDirty == isAccepted)
        #expect((store.state.ownershipError == nil) == isAccepted)
    }

    func stateShowingAnError() -> PermissionsFeature.State {
        var state = loadedState(permissions())
        state.actionError = TestValue.outdated
        return state
    }

    @Test
    func togglingABitClearsAShownError() async {
        let store = makeStore(stateShowingAnError())

        await store.send(.toggle(.others, .write)) {
            $0.grid[.others] = [.read, .write, .execute]
            $0.numericDraft = "757"
            $0.actionError = nil
        }
    }

    @Test
    func editingTheOwnerDraftClearsAShownError() async {
        let store = makeStore(stateShowingAnError())

        await store.send(.ownerDraftChanged(TestUser.root)) {
            $0.ownerDraft = TestUser.root
            $0.actionError = nil
        }
    }

    @Test
    func editingTheGroupDraftClearsAShownError() async {
        let store = makeStore(stateShowingAnError())

        await store.send(.groupDraftChanged(TestUser.wheelGroup)) {
            $0.groupDraft = TestUser.wheelGroup
            $0.actionError = nil
        }
    }

    @Test
    func applyModeOnAFolderSendsTheOctalStringAndRecursiveFlagThenReloadsWhatStuck() async {
        let before = permissions(path: SampleName.projects, mode: 0o40_755, isDirectory: true)
        let stuck = permissions(path: SampleName.projects, mode: 0o40_754, isDirectory: true)
        var state = loadedState(before, item: file(SampleName.projects, path: "", kind: FileItem.directoryKind))
        state.recursive = true
        let store = makeStore(state, fetch: { stuck }, chmod: {})

        await store.send(.toggle(.others, .write)) {
            $0.grid[.others] = [.read, .write, .execute]
            $0.numericDraft = "757"
        }
        await store.send(.saveButtonTapped) { $0.saveStep = .savingMode }
        await store.receive(\.modeResponse.success) { $0.saveStep = .idle }
        await store.receive(\.onAppear) { $0.phase = .loading }
        await store.receive(\.permissionsResponse.success) {
            $0.phase = .loaded
            $0.permissions = stuck
            $0.grid = [.owner: [.read, .write, .execute], .group: [.read, .execute], .others: [.read]]
            $0.numericDraft = "754"
            $0.recursive = false
        }

        #expect(chmodCalls.value == [ChmodCall(path: SampleName.projects, mode: "757", isRecursive: true)])
        #expect(!store.state.isModeDirty)
    }

    // MARK: Ownership

    struct OwnershipCase: Sendable {
        let owner: String
        let group: String
        let sentOwner: String?
        let sentGroup: String?
    }
}
