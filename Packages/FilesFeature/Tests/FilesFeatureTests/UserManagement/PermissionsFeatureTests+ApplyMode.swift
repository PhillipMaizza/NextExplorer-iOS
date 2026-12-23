import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesPermissions
import Foundation
import Localization
import Testing
import TestUtils

extension PermissionsFeatureTests {
    @Test
    func applyModeOnAFileNeverSendsTheRecursiveFlag() async {
        var state = loadedState(permissions())
        state.recursive = true
        let store = makeStore(state, fetch: { permissions(mode: 0o100_644) }, chmod: {})

        await store.send(.toggle(.owner, .execute)) {
            $0.grid[.owner] = [.read, .write]
            $0.numericDraft = "655"
        }
        await store.send(.toggle(.group, .execute)) {
            $0.grid[.group] = [.read]
            $0.numericDraft = "645"
        }
        await store.send(.toggle(.others, .execute)) {
            $0.grid[.others] = [.read]
            $0.numericDraft = TestMode.standardFile
        }
        await store.send(.saveButtonTapped) { $0.saveStep = .savingMode }
        await store.receive(\.modeResponse.success) { $0.saveStep = .idle }
        await store.receive(\.onAppear) { $0.phase = .loading }
        await store.receive(\.permissionsResponse.success) {
            $0.phase = .loaded
            $0.permissions = permissions(mode: 0o100_644)
            $0.grid = [.owner: [.read, .write], .group: [.read], .others: [.read]]
            $0.numericDraft = TestMode.standardFile
            $0.recursive = false
        }

        #expect(chmodCalls.value == [ChmodCall(
            path: TestPath.documentsLowercaseReportPDF,
            mode: TestMode.standardFile,
            isRecursive: false
        )])
    }

    @Test
    func saveAppliesTheModeBeforeTheOwnershipSoAReloadNeverEatsTheOwnerDraft() async {
        var state = loadedState(permissions())
        state.grid[.owner] = [.read]
        state.ownerDraft = TestUser.alice
        let store = makeStore(state, fetch: { [self] in permissions() }, chmod: {}, chown: {})

        await store.send(.saveButtonTapped) { $0.saveStep = .savingModeThenOwnership }
        await store.receive(\.modeResponse.success) {
            $0.saveStep = .savingOwnershipAfterMode
            $0.permissions = permissions(mode: 0o100_455)
        }
        await store.receive(\.ownershipResponse.success) { $0.saveStep = .idle }
        await store.receive(\.onAppear) { $0.phase = .loading }
        await store.receive(\.permissionsResponse.success) {
            $0.phase = .loaded
            $0.permissions = permissions()
            $0.grid = permissions().grid
            $0.ownerDraft = TestAccount.username
        }

        #expect(chmodCalls.value == [ChmodCall(
            path: TestPath.documentsLowercaseReportPDF,
            mode: "455",
            isRecursive: false
        )])
        #expect(chownCalls.value == [ChownCall(
            path: TestPath.documentsLowercaseReportPDF,
            owner: TestUser.alice,
            group: nil
        )])
    }

    @Test
    func applyModeDoesNothingWhenTheGridIsUnchanged() async {
        let store = makeStore(loadedState(permissions()), chmod: {})

        await store.send(.saveButtonTapped)
        #expect(chmodCalls.value.isEmpty)
    }

    @Test
    func applyModeIsIgnoredWhileASaveIsRunning() async {
        var state = loadedState(permissions())
        state.grid[.owner] = [.read]
        state.saveStep = .savingMode
        let store = makeStore(state, chmod: {})

        await store.send(.saveButtonTapped)
        #expect(chmodCalls.value.isEmpty)
    }

    @Test
    func aFailedChmodSurfacesTheMessageAndKeepsTheEditedGrid() async {
        let store = makeStore(loadedState(permissions()), chmod: { throw FilesClientError.server(statusCode: 403) })

        await store.send(.toggle(.owner, .write)) {
            $0.grid[.owner] = [.read, .execute]
            $0.numericDraft = "555"
        }
        await store.send(.saveButtonTapped) { $0.saveStep = .savingMode }
        await store.receive(\.modeResponse.failure) {
            $0.saveStep = .idle
            $0.actionError = L10n.Error.server(403)
        }
        #expect(store.state.grid[.owner] == [.read, .execute])
        #expect(chmodCalls.value == [ChmodCall(
            path: TestPath.documentsLowercaseReportPDF,
            mode: "555",
            isRecursive: false
        )])
    }

    @Test
    func saveAppliesOnlyWhatChanged() async {
        let store = makeStore(loadedState(permissions()), fetch: { permissions(mode: 0o100_745) }, chmod: {})

        await store.send(.toggle(.group, .execute)) {
            $0.grid[.group] = [.read]
            $0.numericDraft = TestMode.groupReadOnly
        }
        await store.send(.saveButtonTapped) { $0.saveStep = .savingMode }
        await store.receive(\.modeResponse.success) { $0.saveStep = .idle }
        await store.receive(\.onAppear) { $0.phase = .loading }
        await store.receive(\.permissionsResponse.success) {
            $0.phase = .loaded
            $0.permissions = permissions(mode: 0o100_745)
        }
        #expect(chmodCalls.value == [ChmodCall(
            path: TestPath.documentsLowercaseReportPDF,
            mode: TestMode.groupReadOnly,
            isRecursive: false
        )])
        #expect(chownCalls.value.isEmpty)
    }

    @Test(
        "Ownership sends only the fields that changed, trimmed",
        arguments: [
            OwnershipCase(owner: TestUser.root, group: TestUser.staff, sentOwner: TestUser.root, sentGroup: nil),
            OwnershipCase(
                owner: TestAccount.username,
                group: TestUser.wheelGroup,
                sentOwner: nil,
                sentGroup: TestUser.wheelGroup
            ),
            OwnershipCase(
                owner: TestUser.root,
                group: TestUser.wheelGroup,
                sentOwner: TestUser.root,
                sentGroup: TestUser.wheelGroup
            ),
            OwnershipCase(owner: "  root  ", group: TestUser.staff, sentOwner: TestUser.root, sentGroup: nil),
            OwnershipCase(owner: "", group: TestUser.wheelGroup, sentOwner: nil, sentGroup: TestUser.wheelGroup),
        ]
    )
    func applyOwnershipSendsOnlyTheChangedFields(_ testCase: OwnershipCase) async {
        var state = loadedState(permissions())
        state.ownerDraft = testCase.owner
        state.groupDraft = testCase.group
        let store = makeStore(state, fetch: { permissions() }, chown: {})

        await store.send(.saveButtonTapped) { $0.saveStep = .savingOwnership }
        await store.receive(\.ownershipResponse.success) { $0.saveStep = .idle }
        await store.receive(\.onAppear) { $0.phase = .loading }
        await store.receive(\.permissionsResponse.success) {
            $0.phase = .loaded
            $0.ownerDraft = TestAccount.username
            $0.groupDraft = TestUser.staff
        }

        #expect(chownCalls.value == [ChownCall(
            path: TestPath.documentsLowercaseReportPDF,
            owner: testCase.sentOwner,
            group: testCase.sentGroup
        )])
    }

    @Test(
        "Ownership sends nothing when no draft differs from the file or a name is not valid",
        arguments: [
            (TestAccount.username, TestUser.staff),
            ("  phillip ", TestUser.staff),
            ("", ""),
            (TestValue.blank, TestUser.staff),
            ("-alice", TestUser.staff),
            (TestAccount.username, "-staff")
        ]
    )
    func applyOwnershipIsANoOpForUnchangedOrInvalidDrafts(owner: String, group: String) async {
        var state = loadedState(permissions())
        state.ownerDraft = owner
        state.groupDraft = group
        let store = makeStore(state, chown: {})

        await store.send(.saveButtonTapped)
        #expect(chownCalls.value.isEmpty)
    }

    @Test
    func aDeniedChownSurfacesTheServerMessage() async {
        let message = "Permission denied. Changing ownership typically requires root/admin privileges."
        var state = loadedState(permissions())
        state.ownerDraft = TestUser.root
        let store = makeStore(state, chown: { throw FilesClientError.serverMessage(statusCode: 403, message: message) })

        await store.send(.saveButtonTapped) { $0.saveStep = .savingOwnership }
        await store.receive(\.ownershipResponse.failure) {
            $0.saveStep = .idle
            $0.actionError = message
        }
        #expect(store.state.ownerDraft == TestUser.root)
    }

    @Test("A denied owner after a saved mode says so, keeps the drafts and only sends the owner again")
    func aDeniedOwnerAfterASavedModeIsRetriedAlone() async {
        let message = "Permission denied."
        var state = loadedState(permissions())
        state.grid[.owner] = [.read]
        state.ownerDraft = TestUser.alice
        let store = makeStore(
            state,
            chmod: {},
            chown: { throw FilesClientError.serverMessage(statusCode: 403, message: message) }
        )

        await store.send(.saveButtonTapped) { $0.saveStep = .savingModeThenOwnership }
        await store.receive(\.modeResponse.success) {
            $0.saveStep = .savingOwnershipAfterMode
            $0.permissions = permissions(mode: 0o100_455)
        }
        await store.receive(\.ownershipResponse.failure) {
            $0.saveStep = .idle
            $0.actionError = L10n.Permissions.modeSavedOwnershipFailed + "\n" + message
        }
        #expect(!store.state.isModeDirty)

        await store.send(.saveButtonTapped) {
            $0.saveStep = .savingOwnership
            $0.actionError = nil
        }
        await store.receive(\.ownershipResponse.failure) {
            $0.saveStep = .idle
            $0.actionError = message
        }
        #expect(chmodCalls.value.count == 1)
        #expect(chownCalls.value.count == 2)
    }
}
