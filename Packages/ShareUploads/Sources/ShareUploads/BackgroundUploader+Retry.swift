import CoreModels
import FilesClient
import Foundation
import NetworkClient

extension BackgroundUploader {
    @discardableResult
    func retryFailed(batchID: String, credentials: SessionCredentials) -> Int {
        retryFailed(batchID: batchID, credentials: credentials, causes: nil)
    }

    @discardableResult
    func retryRefused(credentials: SessionCredentials) -> Int {
        pendingBatchIDs().reduce(0) { total, id in
            Manifest.claimedAt(directory(of: id)) == nil
                ? total
                : total + retryFailed(batchID: id, credentials: credentials, causes: [.unauthorized])
        }
    }

    func retryFailed(
        batchID: String,
        credentials: SessionCredentials,
        causes: Set<UploadFailureCause>?
    ) -> Int {
        guard batchID.isBatchID else { return 0 }
        return retryLock.withLock { _ in
            let directory = directory(of: batchID)
            guard var manifest = Manifest.load(from: directory),
                  manifest.accountID == credentials.accountID else { return 0 }
            let results = Manifest.results(in: directory)
            let failed = manifest.fileNames.indices.filter {
                guard let cause = results[$0]?.cause, cause != .tooLarge, causes?.contains(cause) ?? true
                else { return false }
                return FileManager.default
                    .fileExists(atPath: directory.appendingPathComponent(manifest.envelopes[$0]).path)
            }
            guard !failed.isEmpty else {
                let isSending = Manifest.claimedAt(directory) == nil
                return isSending ? manifest.fileNames.count - results.count : 0
            }
            manifest.startedAt = now()
            guard (try? manifest.save(in: directory)) != nil else { return 0 }
            Manifest.releaseClaim(directory)
            Manifest.clearResults(failed, in: directory)
            clearNeedsSignIn(accountID: credentials.accountID)
            notifications.remove([batchID])
            submit(failed, of: manifest, in: directory, credentials: credentials, batchID: batchID)
            return failed.count
        }
    }

    func accountID(ofBatch batchID: String) -> String? {
        guard batchID.isBatchID else { return nil }
        return Manifest.load(from: directory(of: batchID))?.accountID
    }

    func accountsNeedingSignIn() -> Set<String> {
        Set(defaults.dictionaryRepresentation().keys.compactMap { key in
            key.hasPrefix(Self.signInFlagPrefix) ? String(key.dropFirst(Self.signInFlagPrefix.count)) : nil
        })
    }

    func clearNeedsSignIn(accountID: String) {
        defaults.removeObject(forKey: Self.signInFlagPrefix + accountID)
    }

    func flagNeedsSignIn(accountID: String) {
        defaults.set(true, forKey: Self.signInFlagPrefix + accountID)
    }
}
