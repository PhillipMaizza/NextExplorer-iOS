import AuthClient
import ComposableArchitecture
import CoreModels
import FilesClient
import Localization
import NetworkClient
import ShareUploads

extension ShareUploadFeature {
    enum CancelID { case upload, connection, folder, close }

    func loadSession() -> Effect<Action> {
        let authClient = authClient
        let uploadDefaults = uploadDefaults
        return .run { send in
            do {
                let credentials = try await authClient.loadSession()
                let defaults = credentials.map { uploadDefaults.load($0.accountID) } ?? UploadDefaults()
                await send(.accountsLoaded(authClient.listSessions()))
                await send(.sessionLoaded(credentials, defaults))
            } catch {
                await send(.sessionUnreadable)
            }
        }
    }

    func checkConnection(_ credentials: SessionCredentials, adoptingSession: Bool = false) -> Effect<Action> {
        let authClient = authClient
        return .run { send in
            if adoptingSession {
                authClient.useSession(credentials)
            }
            let check: ConnectionCheck
            do {
                _ = try await authClient.me(credentials.serverBaseURL)
                check = .usable
            } catch AuthClientError.sessionExpired {
                check = .signedOut
            } catch AuthClientError.clientCertificateRequired {
                check = .certificateRequired
            } catch AuthClientError.clientCertificateRejected {
                check = .certificateRejected
            } catch AuthClientError.untrustedServerCertificate {
                check = .serverRefused(.notTrusted)
            } catch AuthClientError.serverCertificateChanged {
                check = .serverRefused(.changed)
            } catch let error as AuthClientError where error.isUnreachable {
                check = .unreachable
            } catch {
                check = .usable
            }
            await send(.connectionChecked(accountID: credentials.accountID, check))
        }
        .cancellable(id: CancelID.connection, cancelInFlight: true)
    }

    func checkDefaultFolder(_ credentials: SessionCredentials, path: String) -> Effect<Action> {
        let filesClient = filesClient
        return .run { send in
            let check: DefaultFolderCheck
            do {
                let listing = try await filesClient.browse(credentials.serverBaseURL, path)
                check = listing.access.canUpload ? .usable : .unavailable
            } catch let error as FilesClientError where error.isNotFound {
                check = .unavailable
            } catch FilesClientError.forbidden {
                check = .unavailable
            } catch FilesClientError.sessionExpired {
                check = .signedOut
            } catch FilesClientError.serverCertificateNotTrusted {
                check = .serverRefused(.notTrusted)
            } catch FilesClientError.serverCertificateChanged {
                check = .serverRefused(.changed)
            } catch {
                if Task.isCancelled {
                    return
                }
                check = .usable
            }
            await send(.defaultFolderChecked(accountID: credentials.accountID, check))
        }
        .cancellable(id: CancelID.folder, cancelInFlight: true)
    }

    func prepare(
        _ state: inout State,
        credentials: SessionCredentials,
        indexes: [Int]?
    ) -> Effect<Action> {
        state.phase = .preparing
        state.failures = []
        state.progress = PreparationProgress()
        state.preparingTotal = indexes?.count ?? state.itemCount
        let destination = state.destination
        let renames = state.renames
        let sharedItems = sharedItems
        return .run { send in
            do {
                let report = try await sharedItems.prepare(credentials, destination, indexes, renames) { progress in
                    Task { await send(.progressed(progress)) }
                }
                await send(.preparationFinished(.success(report)))
            } catch {
                if Task.isCancelled {
                    return
                }
                await send(.preparationFinished(.failure(UploadFailure())))
            }
        }
        .cancellable(id: CancelID.upload, cancelInFlight: true)
    }

    func startBatch() -> Effect<Action> {
        let sharedItems = sharedItems
        return .run { send in
            let deferred = sharedItems.deferredCount()
            if deferred > 0 {
                await send(.deferredCounted(deferred))
            }
            do {
                try await send(.uploadResponse(.success(sharedItems.start())))
            } catch {
                await send(.uploadResponse(.failure(UploadFailure())))
            }
        }
    }

    func discardBatch() -> Effect<Action> {
        let sharedItems = sharedItems
        return .run { _ in sharedItems.discard() }
    }

    func announceProblem(_ state: State) -> Effect<Action> {
        state.phase.problemMessage.map(announce) ?? .none
    }

    func announce(_ message: String) -> Effect<Action> {
        let accessibility = accessibility
        return .run { _ in accessibility.announce(message) }
    }
}
