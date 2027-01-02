import CoreModels
import FilesClient
import Foundation
import NetworkClient

extension BackgroundUploader {
    static func result(response: HTTPURLResponse?, error: (any Error)?) -> UploadResult {
        if error == nil, let response, HTTPStatus.success.contains(response.statusCode) {
            return .success
        }
        return .failure(.classify(statusCode: response?.statusCode, error: error))
    }

    func complete(batchID: String, index: Int, result: UploadResult) {
        let directory = directory(of: batchID)
        guard let manifest = Manifest.load(from: directory), manifest.envelopes.indices.contains(index) else { return }
        let isCorrection = result == .success
            && Manifest.claimedAt(directory) != nil
            && Manifest.results(in: directory)[index]?.cause != nil
        if result == .failure(.unauthorized) {
            flagNeedsSignIn(accountID: manifest.accountID)
        }
        if result == .failure(.tooLarge) {
            let envelope = directory.appendingPathComponent(manifest.envelopes[index])
            DeferredUploads.learnRefusal(
                ofBytes: DiskSpace.size(of: envelope), serverURL: manifest.serverURL, defaults: defaults
            )
        }
        let results = Manifest.record(index: index, result: result, in: directory)
        if result == .success || result == .failure(.tooLarge) {
            removeEnvelope(directory.appendingPathComponent(manifest.envelopes[index]))
        }
        if isCorrection {
            report(id: batchID, manifest: manifest)
            return
        }
        guard results.count >= manifest.fileNames.count else { return }
        finishBatch(id: batchID, manifest: manifest)
    }

    func finishBatch(id: String, manifest: Manifest) {
        guard Manifest.claim(directory(of: id)) else { return }
        report(id: id, manifest: manifest)
        Manifest.confirmReported(directory(of: id))
    }

    func report(id: String, manifest: Manifest) {
        let directory = directory(of: id)
        let results = Manifest.results(in: directory)
        let failures: [FailedUpload] = manifest.fileNames.indices.compactMap { index in
            results[index]?.cause.map { FailedUpload(name: manifest.fileNames[index], cause: $0) }
        }
        notifier.batchFinished(BatchOutcome(
            batchID: id,
            accountID: manifest.accountID,
            host: manifest.serverURL.host ?? manifest.serverURL.absoluteString,
            destination: manifest.destination,
            uploaded: manifest.fileNames.count - failures.count,
            failures: failures
        ))
        if failures.isEmpty {
            removeFinished(directory)
        }
        let identifier = Self.identifierPrefix + id
        let session = lock.withLock { sessions.removeValue(forKey: identifier) }
        session?.finishTasksAndInvalidate()
    }
}
