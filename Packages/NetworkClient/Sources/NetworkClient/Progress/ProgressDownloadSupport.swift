import CoreModels
import Foundation

/// Shares a started task (a download, or a streamed read) with the cancellation handler wrapping
/// it, so cancelling the Swift task cancels the URLSession task. Handles the race where
/// cancellation arrives before the task is even created.
final class DownloadTaskHolder: @unchecked Sendable {
    private enum State {
        case idle, running(URLSessionTask), cancelled
    }

    private let lock = NSLock()
    private var state = State.idle

    /// Stores the started task, or returns `false` if cancellation already arrived (the caller then
    /// cancels the task immediately instead of resuming it).
    func store(_ task: URLSessionTask) -> Bool {
        lock.withLock {
            if case .cancelled = state {
                return false
            }
            state = .running(task)
            return true
        }
    }

    func cancel() {
        lock.withLock {
            if case let .running(task) = state {
                task.cancel()
            }
            state = .cancelled
        }
    }
}

/// Rate limits transfer progress so a fast transfer doesn't fire the callback thousands of times.
/// The KVO progress observation can be invoked from any thread, so the timestamp is lock guarded.
/// A completed transfer always passes through.
final class ProgressThrottle: @unchecked Sendable {
    private let lock = NSLock()
    private let onProgress: @Sendable (TransferProgress) -> Void
    private let minInterval: TimeInterval
    private var lastEmit = 0.0

    init(minInterval: TimeInterval = 0.1, onProgress: @escaping @Sendable (TransferProgress) -> Void) {
        self.minInterval = minInterval
        self.onProgress = onProgress
    }

    func report(_ progress: TransferProgress) {
        lock.lock()
        let now = CFAbsoluteTimeGetCurrent()
        let shouldEmit = progress.isComplete || now - lastEmit >= minInterval
        if shouldEmit {
            lastEmit = now
        }
        lock.unlock()
        guard shouldEmit else { return }
        onProgress(progress)
    }
}

/// Holds the KVO progress observation for the lifetime of a download and tears it down exactly once,
/// from whichever of the completion handler or cancellation runs first.
final class ProgressObservationBox: @unchecked Sendable {
    private let lock = NSLock()
    private var observation: NSKeyValueObservation?

    func set(_ observation: NSKeyValueObservation) {
        lock.withLock {
            self.observation = observation
        }
    }

    func invalidate() {
        lock.lock()
        let toInvalidate = observation
        observation = nil
        lock.unlock()
        toInvalidate?.invalidate()
    }
}
