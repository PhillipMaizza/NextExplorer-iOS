import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import Localization
import NetworkClient

private enum Constants {
    /// A PKCS#12 bundle is a few kilobytes. Anything past this was picked by mistake, so it is
    /// refused before it is read into memory.
    static let maxFileBytes = 1024 * 1024
}

/// Shows, installs, replaces and removes the client certificate the app presents to one server.
/// Shared by the login screen (a server that refuses the handshake) and Settings.
@Reducer
public struct ClientCertificateFeature {
    public enum Status: Equatable, Sendable {
        case loading
        case empty
        case installed(ClientCertificateSummary)
    }

    public enum Failure: Equatable, Sendable {
        case wrongPassword
        case invalidFile
        case noIdentity
        case storage
        case unreadable
        case removal

        init(_ error: ClientCertificateImportError) {
            switch error {
            case .wrongPassword: self = .wrongPassword
            case .invalidFile: self = .invalidFile
            case .noIdentity: self = .noIdentity
            case .storage: self = .storage
            }
        }
    }

    public enum ImportPhase: Equatable, Sendable {
        case idle
        case importing
        case failed(Failure)
    }

    public struct PendingFile: Equatable, Sendable {
        var name: String
        let data: Data
    }

    public enum Presentation: Equatable, Sendable {
        case fileImporter
        case removalConfirmation
    }

    @ObservableState
    public struct State: Equatable {
        let origin: ClientCertificateOrigin
        var status: Status
        var pendingFile: PendingFile?
        var passphrase: String
        var importPhase: ImportPhase
        var presentation: Presentation?

        public init(
            origin: ClientCertificateOrigin,
            status: Status = .loading,
            pendingFile: PendingFile? = nil,
            passphrase: String = "",
            importPhase: ImportPhase = .idle,
            presentation: Presentation? = nil
        ) {
            self.origin = origin
            self.status = status
            self.pendingFile = pendingFile
            self.passphrase = passphrase
            self.importPhase = importPhase
            self.presentation = presentation
        }

        var serverName: String {
            origin.port == DefaultPort.https ? origin.host : "\(origin.host):\(origin.port)"
        }

        var installedSummary: ClientCertificateSummary? {
            guard case let .installed(summary) = status else { return nil }
            return summary
        }

        var introText: String {
            installedSummary == nil ? L10n.ClientCertificate.intro : L10n.ClientCertificate.installedIntro
        }

        var isDirty: Bool {
            pendingFile != nil || !passphrase.isEmpty
        }

        var isImporting: Bool {
            importPhase == .importing
        }

        var failure: Failure? {
            guard case let .failed(failure) = importPhase else { return nil }
            return failure
        }

        var isFileDead: Bool {
            guard let failure, failure.isDeadFile else { return false }
            return failure != .unreadable || pendingFile == nil
        }

        var canInstall: Bool {
            pendingFile != nil && !isImporting && !isFileDead
        }

        enum ConfirmButton: Equatable, Sendable {
            case chooseFile
            case replace
            case install

            var action: Action {
                switch self {
                case .install: .installButtonTapped
                case .chooseFile, .replace: .chooseFileButtonTapped
                }
            }
        }

        var confirmButton: ConfirmButton {
            if pendingFile != nil {
                return .install
            }
            return installedSummary == nil ? .chooseFile : .replace
        }

        var isConfirmButtonEnabled: Bool {
            pendingFile == nil ? status != .loading : canInstall
        }

        mutating func clearPending() {
            pendingFile = nil
            passphrase = ""
            importPhase = .idle
        }
    }

