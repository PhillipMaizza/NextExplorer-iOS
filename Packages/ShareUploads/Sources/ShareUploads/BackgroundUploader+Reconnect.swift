import CoreModels
import FilesClient
import Foundation
import NetworkClient
import NXTFoundation

extension BackgroundUploader {
    func pendingBatchIDs() -> [String] {
        FileManager.default.names(in: root).filter(\.isBatchID)
    }

    func hasPendingBatches() -> Bool {
        !pendingBatchIDs().isEmpty
    }

    func sweepTombstones() {
        for name in FileManager.default.names(in: root) where name.hasPrefix(Constants.removingPrefix) {
            let url = root.appendingPathComponent(name, isDirectory: true)
            if Self.isStale(url, now: now()) {
                url.removeQuietly()
            }
        }
    }

    enum PendingAction: Equatable {
        case wait
        case finish
        case report
        case expire
        case reconnect
    }

    static func isYoung(startedAt: Date, touchedAt: Date?, now: Date) -> Bool {
        if now.timeIntervalSince(startedAt) < youngAge {
            return true
        }
        guard let touchedAt else { return false }
        let sinceTouch = now.timeIntervalSince(touchedAt)
        return sinceTouch >= 0 && sinceTouch < heartbeatAge
    }

    static func pendingAction(
        startedAt: Date, touchedAt: Date? = nil, resultCount: Int, fileCount: Int, claimedAt: Date?,
        isUnreported: Bool = false, now: Date
    ) -> PendingAction {
        if let claimedAt {
            if isUnreported, now.timeIntervalSince(claimedAt) > abandonGrace {
                return .report
            }
            return now.timeIntervalSince(claimedAt) > failedRetention ? .expire : .wait
        }
        if resultCount >= fileCount {
            return .finish
        }
        return isYoung(startedAt: startedAt, touchedAt: touchedAt, now: now) ? .wait : .reconnect
    }

    static func isAbandoned(liveTaskCount: Int, startedAt: Date, now: Date) -> Bool {
        liveTaskCount == 0 && now.timeIntervalSince(startedAt) > staleAge
    }

    @discardableResult
    func reconnectPending(sessions: [SessionCredentials] = []) -> Int {
        sweepTombstones()
        var lostCount = 0
        let sessionsByAccount = Dictionary(sessions.map { ($0.accountID, $0) }, uniquingKeysWith: { first, _ in first })
        for id in pendingBatchIDs() {
            let directory = directory(of: id)
            guard let manifest = Manifest.load(from: directory) else {
                if Self.isStale(directory, now: now()) {
                    directory.removeQuietly()
                }
                continue
            }
            let action = Self.pendingAction(
                startedAt: manifest.startedAt,
                touchedAt: Manifest.touchedAt(directory),
                resultCount: Manifest.results(in: directory).count,
                fileCount: manifest.fileNames.count,
                claimedAt: Manifest.claimedAt(directory),
                isUnreported: Manifest.isUnreported(directory),
                now: now()
            )
            switch action {
            case .wait:
                continue
            case .expire:
                lostCount += expire(id: id, manifest: manifest)
            case .finish:
                finishBatch(id: id, manifest: manifest)
            case .report:
                report(id: id, manifest: manifest)
                Manifest.confirmReported(directory)
            case .reconnect:
                reconnect(batchID: id, manifest: manifest, credentials: sessionsByAccount[manifest.accountID])
            }
        }
        return lostCount
    }

    private func expire(id: String, manifest: Manifest) -> Int {
        let directory = directory(of: id)
        let results = Manifest.results(in: directory)
        let lost = manifest.fileNames.indices.filter { results[$0]?.cause != nil }.map { manifest.fileNames[$0] }
        directory.removeQuietly()
        notifications.remove([id])
        UploadNotifier.postExpired(names: lost, using: notifications)
        return lost.count
    }

