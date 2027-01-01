import Foundation
import Synchronization

/// One in flight `loadFileRepresentation`: resumes its continuation exactly once, whichever of
/// the completion handler and a cancellation comes first, and cancels the provider's `Progress`
/// so the copy itself stops. Progress is reported in whole percents at most, so it doesn't flood
/// the store.
final class CancellableLoad: Sendable {
    private enum Constants {
        static let noStep = -1.0
        static let percentSteps = 100.0
    }

    private enum Phase {
        case active, finished, cancelled
    }

    private struct State {
        var continuation: CheckedContinuation<UploadBatch.StagedFile, any Error>?
        var progress: Progress?
        var observation: NSKeyValueObservation?
        var phase = Phase.active
        var lastStep = Constants.noStep
    }

    private let state = Mutex(State())

    /// Whether the result is still wanted (not finished, not cancelled).
    var isActive: Bool {
        state.withLock { $0.phase == .active }
    }

    /// `false` when the task was already cancelled: the continuation was resumed and nothing may start.
    func install(_ continuation: CheckedContinuation<UploadBatch.StagedFile, any Error>) -> Bool {
        let alreadyCancelled = state.withLock {
            if $0.phase == .cancelled {
                return true
            }
            $0.continuation = continuation
            return false
        }
        if alreadyCancelled {
            continuation.resume(throwing: CancellationError())
        }
        return !alreadyCancelled
    }

    func attach(_ progress: Progress?, onFraction: @escaping @Sendable (Double) -> Void) {
        guard let progress else { return }
        let shouldCancel = state.withLock {
            $0.progress = progress
            return $0.phase == .cancelled
        }
        if shouldCancel {
            progress.cancel()
            return
        }
        // `.initial`: whatever was read before this observer existed is reported too.
        let observation = progress.observe(\.fractionCompleted, options: [.initial, .new]) { [weak self] progress, _ in
            guard let self, let step = nextStep(for: progress.fractionCompleted) else { return }
            onFraction(step / Constants.percentSteps)
        }
        state.withLock { $0.observation = observation }
    }

    /// The new whole percent, or `nil` when it did not move.
    private func nextStep(for fraction: Double) -> Double? {
        state.withLock {
            let step = (fraction * Constants.percentSteps).rounded(.down)
            guard step > $0.lastStep else { return nil }
            $0.lastStep = step
            return step
        }
    }

    func finish(_ result: Result<UploadBatch.StagedFile, any Error>) {
        let taken: CheckedContinuation<UploadBatch.StagedFile, any Error>? = state.withLock {
            if $0.phase == .active {
                $0.phase = .finished
            }
            $0.observation = nil
            defer { $0.continuation = nil }
            return $0.continuation
        }
        taken?.resume(with: result)
    }

    func cancel() {
        let (taken, activeProgress): (CheckedContinuation<UploadBatch.StagedFile, any Error>?, Progress?) = state
            .withLock {
                $0.phase = .cancelled
                $0.observation = nil
                defer { $0.continuation = nil }
                return ($0.continuation, $0.progress)
            }
        activeProgress?.cancel()
        taken?.resume(throwing: CancellationError())
    }
}
