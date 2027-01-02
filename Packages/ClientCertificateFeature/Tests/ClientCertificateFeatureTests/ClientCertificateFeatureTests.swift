@testable import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import Foundation
import NetworkClient
import Testing
import TestUtils

@MainActor
@Suite("ClientCertificateFeature", .isolatedDependencies)
struct ClientCertificateFeatureTests {
    private struct InstallCall: Sendable {
        let data: Data
        let passphrase: String
        let origin: ClientCertificateOrigin
    }

    private let origin = ClientCertificateOrigin(host: TestHost.server, port: 8443)
    private let summary = ClientCertificateSummary(subject: TestCertificate.subject, issuer: "Dev CA", expiresAt: nil)
    private let file = ClientCertificateFeature.PendingFile(name: Constants.certificateFileName, data: Data([1, 2, 3]))

    @Test("Appearing loads what is installed")
    func loadsStatus() async {
        let store = TestStore(initialState: ClientCertificateFeature.State(origin: origin)) {
            ClientCertificateFeature()
        } withDependencies: {
            $0.clientCertificateClient = .inMemory([origin: summary])
        }

        await store.send(.onAppear)
        await store.receive(\.statusLoaded) {
            $0.status = .installed(summary)
        }
    }

    @Test("Nothing installed shows the empty state")
    func loadsEmpty() async {
        let store = TestStore(initialState: ClientCertificateFeature.State(origin: origin)) {
            ClientCertificateFeature()
        } withDependencies: {
            $0.clientCertificateClient = .inMemory()
        }

        await store.send(.onAppear)
        await store.receive(\.statusLoaded) {
            $0.status = .empty
        }
    }

    @Test("A picked file asks for its password, and installing reports to the parent")
    func installFlow() async {
        let installed = LockIsolated<InstallCall?>(nil)
        let store = TestStore(initialState: ClientCertificateFeature.State(origin: origin, status: .empty)) {
            ClientCertificateFeature()
        } withDependencies: { [summary] in
            $0.clientCertificateClient.install = { data, passphrase, origin in
                installed.setValue(InstallCall(data: data, passphrase: passphrase, origin: origin))
                return summary
            }
        }

        await store.send(.chooseFileButtonTapped) {
            $0.presentation = .fileImporter
        }
        await store.send(.fileLoaded(file)) {
            $0.pendingFile = file
        }
        await store.send(.passphraseChanged(Constants.passphrase)) {
            $0.passphrase = Constants.passphrase
        }
        await store.send(.installButtonTapped) {
            $0.importPhase = .importing
        }
        await store.receive(\.installResponse) {
            $0.status = .installed(summary)
            $0.pendingFile = nil
            $0.passphrase = ""
            $0.importPhase = .idle
        }
        await store.receive(\.delegate, .installed(summary))
        #expect(installed.value?.data == file.data)
        #expect(installed.value?.passphrase == Constants.passphrase)
        #expect(installed.value?.origin == origin)
    }

    @Test("A wrong password keeps the file and clears once the user edits it")
    func wrongPassword() async {
        let store = TestStore(
            initialState: ClientCertificateFeature.State(
                origin: origin,
                status: .empty,
                pendingFile: file,
                passphrase: TestAccount.rejectedPassword
            )
        ) {
            ClientCertificateFeature()
        } withDependencies: {
            $0.clientCertificateClient.install = { _, _, _ in throw ClientCertificateImportError.wrongPassword }
        }

        await store.send(.installButtonTapped) {
            $0.importPhase = .importing
        }
        await store.receive(\.installResponse) {
            $0.importPhase = .failed(.wrongPassword)
        }
        #expect(store.state.pendingFile == file)
        #expect(store.state.canInstall)
        await store.send(.passphraseChanged(Constants.secondRejectedPassphrase)) {
            $0.passphrase = Constants.secondRejectedPassphrase
            $0.importPhase = .idle
        }
    }

