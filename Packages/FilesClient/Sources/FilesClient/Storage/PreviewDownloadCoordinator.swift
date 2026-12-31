import Foundation

/// Collapses concurrent downloads that would land in the same cache file into one shared
/// transfer. Keyed by the destination file path, so a PDF's opportunistic thumbnail fetch
/// (`previewFileLowPriority`) and a tap to open of that same PDF (`previewFile`) run the
/// bytes down once and both get the result: instead of two transfers racing on the
/// `moveItem` into the shared slot, where the loser throws a spurious error.
public actor PreviewDownloadCoordinator<Value: Sendable> {
    public enum Abandonment: Sendable {
        case finishes
        case cancels
    }

    private struct Transfer {
        let task: Task<Value, any Error>
        var callerCount = 1
    }

    private var inFlight: [String: Transfer] = [:]
    private let abandonment: Abandonment
    private let onJoin: (@Sendable () -> Void)?
    private let onLeave: (@Sendable () -> Void)?

    /// `onJoin` fires when a call attaches to a transfer already in flight, so tests can wait for the
    /// join instead of guessing at scheduling.
    public init(
        whenAbandoned abandonment: Abandonment = .finishes,
        onJoin: (@Sendable () -> Void)? = nil,
        onLeave: (@Sendable () -> Void)? = nil
    ) {
        self.abandonment = abandonment
        self.onJoin = onJoin
        self.onLeave = onLeave
    }

    /// Runs `work` to produce the file at `fileURL`, unless a call for the same path is
    /// already in progress: in which case this awaits and returns that one's result.
    public func run(
        forFileAt fileURL: URL,
        _ work: @Sendable @escaping () async throws -> Value
    ) async throws -> Value {
        let key = fileURL.path

        let task: Task<Value, any Error>
        if let existing = inFlight[key] {
            task = existing.task
            inFlight[key]?.callerCount += 1
            onJoin?()
        } else {
            task = Task { try await work() }
            inFlight[key] = Transfer(task: task)
        }
        let result = await withTaskCancellationHandler {
            await task.result
        } onCancel: {
            Task { await leave(task, forKey: key) }
        }
        // The first call to resume clears it; a later clear is a harmless
        // no op (already gone, or replaced by a newer download for the same path).
        if inFlight[key]?.task == task {
            inFlight[key] = nil
        }
        return try result.get()
    }

    private func leave(_ task: Task<Value, any Error>, forKey key: String) {
        guard abandonment == .cancels, inFlight[key]?.task == task else { return }
        inFlight[key]?.callerCount -= 1
        if inFlight[key]?.callerCount == 0 {
            inFlight[key] = nil
            task.cancel()
        }
        onLeave?()
    }
}