    public enum Action: Equatable, Sendable {
        case onAppear
        case statusLoaded(ClientCertificateSummary?)
        case chooseFileButtonTapped
        case fileImporterPresentationChanged(Bool)
        case filePicked(URL)
        case fileLoaded(PendingFile?)
        case passphraseChanged(String)
        case discardFileButtonTapped
        case installButtonTapped
        case installResponse(Result<ClientCertificateSummary, ClientCertificateImportError>)
        case removeButtonTapped
        case removeCancelled
        case removeConfirmed
        case removeFinished(stillInstalled: ClientCertificateSummary?)
        case closeButtonTapped
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case installed(ClientCertificateSummary)
            case removed
        }
    }

    private enum CancelID {
        case readFile
        case install
    }

    @Dependency(\.clientCertificateClient) var clientCertificateClient
    @Dependency(\.dismiss) var dismiss
    @Dependency(\.pickedFile) var pickedFile

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                let origin = state.origin
                return .run { [client = clientCertificateClient] send in
                    await send(.statusLoaded(client.summary(origin)))
                }

            case let .statusLoaded(summary):
                state.status = summary.map(Status.installed) ?? .empty
                return .none

            case .chooseFileButtonTapped:
                guard !state.isImporting else { return .none }
                state.presentation = .fileImporter
                return .none

            case let .fileImporterPresentationChanged(isPresented):
                if isPresented {
                    state.presentation = .fileImporter
                } else if state.presentation == .fileImporter {
                    state.presentation = nil
                }
                return .none

            case let .filePicked(url):
                state.presentation = nil
                let pickedFile = pickedFile
                return .run { send in
                    let data = await pickedFile.read(url, Constants.maxFileBytes)
                    await send(.fileLoaded(data.map { PendingFile(name: url.lastPathComponent, data: $0) }))
                }
                .cancellable(id: CancelID.readFile, cancelInFlight: true)

            case let .fileLoaded(file):
                guard !state.isImporting else { return .none }
                guard let file else {
                    state.importPhase = .failed(.unreadable)
                    return .none
                }
                state.clearPending()
                state.pendingFile = file
                return .none

            case let .passphraseChanged(passphrase):
                state.passphrase = passphrase
                if case .failed(.wrongPassword) = state.importPhase {
                    state.importPhase = .idle
                }
                return .none

            case .discardFileButtonTapped:
                // An import in flight finishes in the keychain whatever happens here, so the sheet
                // waits for it rather than pretending it was abandoned.
                guard !state.isImporting else { return .none }
                state.clearPending()
                return .cancel(id: CancelID.install)

            case .installButtonTapped:
                guard let file = state.pendingFile, !state.isImporting else { return .none }
                state.importPhase = .importing
                let passphrase = state.passphrase
                let origin = state.origin
                return .run { [client = clientCertificateClient] send in
                    do {
                        let summary = try await client.install(file.data, passphrase, origin)
                        await send(.installResponse(.success(summary)))
                    } catch let error as ClientCertificateImportError {
                        await send(.installResponse(.failure(error)))
                    } catch {
                        await send(.installResponse(.failure(.storage)))
                    }
                }
                .cancellable(id: CancelID.install, cancelInFlight: true)

            case let .installResponse(.success(summary)):
                state.status = .installed(summary)
                state.clearPending()
                return .send(.delegate(.installed(summary)))

            case let .installResponse(.failure(error)):
                state.importPhase = .failed(Failure(error))
                return .none

            case .removeButtonTapped:
                state.presentation = .removalConfirmation
                return .none

            case .removeCancelled:
                state.presentation = nil
                return .none

            case .removeConfirmed:
                state.presentation = nil
                let origin = state.origin
                return .run { [client = clientCertificateClient] send in
                    await client.remove(origin)
                    await send(.removeFinished(stillInstalled: client.summary(origin)))
                }

            case let .removeFinished(stillInstalled):
                if let stillInstalled {
                    state.status = .installed(stillInstalled)
                    state.importPhase = .failed(.removal)
                    return .none
                }
                state.status = .empty
                return .send(.delegate(.removed))

            case .closeButtonTapped:
                guard !state.isImporting else { return .none }
                return .run { [dismiss] _ in await dismiss() }

            case .delegate:
                return .none
            }
        }
    }
}