    @Test("A file without a key is reported as such")
    func noIdentity() async {
        let store = TestStore(
            initialState: ClientCertificateFeature.State(origin: origin, status: .empty, pendingFile: file)
        ) {
            ClientCertificateFeature()
        } withDependencies: {
            $0.clientCertificateClient.install = { _, _, _ in throw ClientCertificateImportError.noIdentity }
        }

        await store.send(.installButtonTapped) {
            $0.importPhase = .importing
        }
        await store.receive(\.installResponse) {
            $0.importPhase = .failed(.noIdentity)
        }
    }

    @Test("Installing twice while the first is running is ignored")
    func doubleInstall() async {
        let store = TestStore(
            initialState: ClientCertificateFeature.State(
                origin: origin,
                status: .empty,
                pendingFile: file,
                importPhase: .importing
            )
        ) {
            ClientCertificateFeature()
        }

        await store.send(.installButtonTapped)
    }

    @Test("Dismissing the file importer leaves a pending removal confirmation alone")
    func importerDismissalKeepsConfirmation() async {
        let store = TestStore(
            initialState: ClientCertificateFeature.State(
                origin: origin,
                status: .installed(summary),
                presentation: .removalConfirmation
            )
        ) {
            ClientCertificateFeature()
        }

        await store.send(.fileImporterPresentationChanged(false))
    }

    @Test("Removing asks first, then clears the certificate")
    func removeFlow() async {
        let removed = LockIsolated<ClientCertificateOrigin?>(nil)
        let store = TestStore(
            initialState: ClientCertificateFeature.State(origin: origin, status: .installed(summary))
        ) {
            ClientCertificateFeature()
        } withDependencies: {
            $0.clientCertificateClient.remove = { removed.setValue($0) }
        }

        await store.send(.removeButtonTapped) {
            $0.presentation = .removalConfirmation
        }
        await store.send(.removeCancelled) {
            $0.presentation = nil
        }
        await store.send(.removeButtonTapped) {
            $0.presentation = .removalConfirmation
        }
        await store.send(.removeConfirmed) {
            $0.presentation = nil
        }
        await store.receive(\.removeFinished) {
            $0.status = .empty
        }
        await store.receive(\.delegate, .removed)
        #expect(removed.value == origin)
    }

    @Test("A removal the keychain refused keeps showing the certificate, with an error")
    func failedRemoval() async {
        let store = TestStore(
            initialState: ClientCertificateFeature.State(
                origin: origin,
                status: .installed(summary),
                presentation: .removalConfirmation
            )
        ) {
            ClientCertificateFeature()
        } withDependencies: { [origin, summary] in
            $0.clientCertificateClient = .inMemory([origin: summary])
            $0.clientCertificateClient.remove = { _ in }
        }

        await store.send(.removeConfirmed) {
            $0.presentation = nil
        }
        await store.receive(\.removeFinished) {
            $0.importPhase = .failed(.removal)
        }
    }

    @Test("Closing, discarding or picking again waits while an import is running")
    func busyWhileImporting() async {
        let store = TestStore(
            initialState: ClientCertificateFeature.State(
                origin: origin,
                status: .empty,
                pendingFile: file,
                importPhase: .importing
            )
        ) {
            ClientCertificateFeature()
        }

        await store.send(.closeButtonTapped)
        await store.send(.discardFileButtonTapped)
        await store.send(.chooseFileButtonTapped)
    }

    @Test("Discarding a picked file returns to the overview")
    func discardFile() async {
        let store = TestStore(
            initialState: ClientCertificateFeature.State(
                origin: origin, status: .empty, pendingFile: file, passphrase: "x", importPhase: .failed(.wrongPassword)
            )
        ) {
            ClientCertificateFeature()
        }

        await store.send(.discardFileButtonTapped) {
            $0.pendingFile = nil
            $0.passphrase = ""
            $0.importPhase = .idle
        }
    }

