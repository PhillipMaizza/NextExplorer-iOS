import CoreModels
import Dependencies
import DependenciesMacros
import Foundation

@DependencyClient
public struct ShareUploadsClient: Sendable {
    /// Stops and deletes every pending batch of an account not in `accountIDs`.
    public var cancel: @Sendable (_ keepingAccounts: Set<String>) -> Void
    /// Accounts a share upload was refused for (401), so the app can ask them to sign in again.
    public var accountsNeedingSignIn: @Sendable () -> Set<String> = { [] }
    public var clearNeedsSignIn: @Sendable (_ accountID: String) -> Void
    /// Once an account's session is valid again: sends the files the server refused as signed out.
    public var retryRefused: @Sendable (_ credentials: SessionCredentials) -> Int = { _ in 0 }
    /// Big files the extension kept for the app, for `accountID`, still where the extension left them.
    public var pendingDeferred: @Sendable (_ accountID: String) -> [DeferredUpload] = { _ in [] }
    public var handleEvents: @Sendable (_ identifier: String, _ completion: @escaping @Sendable () -> Void)
        -> Bool = { _, _ in false }
    public var hasPendingBatches: @Sendable () -> Bool = { false }
    public var reconnect: @Sendable (_ sessions: [SessionCredentials]) async -> Int = { _ in 0 }
    public var accountID: @Sendable (_ batchID: String) -> String?
    public var retryFailed: @Sendable (_ batchID: String, _ credentials: SessionCredentials) -> Int = { _, _ in 0 }
    public var makeBatch: @Sendable (_ credentials: SessionCredentials, _ destination: String) throws -> UploadBatch
    public var start: @Sendable (_ batch: UploadBatch) throws -> Void
    public var discard: @Sendable (_ batch: UploadBatch) -> Void
}

extension ShareUploadsClient: DependencyKey {
    public static let liveValue = ShareUploadsClient(
        cancel: { BackgroundUploader.shared.cancel(keepingAccounts: $0) },
        accountsNeedingSignIn: { BackgroundUploader.shared.accountsNeedingSignIn() },
        clearNeedsSignIn: { BackgroundUploader.shared.clearNeedsSignIn(accountID: $0) },
        retryRefused: { BackgroundUploader.shared.retryRefused(credentials: $0) },
        pendingDeferred: { accountID in
            DeferredUploads.live?.pending(accountID: accountID) { UploadNotifier.postExpired(names: $0) } ?? []
        },
        handleEvents: { identifier, completion in
            guard BackgroundUploader.ownsSession(identifier) else { return false }
            BackgroundUploader.shared.handleEvents(forSession: identifier, completion: completion)
            return true
        },
        hasPendingBatches: { BackgroundUploader.shared.hasPendingBatches() },
        reconnect: {
            let lostCount = BackgroundUploader.shared.reconnectPending(sessions: $0)
            return await UploadNotifier.unseen(lostCount)
        },
        accountID: { BackgroundUploader.shared.accountID(ofBatch: $0) },
        retryFailed: { BackgroundUploader.shared.retryFailed(batchID: $0, credentials: $1) },
        makeBatch: { try BackgroundUploader.shared.makeBatch(credentials: $0, destination: $1) },
        start: { try BackgroundUploader.shared.start($0) },
        discard: { BackgroundUploader.shared.discard($0) }
    )

    public static let testValue = ShareUploadsClient(
        cancel: { _ in },
        accountsNeedingSignIn: { [] },
        clearNeedsSignIn: { _ in },
        retryRefused: { _ in 0 },
        pendingDeferred: { _ in [] },
        handleEvents: { _, _ in false },
        hasPendingBatches: { false },
        reconnect: { _ in 0 },
        accountID: { _ in nil },
        retryFailed: { _, _ in 0 },
        makeBatch: { _, _ in throw CocoaError(.fileNoSuchFile) },
        start: { _ in },
        discard: { _ in }
    )
}

public extension DependencyValues {
    var shareUploads: ShareUploadsClient {
        get { self[ShareUploadsClient.self] }
        set { self[ShareUploadsClient.self] = newValue }
    }
}
