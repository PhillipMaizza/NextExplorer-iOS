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
struct AccessRulesFeatureTests {
    private typealias Store = TestStoreOf<AccessRulesFeature>

    private let serverURL = SettingsTestSupport.serverURL
    private let adminOnly = FilesClientError.serverMessage(
        statusCode: 403,
        message: TestFailure.adminRequiredForSystemSettings
    )

    private func rule(_ id: String, _ path: String, _ permission: AccessRule.Permission = .readOnly) -> AccessRule {
        AccessRule(id: id, path: path, isRecursive: true, permission: permission)
    }

    private var sharedID: [AccessRule] {
        [rule("1", TestFolder.docs), rule("1", TestFolder.capitalOther, .hidden)]
    }

    private func loadedState(_ rules: [AccessRule] = [], drafts: [AccessRule]? = nil) -> AccessRulesFeature.State {
        var state = AccessRulesFeature.State(serverURL: serverURL)
        state.phase = .loaded
        state.loaded = IdentifiedArray(uniqueElements: rules)
        state.drafts = IdentifiedArray(uniqueElements: drafts ?? rules)
        return state
    }

    private func makeStore(
        _ state: AccessRulesFeature.State,
        fetch: @escaping @Sendable () async throws -> SystemSettings = { throw FilesClientError.offline },
        update: @escaping @Sendable ([AccessRule]) async throws -> [AccessRule] = { _ in
            throw FilesClientError.offline
        }
    ) -> Store {
        TestStore(initialState: state) {
            AccessRulesFeature()
        } withDependencies: {
            $0.uuid = .incrementing
            $0.filesClient.fetchSystemSettings = { _ in try await fetch() }
            $0.filesClient.updateAccessRules = { _, rules in try await update(rules) }
        }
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

    @Test
    func aReloadWhileEditingUpdatesTheBaselineButKeepsTheDrafts() async {
        let original = rule("1", TestFolder.docs)
        var edited = original
        edited.path = "Docs/Edited"
        let refreshed = rule("1", "Docs/Server")
        let store = makeStore(
            loadedState([original], drafts: [edited]),
            fetch: { SystemSettings(thumbnails: ThumbnailSettings(), accessRules: [refreshed]) }
        )

        await store.send(.onAppear)
        await store.receive(\.settingsResponse.success) {
            $0.loaded = [refreshed]
        }
        #expect(store.state.drafts == [edited])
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
