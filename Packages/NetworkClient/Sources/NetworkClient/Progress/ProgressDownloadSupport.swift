import CoreModels
import Foundation
import Synchronization

/// Shares a started task (a download, or a streamed read) with the cancellation handler wrapping
/// it, so cancelling the Swift task cancels the URLSession task. Handles the race where
/// cancellation arrives before the task is even created.
final class DownloadTaskHolder: Sendable {
    private enum State {
        case idle, running(URLSessionTask), cancelled
    }

    private let state = Mutex(State.idle)

    /// Stores the started task, or returns `false` if cancellation already arrived (the caller then
    /// cancels the task immediately instead of resuming it).
    func store(_ task: URLSessionTask) -> Bool {
        state.withLock {
            if case .cancelled = $0 {
                return false
            }
            $0 = .running(task)
            return true
        }
    }

    func cancel() {
        state.withLock {
            if case let .running(task) = $0 {
                task.cancel()
            }
            $0 = .cancelled
        }
    }
}

/// Rate limits transfer progress so a fast transfer doesn't fire the callback thousands of times.
/// The KVO progress observation can be invoked from any thread, so the timestamp is lock guarded.
/// A completed transfer always passes through.
final class ProgressThrottle: Sendable {
    private let lastEmit = Mutex(0.0)
    private let onProgress: @Sendable (TransferProgress) -> Void
    private let minInterval: TimeInterval

    init(minInterval: TimeInterval = 0.1, onProgress: @escaping @Sendable (TransferProgress) -> Void) {
        self.minInterval = minInterval
        self.onProgress = onProgress
    }

    func report(_ progress: TransferProgress) {
        let shouldEmit = lastEmit.withLock { lastEmit in
            let now = CFAbsoluteTimeGetCurrent()
            guard progress.isComplete || now - lastEmit >= minInterval else { return false }
            lastEmit = now
            return true
        }
        guard shouldEmit else { return }
        onProgress(progress)
    }
}

/// Holds the KVO progress observation for the lifetime of a download and tears it down exactly once,
/// from whichever of the completion handler or cancellation runs first.
final class ProgressObservationBox: Sendable {
    private let observation = Mutex<NSKeyValueObservation?>(nil)

    func set(_ observation: NSKeyValueObservation) {
        self.observation.withLock { $0 = observation }
    }

    func invalidate() {
        let toInvalidate = observation.withLock { observation in
            defer { observation = nil }
            return observation
        }
        toInvalidate?.invalidate()
    }
}
