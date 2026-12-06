import AuthClient
import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import Localization
import NetworkClient
@testable import ShareExtensionFeature
import ShareUploads
import Testing
import TestUtils

extension ShareUploadFeatureTests {
    @MainActor
    @Suite(.isolatedDependencies)
    struct ShareUploadAccountTests: ShareUploadHarness {
        private func twoAccountStore(
            calls: Calls = Calls(),
            browse: @escaping @Sendable (URL, String) async throws -> BrowseResult
        ) -> Store {
            let cookies = HTTPCookieStorage
                .sharedCookieStorage(forGroupContainerIdentifier: "share-tests-\(TestID.name())")
            cookies.cookieAcceptPolicy = .always
            return TestStore(initialState: ShareUploadFeature.State()) {
                ShareUploadFeature()
            } withDependencies: {
                $0.sharedItems.count = { 1 }
                $0.sharedItems.prepare = { _, destination, indexes, _, _ in
                    calls.record(indexes: indexes, folder: destination)
                    return PreparationReport(stagedCount: 1, failures: [])
                }
                $0.sharedItems.start = {
                    calls.record("start")
                    return 1
                }
                $0.sharedItems.discard = { calls.record("discard") }
                $0.authClient.loadSession = { .preview }
                $0.authClient.listSessions = { [.preview, .previewSecond] }
                $0.authClient.me = { _ in Self.user }
                $0.filesClient.browse = browse
                $0.uploadDefaults = .inMemory([
                    SessionCredentials.preview.accountID: UploadDefaults(
                        folderPath: TestFolder.photos,
                        shouldUploadWithoutAsking: true
                    ),
                    SessionCredentials.previewSecond.accountID: UploadDefaults(folderPath: Constants.familyFolder),
                ])
                $0.cookieStorage = cookies
            }
        }

        @Test
        func anotherAccountCanBeChosenWithItsOwnFolder() async {
            let cookies = HTTPCookieStorage
                .sharedCookieStorage(forGroupContainerIdentifier: "share-tests-\(TestID.name())")
            cookies.cookieAcceptPolicy = .always
            let store = TestStore(initialState: ShareUploadFeature.State()) {
                ShareUploadFeature()
            } withDependencies: {
                $0.sharedItems.count = { 1 }
                $0.authClient.loadSession = { .preview }
                $0.authClient.listSessions = { [.preview, .previewSecond] }
                $0.authClient.me = { _ in Self.user }
                $0.uploadDefaults = .inMemory([
                    SessionCredentials.preview.accountID: UploadDefaults(folderPath: TestFolder.photos),
                    SessionCredentials.previewSecond.accountID: UploadDefaults(
                        folderPath: Constants.familyFolder,
                        shouldUploadWithoutAsking: true
                    ),
                ])
                $0.cookieStorage = cookies
            }
            await store.send(.onAppear) { $0.itemCount = 1 }
            await store.receive(\.accountsLoaded) { $0.accounts = [.preview, .previewSecond] }
            await store.receive(\.sessionLoaded) {
                $0.credentials = .preview
                $0.destination = TestFolder.photos
                $0.phase = .checking
            }
            await store.receive(\.connectionChecked) { $0.phase = .ready }
            #expect(store.state.canChooseAccount)

            await store.send(.accountSelected(SessionCredentials.previewSecond.accountID)) {
                $0.credentials = .previewSecond
                $0.destination = Constants.familyFolder
                $0.phase = .checking
            }
            await store.receive(\.connectionChecked) { $0.phase = .ready }
            #expect(!store.state.shouldUploadWithoutAsking, "choosing an account never uploads on its own")
            #expect(cookies.cookies(for: SessionCredentials.previewSecond.serverBaseURL)?.first?.value == "preview")
        }

