import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
import FolderPickerFeature
import Foundation
import Localization
import Testing
import TestUtils

extension FolderSizeSettingsFeatureTests {
    @Test
    func theModeFollowsTheSavedValueAndAPathsSaveLeavesItAlone() async {
        var state = loadedState(settings(mode: .shallow))
        state.effectiveChoice = .shallow
        let echoed = settings(mode: .full)
        let store = store(state: state, update: { _ in SystemSettings(folderSize: echoed) })

        await store.send(.choiceChanged(.full)) { $0.phase = .saving }
        await store.receive(.saveResponse(.success(echoed), replacesPaths: false)) {
            $0.phase = .loaded
            $0.loaded = echoed
            $0.effectiveChoice = .full
        }
        await store.receive(.delegate(.saved))

        await store.send(.saveResponse(.success(settings(mode: .off)), replacesPaths: true)) {
            $0.loaded = FolderSizeSettings(mode: .off)
        }
        await store.receive(.delegate(.saved))

        #expect(store.state.choice == .full)
    }

    @Test
    func addingAPathNormalisesSortsAndClearsTheField() async {
        let store = store(state: loadedState(settings(paths: [TestFolder.zeta])))

        await store.send(.newPathChanged("/Stacks/docker")) { $0.newPath = "/Stacks/docker" }
        await store.send(.addPathButtonTapped) {
            $0.draftPaths = ["Stacks/docker", TestFolder.zeta]
            $0.newPath = ""
        }

        #expect(store.state.isDirty)
    }

    @Test("A chosen folder joins the list and what was typed stays, closing the picker changes nothing")
    func choosingAFolderToLeaveOut() async {
        var state = loadedState(settings(paths: [TestFolder.zeta]))
        state.newPath = "Stacks"
        let store = store(state: state)
        let picker = DestinationPickerFeature.State(serverURL: serverURL, accessRuleStartingAt: "")

        await store.send(.chooseFolderButtonTapped) { $0.folderPicker = picker }
        await store.send(.folderPicker(.presented(.delegate(.cancelled)))) { $0.folderPicker = nil }
        await store.send(.chooseFolderButtonTapped) { $0.folderPicker = picker }
        await store.send(.folderPicker(.presented(.delegate(.confirmed(destination: TestFolder.docs))))) {
            $0.draftPaths = [TestFolder.docs, TestFolder.zeta]
            $0.folderPicker = nil
        }
        #expect(store.state.isSaveEnabled)
    }

    @Test
    func noFolderIsChosenWhileThePathsAreSaved() async {
        var state = loadedState(settings())
        state.phase = .saving
        await store(state: state).send(.chooseFolderButtonTapped)
    }

    @Test(arguments: ["  ", "/", "a", "/a", "tmp"])
    func addingABlankDuplicateOrEnvironmentPathChangesNothing(raw: String) async {
        var state = loadedState(settings(paths: ["a"], environment: ["tmp"]))
        state.newPath = "previous"
        let store = store(state: state)

        await store.send(.newPathChanged(raw)) { $0.newPath = raw }
        await store.send(.addPathButtonTapped) { $0.newPath = "" }

        #expect(store.state.draftPaths == ["a"])
        #expect(!store.state.isDirty)
    }

    @Test(arguments: ["..", "../Backups", "Files/../../x"])
    func aPathOutsideTheVolumesIsRefusedBeforeTheServerRefusesTheWholeSave(raw: String) async {
        let store = store(state: loadedState(settings(paths: ["a"])))

        await store.send(.newPathChanged(raw)) { $0.newPath = raw }
        #expect(store.state.newPathError == L10n.AccessRules.errorPath(raw))
        #expect(!store.state.isAddEnabled)
        await store.send(.addPathButtonTapped)

        #expect(store.state.draftPaths == ["a"])
    }

    @Test
    func uncheckingAPathMakesItDirtyAndDiscardingRestoresIt() async {
        let store = store(state: loadedState(settings(paths: ["a", "b"])))

        await store.send(.pathToggled("b")) { $0.draftPaths = ["a"] }
        #expect(store.state.isDirty)

        await store.send(.newPathChanged("half typed")) { $0.newPath = "half typed" }
        await store.send(.discardButtonTapped) {
            $0.draftPaths = ["a", "b"]
            $0.newPath = ""
        }
        #expect(!store.state.isDirty)
    }

    @Test
    func anUncheckedPathStaysListedAndCanBeCheckedAgain() async {
        let store = store(state: loadedState(settings(paths: ["a", "b"])))

        await store.send(.pathToggled("a")) { $0.draftPaths = ["b"] }
        #expect(store.state.displayedPaths == ["a", "b"])

        await store.send(.pathToggled("a")) { $0.draftPaths = ["a", "b"] }
        #expect(!store.state.isDirty)
    }

    @Test
    func savingThePathsSendsOnlyThePathsAndAdoptsTheServersList() async {
        let echoed = settings(mode: .full, paths: ["normalised"])
        let store = store(
            state: loadedState(settings(mode: .full)),
            update: { _ in SystemSettings(folderSize: echoed) }
        )

        await store.send(.newPathChanged("raw")) { $0.newPath = "raw" }
        await store.send(.addPathButtonTapped) {
            $0.draftPaths = ["raw"]
            $0.newPath = ""
        }
        await store.send(.saveButtonTapped) { $0.phase = .saving }
        await store.receive(.saveResponse(.success(echoed), replacesPaths: true)) {
            $0.phase = .loaded
            $0.loaded = echoed
            $0.draftPaths = ["normalised"]
        }
        await store.receive(.delegate(.saved))

        #expect(patches.value.map(\.folderSize) == [SystemSettingsPatch.FolderSizePatch(excludedPaths: ["raw"])])
        #expect(!store.state.isDirty)
    }

    @Test
    func savingIsOffUntilThePathsChange() async {
        let store = store(state: loadedState(settings(paths: ["a"])))

        await store.send(.saveButtonTapped)

        #expect(!store.state.isSaveEnabled)
        #expect(patches.value.isEmpty)
    }

    @Test
    func aFailedPathsSaveKeepsTheDraft() async {
        let store = store(
            state: loadedState(settings()),
            update: { _ in throw FilesClientError.server(statusCode: 500) }
        )

        await store.send(.newPathChanged("a")) { $0.newPath = "a" }
        await store.send(.addPathButtonTapped) {
            $0.draftPaths = ["a"]
            $0.newPath = ""
        }
        await store.send(.saveButtonTapped) { $0.phase = .saving }
        await store.receive(.saveResponse(.failure(.server(statusCode: 500)), replacesPaths: true)) {
            $0.phase = .loaded
            $0.failure = .save(L10n.Error.server(500))
        }

        #expect(store.state.isDirty)
    }

    @Test
    func anEchoWithoutFolderSizeIsAFailedSave() async {
        let store = store(state: loadedState(settings()), update: { _ in SystemSettings() })

        await store.send(.choiceChanged(.full)) { $0.phase = .saving }
        await store.receive(.saveResponse(
            .failure(.decoding("Settings response carried no folder size.")),
            replacesPaths: false
        )) {
            $0.phase = .loaded
            $0.failure = .save(L10n.Error.decoding)
        }
    }
}