    func reconnect(batchID: String, manifest: Manifest, credentials: SessionCredentials?) {
        let identifier = Self.identifierPrefix + batchID
        liveTasks(of: identifier) { [self] live in
            let directory = directory(of: batchID)
            let unsent = Self.unsubmittedIndexes(
                manifest: manifest,
                results: Manifest.results(in: directory),
                liveIndexes: live.indexes,
                envelopeExists: { FileManager.default.fileExists(atPath: directory.appendingPathComponent($0).path) }
            )
            if !unsent.isEmpty, let credentials {
                let claimed = lock
                    .withLock { unsent.filter { resubmitted[identifier, default: []].insert($0).inserted } }
                if !claimed.isEmpty {
                    submit(claimed, of: manifest, in: directory, credentials: credentials, batchID: batchID)
                }
                return
            }
            guard Self.isAbandoned(liveTaskCount: live.count, startedAt: manifest.startedAt, now: now()) else { return }
            _ = events.schedule(Self.abandonGrace) { [self] in
                liveTasks(of: identifier) { [self] live in
                    if live.count == 0 {
                        abandonOutstanding(batchID: batchID)
                    }
                }
            }
        }
    }

    static func unsubmittedIndexes(
        manifest: Manifest, results: [Int: UploadResult], liveIndexes: Set<Int>, envelopeExists: (String) -> Bool
    ) -> [Int] {
        manifest.fileNames.indices.filter {
            results[$0] == nil && !liveIndexes.contains($0) && envelopeExists(manifest.envelopes[$0])
        }
    }

    func liveTasks(of identifier: String, completion: @escaping @Sendable (LiveTasks) -> Void) {
        if let queryTasks {
            queryTasks(identifier, completion)
            return
        }
        session(for: identifier).getAllTasks { tasks in
            completion(LiveTasks(
                count: tasks.count,
                indexes: Set(tasks.compactMap { $0.taskDescription.flatMap(Int.init) })
            ))
        }
    }

    func abandonOutstanding(batchID: String) {
        let directory = directory(of: batchID)
        guard let manifest = Manifest.load(from: directory), Manifest.claimedAt(directory) == nil else { return }
        let results = Manifest.results(in: directory)
        for index in manifest.fileNames.indices where results[index] == nil {
            Manifest.record(index: index, result: .abandoned, in: directory)
        }
        finishBatch(id: batchID, manifest: manifest)
    }

    func removeFinished(_ directory: URL) {
        let tombstone = directory.deletingLastPathComponent()
            .appendingPathComponent(Constants.removingPrefix + UUID().uuidString, isDirectory: true)
        if (try? files.moveItem(directory, tombstone)) != nil {
            files.removeItem(tombstone)
        } else {
            Manifest.removeKeepingClaim(directory, using: files.removeItem)
        }
    }

    static func isStale(_ directory: URL, now: Date) -> Bool {
        guard let modified = directory.modifiedAt else { return true }
        return now.timeIntervalSince(modified) > staleAge
    }

    func cancel(keepingAccounts accountIDs: Set<String>) {
        deferredUploads?.discard(keepingAccounts: accountIDs)
        sweepTombstones()
        var cancelled: [String] = []
        for id in pendingBatchIDs() {
            let directory = directory(of: id)
            if let manifest = Manifest.load(from: directory) {
                if accountIDs.contains(manifest.accountID) {
                    continue
                }
            } else if !Self.isStale(directory, now: now()) {
                continue
            }
            directory.removeQuietly()
            cancelled.append(id)
            let identifier = Self.identifierPrefix + id
            session(for: identifier).invalidateAndCancel()
            lock.withLock {
                sessions[identifier] = nil
            }
        }
        if !cancelled.isEmpty {
            notifications.remove(cancelled)
        }
        for accountID in accountsNeedingSignIn().subtracting(accountIDs) {
            clearNeedsSignIn(accountID: accountID)
        }
    }
}