        @Test
        func choosingALockedAccountUploadsNothingAndInstallsNoCookie() async {
            let cookies = HTTPCookieStorage
                .sharedCookieStorage(forGroupContainerIdentifier: "share-tests-\(TestID.name())")
            let locked = SessionCredentials.previewSecond.locked
            let store = TestStore(initialState: ShareUploadFeature.State()) {
                ShareUploadFeature()
            } withDependencies: {
                $0.sharedItems.count = { 1 }
                $0.authClient.loadSession = { .preview }
                $0.authClient.listSessions = { [.preview, locked] }
                $0.authClient.me = { _ in Self.user }
                $0.uploadDefaults = .inMemory([:])
                $0.cookieStorage = cookies
            }
            await store.send(.onAppear) { $0.itemCount = 1 }
            await store.receive(\.accountsLoaded) { $0.accounts = [.preview, locked] }
            await store.receive(\.sessionLoaded) {
                $0.credentials = .preview
                $0.phase = .checking
            }
            await store.receive(\.connectionChecked) { $0.phase = .ready }

            await store.send(.accountSelected(locked.accountID)) {
                $0.credentials = locked
                $0.phase = .locked
            }
            #expect(!store.state.canUpload)
            #expect(cookies.cookies(for: locked.serverBaseURL)?.isEmpty ?? true)
        }

        @Test
        func oneAccountHasNoPicker() async {
            let store = store(count: 1)
            await store.send(.onAppear) { $0.itemCount = 1 }
            await store.receive(\.accountsLoaded) { $0.accounts = [credentials] }
            await store.receive(\.sessionLoaded) {
                $0.credentials = credentials
                $0.phase = .checking
            }
            await store.receive(\.connectionChecked) { $0.phase = .ready }
            #expect(!store.state.canChooseAccount)
            await store.send(.accountSelected(TestUser.someoneElse))
            #expect(store.state.credentials == .preview)
        }

        @Test
        func pickingAnotherAccountWhileTheFolderIsBeingCheckedNeverUploadsToIt() async {
            let calls = Calls()
            let gate = AsyncGate()
            let store = twoAccountStore(calls: calls) { _, _ in
                try await gate.wait()
                return Self.listing()
            }
            await store.send(.onAppear) { $0.itemCount = 1 }
            await store.receive(\.accountsLoaded) { $0.accounts = [.preview, .previewSecond] }
            await store.receive(\.sessionLoaded) {
                $0.credentials = .preview
                $0.destination = TestFolder.photos
                $0.shouldUploadWithoutAsking = true
                $0.phase = .checking
            }
            await store.receive(\.connectionChecked)

            await store.send(.accountSelected(SessionCredentials.previewSecond.accountID)) {
                $0.credentials = .previewSecond
                $0.destination = Constants.familyFolder
                $0.shouldUploadWithoutAsking = false
            }
            gate.open()
            await store.receive(\.connectionChecked) { $0.phase = .ready }
            await store.finish()

            #expect(calls.all.isEmpty, "the first account's folder result must not start an upload to the second")
            #expect(store.state.phase == .ready)
            #expect(store.state.credentials == .previewSecond)
            #expect(store.state.destination == Constants.familyFolder)
        }

        @Test
        func aFolderResultForAnotherAccountIsDroppedWhateverItSays() async {
            var state = ShareUploadFeature.State()
            state.phase = .checking
            state.credentials = .previewSecond
            state.destination = Constants.familyFolder
            let checking = TestStore(initialState: state) { ShareUploadFeature() }

            await checking.send(.defaultFolderChecked(accountID: SessionCredentials.preview.accountID, .usable))
            await checking.send(.defaultFolderChecked(accountID: SessionCredentials.preview.accountID, .unavailable))
            await checking.send(.defaultFolderChecked(accountID: SessionCredentials.preview.accountID, .signedOut))
            #expect(
                checking.state.destination == Constants.familyFolder,
                "another account's missing folder never wipes this one's"
            )
            #expect(checking.state.folderPicker == nil)
            #expect(checking.state.phase == .checking)

            await checking.send(.defaultFolderChecked(
                accountID: SessionCredentials.previewSecond.accountID,
                .signedOut
            )) {
                $0.phase = .signedOut
            }
        }
    }
}

private enum Constants {
    static let familyFolder = "Family"
}
