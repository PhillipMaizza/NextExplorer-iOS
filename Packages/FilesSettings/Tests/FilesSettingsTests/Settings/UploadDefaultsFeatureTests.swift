import ComposableArchitecture
import CoreModels
@testable import FilesSettings
import FolderPickerFeature
import Foundation
import Localization
import ShareUploads
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct UploadDefaultsFeatureTests {
    private typealias Store = TestStoreOf<UploadDefaultsFeature>

    private enum Constants {
        static let uploadFolder = "Inbox/Shared"
    }

    private struct Saved: Equatable {
        let accountID: String
        let defaults: UploadDefaults
    }

    private let saves = LockIsolated<[Saved]>([])

    private func store(stored: [String: UploadDefaults] = [:], defaults: UploadDefaults = UploadDefaults()) -> Store {
        let saves = saves
        var state = UploadDefaultsFeature.State(serverURL: TestHost.serverURL, accountID: TestAccountID.alice)
        state.defaults = defaults
        return TestStore(initialState: state) {
            UploadDefaultsFeature()
        } withDependencies: {
            $0.uploadDefaults.load = { stored[$0] ?? UploadDefaults() }
            $0.uploadDefaults.save = { accountID, defaults in
                saves.withValue { $0.append(Saved(accountID: accountID, defaults: defaults)) }
            }
        }
    }

    private func pickerState(startingAt path: String) -> DestinationPickerFeature.State {
        DestinationPickerFeature.State(serverURL: TestHost.serverURL, uploadStartingAt: path)
    }

    @Test
    func appearingLoadsOnlyTheSignedInAccountsDefaults() async {
        let mine = UploadDefaults(folderPath: Constants.uploadFolder, shouldUploadWithoutAsking: true)
        let store = store(stored: [
            TestAccountID.alice: mine,
            TestAccountID.bob: UploadDefaults(folderPath: SampleName.photos),
        ])

        await store.send(.onAppear) { $0.defaults = mine }

        #expect(saves.value.isEmpty)
    }

    @Test
    func choosingAFolderOpensThePickerAtTheSavedFolder() async {
        let store = store(defaults: UploadDefaults(folderPath: Constants.uploadFolder))

        await store
            .send(.chooseFolderButtonTapped) { $0.folderPicker = pickerState(startingAt: Constants.uploadFolder) }
    }

    @Test
    func choosingAFolderWithNoneSavedStartsThePickerAtTheRoot() async {
        let store = store()

        await store.send(.chooseFolderButtonTapped) { $0.folderPicker = pickerState(startingAt: "") }
    }

    @Test
    func confirmingAFolderClosesThePickerAndSavesItKeepingTheUploadWithoutAskingChoice() async {
        let store = store(defaults: UploadDefaults(folderPath: SampleName.photos, shouldUploadWithoutAsking: true))
        await store.send(.chooseFolderButtonTapped) { $0.folderPicker = pickerState(startingAt: SampleName.photos) }

        await store.send(.folderPicker(.presented(.delegate(.confirmed(destination: Constants.uploadFolder))))) {
            $0.defaults.folderPath = Constants.uploadFolder
        }
        await store.receive(\.folderPicker.dismiss) { $0.folderPicker = nil }

        #expect(saves.value == [Saved(
            accountID: TestAccountID.alice,
            defaults: UploadDefaults(folderPath: Constants.uploadFolder, shouldUploadWithoutAsking: true)
        )])
    }

    @Test
    func cancellingThePickerClosesItAndSavesNothing() async {
        let store = store(defaults: UploadDefaults(folderPath: SampleName.photos))
        await store.send(.chooseFolderButtonTapped) { $0.folderPicker = pickerState(startingAt: SampleName.photos) }

        await store.send(.folderPicker(.presented(.delegate(.cancelled))))
        await store.receive(\.folderPicker.dismiss) { $0.folderPicker = nil }

        #expect(saves.value.isEmpty)
    }

    @Test
    func askEachTimeForgetsTheFolderAndTheUploadWithoutAskingChoice() async {
        let store = store(defaults: UploadDefaults(folderPath: Constants.uploadFolder, shouldUploadWithoutAsking: true))

        await store.send(.askEachTimeButtonTapped) { $0.defaults = UploadDefaults() }

        #expect(saves.value == [Saved(accountID: TestAccountID.alice, defaults: UploadDefaults())])
    }

    @Test("The maximum upload size is saved, 0 takes it away, and Ask each time keeps it")
    func theMaximumUploadSizeIsKept() async {
        let store = store(defaults: UploadDefaults(folderPath: Constants.uploadFolder))

        await store.send(.maxUploadMegabytesChanged(100)) { $0.defaults.maxUploadMegabytes = 100 }
        #expect(store.state.maxUploadMegabytes == 100)
        await store.send(.askEachTimeButtonTapped) { $0.defaults.folderPath = nil }
        await store.send(.maxUploadMegabytesChanged(0)) { $0.defaults.maxUploadMegabytes = nil }
        #expect(store.state.maxUploadMegabytes == 0)

        #expect(saves.value.map(\.defaults) == [
            UploadDefaults(folderPath: Constants.uploadFolder, maxUploadMegabytes: 100),
            UploadDefaults(maxUploadMegabytes: 100),
            UploadDefaults(),
        ])
    }

    @Test
    func uploadWithoutAskingCanBeTurnedOnOnceAFolderIsChosen() async {
        let store = store(defaults: UploadDefaults(folderPath: Constants.uploadFolder))

        await store.send(.shouldUploadWithoutAskingChanged(true)) { $0.defaults.shouldUploadWithoutAsking = true }

        #expect(saves.value == [Saved(
            accountID: TestAccountID.alice,
            defaults: UploadDefaults(folderPath: Constants.uploadFolder, shouldUploadWithoutAsking: true)
        )])
    }

    @Test(arguments: [nil, ""] as [String?])
    func uploadWithoutAskingCannotBeTurnedOnWithoutAFolder(_ folderPath: String?) async {
        let store = store(defaults: UploadDefaults(folderPath: folderPath))

        await store.send(.shouldUploadWithoutAskingChanged(true))

        #expect(saves.value.isEmpty)
    }

    @Test
    func uploadWithoutAskingCanBeTurnedOffEvenWhenNoFolderIsLeft() async {
        let store = store(defaults: UploadDefaults(folderPath: nil, shouldUploadWithoutAsking: true))

        await store.send(.shouldUploadWithoutAskingChanged(false)) { $0.defaults.shouldUploadWithoutAsking = false }

        #expect(saves.value == [Saved(accountID: TestAccountID.alice, defaults: UploadDefaults())])
    }
}

extension UploadDefaultsFeatureTests {
    @Test("The default folder row shows the path, or None when there is no folder or an empty path", arguments: [
        (String?.none, L10n.Settings.uploadDefaultsFolderNone),
        ("", L10n.Settings.uploadDefaultsFolderNone),
        ("Inbox", "Inbox"),
    ])
    func folderTitleShowsThePathOrNone(path: String?, title: String) {
        var state = UploadDefaultsFeature.State(serverURL: TestHost.serverURL, accountID: TestAccountID.alice)
        state.defaults.folderPath = path

        #expect(state.folderTitle == title)
    }
}
