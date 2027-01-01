import ComposableArchitecture
import Foundation

public protocol TransferJob: Identifiable where ID == UUID {
    var status: TransferJobStatus { get set }
}

public protocol TransferJobQueue {
    associatedtype Job: TransferJob
    var jobs: IdentifiedArrayOf<Job> { get set }
}

public extension TransferJobQueue {
    var isActive: Bool {
        jobs.contains { !$0.status.isTerminal }
    }

    var failedCount: Int {
        jobs.filter(\.status.isFailed).count
    }

    var canRetryFailed: Bool {
        jobs.contains { $0.status.canRetry }
    }

    var isBarVisible: Bool {
        isActive || failedCount > 0
    }

    var currentJob: Job? {
        jobs.first { $0.status == .running }
    }

    var completedCount: Int {
        jobs.count { $0.status == .completed }
    }

    var hasClearableJobs: Bool {
        jobs.contains { $0.status.isTerminal }
    }

    var hasCompletedJobs: Bool {
        jobs.contains { $0.status == .completed }
    }

    var remainingCount: Int {
        jobs.count { !$0.status.isTerminal }
    }

    var hasLandedWhileActive: Bool {
        isActive && completedCount > 0
    }

    mutating func enqueue(_ added: [Job]) -> Bool {
        guard !added.isEmpty else { return false }
        if !isActive {
            jobs.removeAll { $0.status.isTerminal && !$0.status.isInterrupted }
        }
        jobs.append(contentsOf: added)
        return true
    }

    mutating func startNextQueued() -> Job? {
        guard currentJob == nil, let next = jobs.first(where: { $0.status == .queued }) else { return nil }
        jobs[id: next.id]?.status = .running
        return next
    }

    mutating func removeJob(id: UUID) -> Bool {
        let wasPending = jobs[id: id].map { !$0.status.isTerminal } ?? false
        jobs.remove(id: id)
        return wasPending && !isActive && completedCount > 0
    }

    mutating func requeueFailed(id: UUID? = nil, reset: (inout Job) -> Void) -> Bool {
        let failed = jobs.filter { $0.status.canRetry && (id == nil || $0.id == id) }
        for job in failed {
            guard var requeued = jobs[id: job.id] else { continue }
            requeued.status = .queued
            reset(&requeued)
            jobs[id: job.id] = requeued
        }
        return !failed.isEmpty
    }

    @discardableResult
    mutating func removeJobs(where shouldRemove: (TransferJobStatus) -> Bool) -> [Job] {
        let removed = jobs.filter { shouldRemove($0.status) }
        jobs.removeAll { shouldRemove($0.status) }
        return Array(removed)
    }
}
