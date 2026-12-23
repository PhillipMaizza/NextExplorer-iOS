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

/// Connection check, certificate problems and account switching. Nested in `ShareUploadFeatureTests` so it inherits
/// `.serialized` with every other share upload suite.
extension ShareUploadFeatureTests {
    @MainActor
    @Suite(.isolatedDependencies)
    struct ShareUploadConnectionTests: ShareUploadHarness {
        @Test(arguments: [
            (AuthClientError.clientCertificateRequired, ShareUploadFeature.Phase.certificateRequired),
            (AuthClientError.clientCertificateRejected, ShareUploadFeature.Phase.certificateRejected),
            (
                AuthClientError.untrustedServerCertificate(PresentedCertificate(
                    subject: TestHost.example, certificateData: Data(), publicKey: Data(),
                    origin: ClientCertificateOrigin(host: TestHost.server, port: 8443)
                )),
                ShareUploadFeature.Phase.serverRefused(.notTrusted)
            ),
            (
                AuthClientError.serverCertificateChanged,
                ShareUploadFeature.Phase.serverRefused(.changed)
            ),
        ])
        func aCertificateProblemStopsBeforeAnythingIsSent(
            error: AuthClientError,
            phase: ShareUploadFeature.Phase
        ) async {
            let calls = Calls()
            let store = TestStore(initialState: ShareUploadFeature.State()) {
                ShareUploadFeature()
            } withDependencies: {
                $0.sharedItems.count = { 1 }
                $0.sharedItems.prepare = { _, destination, _, _, _ in
                    calls.record(indexes: nil, folder: destination)
                    return PreparationReport(stagedCount: 1, failures: [])
                }
                $0.authClient.loadSession = { .preview }
                $0.authClient.listSessions = { [.preview] }
                $0.authClient.me = { _ in throw error }
                $0.uploadDefaults = .inMemory([SessionCredentials.preview.accountID: UploadDefaults(
                    folderPath: SampleName.photos,
                    shouldUploadWithoutAsking: true
                )])
            }
            await store.send(.onAppear) { $0.itemCount = 1 }
            await store.receive(\.accountsLoaded) { $0.accounts = [.preview] }
            await store.receive(\.sessionLoaded) {
                $0.credentials = .preview
                $0.destination = SampleName.photos
                $0.entry = .direct
                $0.phase = .checking
            }
            await store.receive(\.connectionChecked) { $0.phase = phase }
            await store.finish()
            #expect(calls.all.isEmpty, "even Upload Without Asking sends nothing")
            var state = store.state
            state.canOpenApp = true
            #expect(state.confirmControl == .openApp)
        }

        @Test
        func tryAgainAfterACertificateProblemChecksTheConnectionAgain() async {
            let error = LockIsolated<AuthClientError?>(.clientCertificateRequired)
            let store = TestStore(initialState: ShareUploadFeature.State()) {
                ShareUploadFeature()
            } withDependencies: {
                $0.sharedItems.count = { 1 }
                $0.authClient.loadSession = { .preview }
                $0.authClient.listSessions = { [.preview] }
                $0.authClient.me = { _ in
                    if let failure = error.value {
                        throw failure
                    }
                    return Self.user
                }
                $0.uploadDefaults = .inMemory()
            }
            await store.send(.onAppear) { $0.itemCount = 1 }
            await store.receive(\.accountsLoaded) { $0.accounts = [.preview] }
            await store.receive(\.sessionLoaded) {
                $0.credentials = .preview
                $0.phase = .checking
            }
            await store.receive(\.connectionChecked) { $0.phase = .certificateRequired }
            error.setValue(nil)
            await store.send(.retryButtonTapped) { $0.phase = .checking }
            await store.receive(\.connectionChecked) { $0.phase = .ready }
        }

