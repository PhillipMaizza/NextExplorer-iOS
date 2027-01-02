import ComposableArchitecture
import CoreModels
@testable import ShareExtensionFeature
import ShareUploads
import Testing
import TestUtils

/// Renaming the shared files before they upload. Nested in `ShareUploadFeatureTests` so it inherits
/// `.serialized` with every other share upload suite.
extension ShareUploadFeatureTests {
    @MainActor
    @Suite(.isolatedDependencies)
    struct ShareUploadNamingTests: ShareUploadHarness {
        private enum Constants {
            static let newName = "Quarterly report"
            static let paddedNewName = "  Quarterly report  "
            static let separatorName = "2026/report"
            static let reservedName = ".."
        }

        private var sharedNames: [SharedItemName] {
            [
                SharedItemName(base: TestValue.report, fileExtension: TestKind.pdf),
                SharedItemName(base: TestFile.cameraRollName),
            ]
        }

        private var editableNames: [EditableItemName] {
            sharedNames.map(EditableItemName.init)
        }

        /// A ready sheet over two named files whose staging pass records the renames it was given.
        private func readyStore(renames: LockIsolated<[[Int: String]]>) async -> Store {
            let store = store(count: 2, defaults: UploadDefaults(folderPath: SampleName.photos))
            let names = sharedNames
            store.dependencies.sharedItems.names = { names }
            store.dependencies.sharedItems.prepare = { _, _, _, passed, _ in
                renames.withValue { $0.append(passed) }
                return PreparationReport(stagedCount: 2, failures: [])
            }
            await store.send(.onAppear) {
                $0.itemCount = 2
                $0.names = editableNames
            }
            await store.receive(\.accountsLoaded) { $0.accounts = [credentials] }
            await store.receive(\.sessionLoaded) {
                $0.credentials = credentials
                $0.destination = SampleName.photos
                $0.phase = .checking
            }
            await store.receive(\.connectionChecked) { $0.phase = .ready }
            return store
        }

        @Test
        func anEditedNameUploadsUnderItsNewNameAndTheOthersKeepTheirs() async {
            let renames = LockIsolated<[[Int: String]]>([])
            let store = await readyStore(renames: renames)
            await store.send(.nameChanged(index: 0, Constants.paddedNewName)) {
                $0.names[0].text = Constants.paddedNewName
            }
            await uploadCleanly(store, count: 2)
            await store.send(.viewDisappeared)
            #expect(renames.value == [[0: Constants.newName]])
        }

        @Test
        func namesLeftAsTheyCameAreNotRenamed() async {
            let renames = LockIsolated<[[Int: String]]>([])
            let store = await readyStore(renames: renames)
            await uploadCleanly(store, count: 2)
            await store.send(.viewDisappeared)
            #expect(renames.value == [[:]])
        }

        @Test(arguments: [Constants.separatorName, Constants.reservedName, ""])
        func aNameTheServerWouldRefuseHoldsTheUploadBack(name: String) async {
            let renames = LockIsolated<[[Int: String]]>([])
            let store = await readyStore(renames: renames)
            await store.send(.nameChanged(index: 1, name)) { $0.names[1].text = name }
            #expect(!store.state.canUpload)
            await store.send(.uploadButtonTapped)
            #expect(renames.value.isEmpty)
        }

        @Test
        func namesCannotChangeWhileTheFilesArePreparing() async {
            let store = await readyStore(renames: LockIsolated([]))
            let gate = AsyncGate()
            store.dependencies.sharedItems.prepare = { _, _, _, _, _ in
                try await gate.wait()
                return PreparationReport(stagedCount: 2, failures: [])
            }
            await store.send(.uploadButtonTapped) {
                $0.phase = .preparing
                $0.preparingTotal = 2
            }
            await store.send(.nameChanged(index: 0, Constants.newName))
            gate.open()
            await store.receive(\.preparationFinished) {
                $0.stagedCount = 2
                $0.phase = .handingOff
            }
            await store.receive(\.uploadResponse.success) { $0.phase = .started }
            await store.send(.viewDisappeared)
        }

        @Test
        func namesCannotChangeOnceTheUploadStarted() async {
            let renames = LockIsolated<[[Int: String]]>([])
            let store = await readyStore(renames: renames)
            await uploadCleanly(store, count: 2)
            await store.send(.nameChanged(index: 0, Constants.newName))
            await store.send(.viewDisappeared)
        }

        @Test
        func theFieldsStayHiddenOnTheWayToAnUploadThatStartsOnItsOwn() {
            var state = ShareUploadFeature.State()
            state.names = editableNames
            state.phase = .checking
            #expect(state.shouldShowNames)
            state.entry = .direct
            #expect(!state.shouldShowNames)
        }

        @Test
        func aProblemNamesWhatIsWrong() {
            var name = EditableItemName(SharedItemName(base: TestValue.report))
            name.text = Constants.separatorName
            #expect(name.problem == .separators)
            name.text = Constants.reservedName
            #expect(name.problem == .reserved)
            name.text = ""
            #expect(name.problem == nil)
        }
    }
}
