import ComposableArchitecture
import CoreModels
@testable import FilesServerSettings
import FolderPickerFeature
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct AccessRuleEditorFeatureTests {
    private let rule = AccessRule(id: "1", path: TestPath.documentsWork, isRecursive: true, permission: .readOnly)

    private func makeStore(_ state: AccessRuleEditorFeature.State) -> TestStoreOf<AccessRuleEditorFeature> {
        TestStore(initialState: state) { AccessRuleEditorFeature() }
    }

    @Test("Save waits for a change, then hands the edited rule up once")
    func savingAnEditedRule() async {
        let store = makeStore(.init(serverURL: TestHost.serverURL, editing: rule))
        #expect(!store.state.isSaveEnabled)
        await store.send(.saveButtonTapped)

        await store.send(.permissionSelected(.hidden)) { $0.rule.permission = .hidden }
        await store.send(.recursiveChanged(false)) { $0.rule.isRecursive = false }
        #expect(store.state.isSaveEnabled)
        await store.send(.saveButtonTapped) { $0.phase = .saving }
        await store.receive(.delegate(.save(store.state.rule)))
        await store.send(.saveButtonTapped)
    }

    @Test("A new rule needs a folder inside a volume and cannot be removed")
    func addingARule() async {
        let store = makeStore(.init(serverURL: TestHost.serverURL, newRuleID: "2"))
        #expect(store.state.isNew)
        #expect(!store.state.isSaveEnabled)
        #expect(store.state.failureMessage == nil)
        await store.send(.removeButtonTapped)

        await store.send(.folderButtonTapped) {
            $0.folderPicker = DestinationPickerFeature.State(serverURL: TestHost.serverURL, accessRuleStartingAt: "")
        }
        await store.send(.folderPicker(.presented(.delegate(.confirmed(destination: TestPath.documentsWork))))) {
            $0.folderPicker = nil
            $0.rule.path = TestPath.documentsWork
        }
        #expect(store.state.isSaveEnabled)
    }

    @Test("The folder picker opens beside the rule's folder, and closing it keeps the folder")
    func cancellingTheFolderPicker() async {
        let store = makeStore(.init(serverURL: TestHost.serverURL, editing: rule))
        await store.send(.folderButtonTapped) {
            $0.folderPicker = DestinationPickerFeature.State(
                serverURL: TestHost.serverURL,
                accessRuleStartingAt: SampleName.documents
            )
        }
        await store.send(.folderPicker(.presented(.delegate(.cancelled)))) { $0.folderPicker = nil }
        #expect(store.state.rule == rule)
    }

    @Test("Removing asks first, Cancel keeps the rule")
    func removingARule() async {
        let store = makeStore(.init(serverURL: TestHost.serverURL, editing: rule))
        await store.send(.removeConfirmed)
        await store.send(.removeCancelled)

        await store.send(.removeButtonTapped) { $0.phase = .confirmingRemoval }
        await store.send(.removeCancelled) { $0.phase = .editing }
        await store.send(.removeButtonTapped) { $0.phase = .confirmingRemoval }
        await store.send(.removeConfirmed) { $0.phase = .saving }
        await store.receive(.delegate(.remove(rule.id)))
        await store.send(.removeButtonTapped)
    }

    @Test("A failed save shows its message until the next edit")
    func aFailedSave() async {
        let store = makeStore(.init(serverURL: TestHost.serverURL, editing: rule))
        await store.send(.saveFailed(TestFailure.adminRequiredForSystemSettings)) {
            $0.phase = .failed(TestFailure.adminRequiredForSystemSettings)
        }
        #expect(store.state.failureMessage == TestFailure.adminRequiredForSystemSettings)
        await store.send(.permissionSelected(.readWrite)) {
            $0.rule.permission = .readWrite
            $0.phase = .editing
        }
        #expect(store.state.failureMessage == nil)
    }
}