    @Test(
        "A picked file is read with the size limit and kept under its name; an unreadable one fails and keeps the earlier file"
    )
    func pickedFile() async {
        let picked = URL(fileURLWithPath: "/picked/" + Constants.certificateFileName)
        let limits = LockIsolated<[Int?]>([])
        let store = TestStore(initialState: ClientCertificateFeature.State(origin: origin, status: .empty)) {
            ClientCertificateFeature()
        } withDependencies: {
            $0.pickedFile.read = { url, maxBytes in
                limits.withValue { $0.append(maxBytes) }
                return url == picked ? Data([9, 8, 7]) : nil
            }
        }

        await store.send(.filePicked(picked))
        await store.receive(\.fileLoaded) {
            $0.pendingFile = .init(name: Constants.certificateFileName, data: Data([9, 8, 7]))
        }
        await store.send(.filePicked(URL(fileURLWithPath: "/picked/other.p12")))
        await store.receive(\.fileLoaded) {
            $0.importPhase = .failed(.unreadable)
        }
        #expect(limits.value == [1024 * 1024, 1024 * 1024])
    }

    @Test("The confirm button follows the installed certificate and any picked file")
    func confirmButton() {
        let empty = ClientCertificateFeature.State(origin: origin, status: .empty)
        let installed = ClientCertificateFeature.State(origin: origin, status: .installed(summary))
        var picked = empty
        picked.pendingFile = file
        var importing = picked
        importing.importPhase = .importing
        #expect(ClientCertificateFeature.State(origin: origin).confirmButton == .chooseFile)
        #expect(!ClientCertificateFeature.State(origin: origin).isConfirmButtonEnabled)
        #expect(empty.confirmButton == .chooseFile)
        #expect(empty.isConfirmButtonEnabled)
        #expect(installed.confirmButton == .replace)
        #expect(installed.isConfirmButtonEnabled)
        #expect(picked.confirmButton == .install)
        #expect(picked.isConfirmButtonEnabled)
        #expect(importing.confirmButton == .install)
        #expect(!importing.isConfirmButtonEnabled)
    }

    @Test("The server name hides the default port")
    func serverName() {
        #expect(ClientCertificateFeature.State(origin: .init(host: TestHost.shortHost, port: 443))
            .serverName == TestHost.shortHost)
        #expect(ClientCertificateFeature.State(origin: origin).serverName == TestHost.serverWithPort)
    }

    @Test("An error that is not a known import problem is reported as a storage failure and keeps the file")
    func anUnexpectedInstallErrorIsAStorageFailure() async {
        let store = TestStore(
            initialState: ClientCertificateFeature.State(origin: origin, status: .empty, pendingFile: file)
        ) {
            ClientCertificateFeature()
        } withDependencies: {
            $0.clientCertificateClient.install = { _, _, _ in throw URLError(.cannotWriteToFile) }
        }

        await store.send(.installButtonTapped) {
            $0.importPhase = .importing
        }
        await store.receive(\.installResponse) {
            $0.importPhase = .failed(.storage)
        }
        #expect(store.state.pendingFile == file)
        #expect(store.state.failure == .storage)
    }
}

private enum Constants {
    static let certificateFileName = "dev.p12"
    static let passphrase = "secret"
    static let secondRejectedPassphrase = "nope2"
}

extension ClientCertificateFeatureTests {
    @Test("A file that finishes reading during an import changes nothing", arguments: [true, false])
    func aFileLoadedWhileImportingIsIgnored(isReadable: Bool) async {
        var importing = ClientCertificateFeature.State(origin: origin, status: .empty)
        importing.pendingFile = file
        importing.importPhase = .importing
        let store = TestStore(initialState: importing) { ClientCertificateFeature() }

        await store.send(.fileLoaded(isReadable ? file : nil))
    }

    @Test("A file that can never install offers no Install; an unreadable second pick keeps the first", arguments: [
        (ClientCertificateFeature.Failure.invalidFile, false),
        (.noIdentity, false),
        (.unreadable, true),
        (.wrongPassword, true),
        (.storage, true),
    ])
    func onlyAFileThatCanInstallOffersIt(failure: ClientCertificateFeature.Failure, canInstall: Bool) {
        let state = ClientCertificateFeature.State(
            origin: origin,
            status: .empty,
            pendingFile: .init(name: TestValue.report, data: Data()),
            importPhase: .failed(failure)
        )
        #expect(state.canInstall == canInstall)
        #expect(state.isFileDead == !canInstall)
    }
}