        @Test(arguments: [
            ShareUploadFeature.ConnectionCheck.usable, .signedOut, .certificateRequired, .certificateRejected,
        ])
        func aConnectionResultForAnotherAccountIsDroppedWhateverItSays(
            check: ShareUploadFeature
                .ConnectionCheck
        ) async {
            var state = ShareUploadFeature.State()
            state.phase = .checking
            state.credentials = .previewSecond
            state.destination = Constants.familyFolder
            let store = TestStore(initialState: state) { ShareUploadFeature() }
            let stale = SessionCredentials.preview.accountID

            await store.send(.connectionChecked(accountID: stale, check))
            #expect(store.state.phase == .checking, "the old account's answer never settles the new account's check")

            await store.send(.connectionChecked(accountID: SessionCredentials.previewSecond.accountID, .signedOut)) {
                $0.phase = .signedOut
            }
        }

        @Test
        func offlineStillUploadsWithoutAsking() async {
            let calls = Calls()
            let store = TestStore(initialState: ShareUploadFeature.State()) {
                ShareUploadFeature()
            } withDependencies: {
                $0.sharedItems.count = { 1 }
                $0.sharedItems.prepare = { _, destination, indexes, _, _ in
                    calls.record(indexes: indexes, folder: destination)
                    return PreparationReport(stagedCount: 1, failures: [])
                }
                $0.sharedItems.start = { 1 }
                $0.authClient.loadSession = { .preview }
                $0.authClient.listSessions = { [.preview] }
                $0.authClient.me = { _ in throw AuthClientError.network(TestFailure.offline) }
                $0.filesClient.browse = { _, _ in throw FilesClientError.offline }
                $0.uploadDefaults = .inMemory([SessionCredentials.preview.accountID: UploadDefaults(
                    folderPath: SampleName.photos,
                    shouldUploadWithoutAsking: true
                )])
                $0.continuousClock = ImmediateClock()
            }
            await startAutomatic(store, count: 1, connection: .unreachable)
            await store.receive(\.defaultFolderChecked) { $0.phase = .ready }
            await store.receive(\.uploadButtonTapped) {
                $0.phase = .preparing
                $0.preparingTotal = 1
            }
            await store.receive(\.preparationFinished) {
                $0.stagedCount = 1
                $0.phase = .handingOff
            }
            await store.receive(\.uploadResponse.success) { $0.phase = .started }
            await store.receive(.delegate(.close(completed: true)))
            #expect(calls.folders == [SampleName.photos], "the background upload waits for the network")
        }

        @Test
        func uploadIsIgnoredWhileTheServerIsBeingChecked() async {
            let calls = Calls()
            let gate = AsyncGate()
            let store = TestStore(initialState: ShareUploadFeature.State()) {
                ShareUploadFeature()
            } withDependencies: {
                $0.sharedItems.count = { 1 }
                $0.sharedItems.prepare = { _, destination, indexes, _, _ in
                    calls.record(indexes: indexes, folder: destination)
                    return PreparationReport(stagedCount: 1, failures: [])
                }
                $0.authClient.loadSession = { .preview }
                $0.authClient.listSessions = { [.preview] }
                $0.authClient.me = { _ in
                    try await gate.wait()
                    throw AuthClientError.clientCertificateRequired
                }
                $0
                    .uploadDefaults =
                    .inMemory([SessionCredentials.preview.accountID: UploadDefaults(folderPath: SampleName.photos)])
            }
            await store.send(.onAppear) { $0.itemCount = 1 }
            await store.receive(\.accountsLoaded) { $0.accounts = [.preview] }
            await store.receive(\.sessionLoaded) {
                $0.credentials = .preview
                $0.destination = SampleName.photos
                $0.phase = .checking
            }
            await store.send(.uploadButtonTapped)
            #expect(store.state.phase == .checking)
            gate.open()
            await store.receive(\.connectionChecked) { $0.phase = .certificateRequired }
            #expect(calls.all.isEmpty)
        }
    }
}

private enum Constants {
    static let familyFolder = "Family"
}
