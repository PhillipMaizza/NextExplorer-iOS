import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
import FilesSupportTestSupport
import FolderPickerFeature
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct AccessRulesFeatureTests {
    typealias Store = TestStoreOf<AccessRulesFeature>

    let serverURL = SettingsTestSupport.serverURL
    let adminOnly = FilesClientError.serverMessage(
        statusCode: 403,
        message: TestFailure.adminRequiredForSystemSettings
    )

    func rule(_ id: String, _ path: String, _ permission: AccessRule.Permission = .readOnly) -> AccessRule {
        AccessRule(id: id, path: path, isRecursive: true, permission: permission)
    }

    private var sharedID: [AccessRule] {
        [rule("1", TestFolder.docs), rule("1", TestFolder.capitalOther, .hidden)]
    }

    func loadedState(_ rules: [AccessRule] = [], drafts: [AccessRule]? = nil) -> AccessRulesFeature.State {
        var state = AccessRulesFeature.State(serverURL: serverURL)
        state.phase = .loaded
        state.loaded = IdentifiedArray(uniqueElements: rules)
        state.drafts = IdentifiedArray(uniqueElements: drafts ?? rules)
        return state
    }

    func makeStore(
        _ state: AccessRulesFeature.State,
        fetch: (@Sendable () async throws -> SystemSettings)? = nil,
        update: @escaping @Sendable ([AccessRule]) async throws -> [AccessRule] = { _ in
            throw FilesClientError.offline
        }
    ) -> Store {
        let unchanged = SystemSettings(thumbnails: ThumbnailSettings(), accessRules: state.loaded?.elements ?? [])
        return TestStore(initialState: state) {
            AccessRulesFeature()
        } withDependencies: {
            $0.uuid = .incrementing
            $0.filesClient.fetchSystemSettings = { _ in try await fetch?() ?? unchanged }
            $0.filesClient.updateAccessRules = { _, rules in try await update(rules) }
        }
    }

    @Test("Choosing a folder changes only the rule that asked, closing the picker changes nothing")
    func choosingAFolderForARule() async {
        let store = makeStore(loadedState([rule("1", TestPath.documentsWork), rule("2", TestFolder.docs)]))
        let picker = DestinationPickerFeature.State(
            serverURL: serverURL,
            accessRuleStartingAt: (TestPath.documentsWork as NSString).deletingLastPathComponent
        )

        await store.send(.folderButtonTapped("1")) {
            $0.ruleChoosingFolder = "1"
            $0.folderPicker = picker
        }
        await store.send(.folderPicker(.presented(.delegate(.cancelled)))) { $0.folderPicker = nil }
        await store.send(.folderButtonTapped("1")) { $0.folderPicker = picker }
        await store.send(.folderPicker(.presented(.delegate(.confirmed(destination: TestFolder.capitalOther))))) {
            $0.drafts[id: "1"]?.path = TestFolder.capitalOther
            $0.folderPicker = nil
        }
        #expect(store.state.isSaveEnabled)
    }

    @Test("No folder is chosen for a rule that is gone or while the rules are saved")
    func noFolderPickerWithoutAnEditableRule() async {
        await makeStore(loadedState()).send(.folderButtonTapped("1"))
        var saving = loadedState([rule("1", TestFolder.docs)])
        saving.phase = .saving
        await makeStore(saving).send(.folderButtonTapped("1"))
    }

    @Test
    func onAppearSeedsDraftsFromTheServer() async {
        let rules = [rule("1", TestFolder.docs), rule("2", "Private", .hidden)]
        let store = makeStore(
            AccessRulesFeature.State(serverURL: serverURL),
            fetch: { SystemSettings(thumbnails: ThumbnailSettings(), accessRules: rules) }
        )

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.settingsResponse.success) {
            $0.phase = .loaded
            $0.loaded = IdentifiedArray(uniqueElements: rules)
            $0.drafts = IdentifiedArray(uniqueElements: rules)
        }
        #expect(!store.state.isDirty)
    }

    @Test
    func aLoadFailureShowsTheServerMessage() async {
        let failure = adminOnly
        let store = makeStore(AccessRulesFeature.State(serverURL: serverURL), fetch: { throw failure })

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.settingsResponse.failure) {
            $0.phase = .failed(TestFailure.adminRequiredForSystemSettings)
        }
    }

    @Test
    func rulesThatShareAnIdAreAllKeptAndTheFormIsNotDirty() async {
        let store = makeStore(
            AccessRulesFeature.State(serverURL: serverURL),
            fetch: { [sharedID] in SystemSettings(thumbnails: ThumbnailSettings(), accessRules: sharedID) }
        )

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.settingsResponse.success) {
            $0.phase = .loaded
            $0.loaded = [rule("1", TestFolder.docs), rule("1-copy", TestFolder.capitalOther, .hidden)]
            $0.drafts = [rule("1", TestFolder.docs), rule("1-copy", TestFolder.capitalOther, .hidden)]
        }
        #expect(!store.state.isDirty)
    }

    @Test
    func discardAfterLoadingRulesThatShareAnIdBringsThemAllBack() async {
        let store = makeStore(
            AccessRulesFeature.State(serverURL: serverURL),
            fetch: { [sharedID] in SystemSettings(thumbnails: ThumbnailSettings(), accessRules: sharedID) }
        )
        let both = [rule("1", TestFolder.docs), rule("1-copy", TestFolder.capitalOther, .hidden)]

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.settingsResponse.success) {
            $0.phase = .loaded
            $0.loaded = IdentifiedArray(uniqueElements: both)
            $0.drafts = IdentifiedArray(uniqueElements: both)
        }
        await store.send(.removeRule(id: "1")) { $0.drafts = [both[1]] }
        await store.send(.discardButtonTapped) { $0.drafts = IdentifiedArray(uniqueElements: both) }
    }

    @Test
    func aSaveAnsweredWithRulesThatShareAnIdKeepsThemAll() async {
        let original = rule("1", TestFolder.docs)
        let edited = rule("1", TestFolder.capitalOther)
        let store = makeStore(loadedState([original], drafts: [edited]), update: { [sharedID] _ in sharedID })

        await store.send(.saveButtonTapped) { $0.phase = .saving }
        await store.receive(\.saveResponse.success) {
            $0.phase = .loaded
            $0.loaded = [rule("1", TestFolder.docs), rule("1-copy", TestFolder.capitalOther, .hidden)]
            $0.drafts = [rule("1", TestFolder.docs), rule("1-copy", TestFolder.capitalOther, .hidden)]
        }
        await store.receive(.delegate(.saved))
    }

    @Test("A rule cannot be added before the server's rules are known, because a save sends the whole list")
    func noRuleIsAddedBeforeTheRulesLoaded() async {
        let store = makeStore(AccessRulesFeature.State(serverURL: TestHost.serverURL))

        await store.send(.addRuleButtonTapped)
    }

    @Test
    func addEditAndRemoveMutateTheDraftsAndDirtyState() async {
        let store = makeStore(loadedState())
        let id = "00000000-0000-0000-0000-000000000000"

        await store.send(.addRuleButtonTapped) {
            $0.drafts = [AccessRule(id: id, path: "", isRecursive: true, permission: .readOnly)]
        }
        #expect(store.state.isDirty)
        await store
            .send(.binding(.set(\.[pathOf: id], TestFolder.reports))) { $0.drafts[id: id]?.path = TestFolder.reports }
        await store.send(.binding(.set(\.[isRecursiveOf: id], false))) { $0.drafts[id: id]?.isRecursive = false }
        await store.send(.binding(.set(\.[permissionOf: id], .hidden))) { $0.drafts[id: id]?.permission = .hidden }
        await store.send(.removeRule(id: id)) { $0.drafts = [] }
        #expect(!store.state.isDirty)
    }

    @Test
    func fieldWritesForARuleThatIsGoneAreDropped() async {
        let store = makeStore(loadedState())
        let id = "00000000-0000-0000-0000-000000000000"

        await store.send(.binding(.set(\.[isRecursiveOf: id], true)))
        await store.send(.binding(.set(\.[permissionOf: id], .hidden)))

        #expect(!store.state[isRecursiveOf: id])
        #expect(store.state[permissionOf: id] == .readWrite)
        #expect(store.state.drafts.isEmpty)
    }

    @Test
    func editingClearsAShownSaveError() async {
        var state = loadedState([rule("1", TestFolder.docs)])
        state.errorMessage = TestValue.outdated
        let store = makeStore(state)

        await store.send(.binding(.set(\.[pathOf: "1"], TestFolder.docs2))) {
            $0.drafts[id: "1"]?.path = TestFolder.docs2
            $0.errorMessage = nil
        }
    }

    @Test
    func saveDropsBlankRowsAndSendsTheRestAsWrittenLikeTheServerKeepsThem() async {
        let sent = LockIsolated<[[AccessRule]]>([])
        let echoed = [rule("srv-a", TestFolder.reports)]
        let store = makeStore(
            loadedState(drafts: [
                AccessRule(id: "a", path: "  Reports  ", isRecursive: true, permission: .readOnly),
                AccessRule(id: "b", path: TestValue.blank, isRecursive: true, permission: .readWrite),
            ]),
            update: { rules in
                sent.withValue { $0.append(rules) }
                return echoed
            }
        )

        await store.send(.saveButtonTapped) { $0.phase = .saving }
        await store.receive(\.saveResponse.success) {
            $0.phase = .loaded
            $0.loaded = IdentifiedArray(uniqueElements: echoed)
            $0.drafts = IdentifiedArray(uniqueElements: echoed)
        }
        await store.receive(.delegate(.saved))
        #expect(sent.value == [[AccessRule(id: "a", path: "  Reports  ", isRecursive: true, permission: .readOnly)]])
    }

    @Test(arguments: ["/", "..", TestPath.parentEscape, "a/../.."])
    func aPathTheServerRefusesTurnsSaveOffAndSaysWhy(path: String) {
        let state = loadedState(drafts: [rule("a", path)])
        #expect(!state.isSaveEnabled)
        #expect(state.pathError == L10n.AccessRules.errorPath(path))
    }

    @Test
    func aSaveFailureSurfacesTheMessageAndKeepsTheDrafts() async {
        let failure = adminOnly
        let store = makeStore(loadedState(drafts: [rule("a", TestFolder.reports)]), update: { _ in throw failure })

        await store.send(.saveButtonTapped) { $0.phase = .saving }
        await store.receive(\.saveResponse.failure) {
            $0.phase = .loaded
            $0.errorMessage = TestFailure.adminRequiredForSystemSettings
        }
        #expect(store.state.drafts == [rule("a", TestFolder.reports)])
    }

    @Test
    func savingWithoutChangesDoesNothing() async {
        let calls = LockIsolated(0)
        let store = makeStore(loadedState([rule("1", TestFolder.docs)]), update: { rules in
            calls.withValue { $0 += 1 }
            return rules
        })

        await store.send(.saveButtonTapped)
        #expect(calls.value == 0)
    }

    @Test
    func aNonAdminResponseMarksTheScreenUnavailable() async {
        let store = makeStore(AccessRulesFeature.State(serverURL: serverURL), fetch: { SystemSettings() })

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.settingsResponse.success) {
            $0.phase = .unavailable
        }
    }

    @Test
    func aSaveInFlightIgnoresAReloadAndALateLoadAnswer() async {
        var saving = loadedState()
        saving.phase = .saving
        let store = makeStore(saving)

        await store.send(.onAppear)
        await store.send(.settingsResponse(.success(SystemSettings(accessRules: [rule("a", "/x")]))))
        await store.send(.settingsResponse(.failure(.offline)))
    }

    @Test("Saving in the sheet sends all rules with the edited one and closes it")
    func savingInTheSheetSendsEveryRule() async {
        let first = rule("1", TestFolder.docs), second = rule("2", TestFolder.work)
        var edited = second
        edited.permission = .hidden
        let sent = LockIsolated<[[AccessRule]]>([])
        let store = makeStore(loadedState([first, second]), update: { rules in
            sent.withValue { $0.append(rules) }
            return rules
        })

        await store.send(.ruleTapped("missing"))
        await store
            .send(.ruleTapped(second.id)) { $0.editor = .init(serverURL: store.state.serverURL, editing: second) }
        await store.send(.editor(.presented(.permissionSelected(.hidden)))) { $0.editor?.rule.permission = .hidden }
        await store.send(.editor(.presented(.saveButtonTapped))) { $0.editor?.phase = .saving }
        await store.receive(.editor(.presented(.delegate(.save(edited))))) { $0.phase = .saving }
        await store.receive(\.saveResponse.success) {
            $0.phase = .loaded
            $0.loaded = [first, edited]
            $0.drafts = [first, edited]
            $0.editor = nil
        }
        await store.receive(.delegate(.saved))
        #expect(sent.value == [[first, edited]])
    }

    @Test("A rule removed in the sheet stays in the list when the server refuses")
    func aRefusedRemovalKeepsTheRule() async {
        let only = rule("1", TestFolder.docs)
        let store = makeStore(loadedState([only]), update: { [adminOnly] _ in throw adminOnly })

        await store.send(.ruleTapped(only.id)) { $0.editor = .init(serverURL: store.state.serverURL, editing: only) }
        await store.send(.editor(.presented(.removeButtonTapped))) { $0.editor?.phase = .confirmingRemoval }
        await store.send(.editor(.presented(.removeConfirmed))) { $0.editor?.phase = .saving }
        await store.receive(.editor(.presented(.delegate(.remove(only.id))))) { $0.phase = .saving }
        await store.receive(\.saveResponse.failure) { $0.phase = .loaded }
        await store.receive(.editor(.presented(.saveFailed(adminOnly.userMessage)))) {
            $0.editor?.phase = .failed(adminOnly.userMessage)
        }
        #expect(store.state.drafts == [only])
        await store.send(.editor(.dismiss)) { $0.editor = nil }
    }

    @Test("Add rule opens an empty sheet, and none opens while a save runs")
    func addingOpensAnEmptySheet() async {
        let store = makeStore(loadedState())
        await store.send(.newRuleButtonTapped) { $0.editor = .init(
            serverURL: store.state.serverURL,
            newRuleID: UUID(0).uuidString
        ) }

        var saving = loadedState([rule("1", TestFolder.docs)])
        saving.phase = .saving
        let busy = makeStore(saving)
        await busy.send(.newRuleButtonTapped)
        await busy.send(.ruleTapped("1"))
    }

    @Test("No rule can be added before the server's rules are known: saving would replace them all")
    func addingWaitsForTheFirstLoad() async {
        var state = loadedState()
        state.loaded = nil
        let store = makeStore(state)
        await store.send(.newRuleButtonTapped)
    }
}
