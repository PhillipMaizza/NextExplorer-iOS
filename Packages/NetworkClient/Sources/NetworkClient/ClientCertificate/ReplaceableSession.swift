import Foundation
import Synchronization

/// A URLSession that is swapped for a brand new one whenever a client certificate changes.
/// Flushing or resetting a session is not enough: it keeps its TLS session cache, so the next
/// connection resumes the old handshake and the server still sees the identity that was just
/// removed or replaced. A new session starts with an empty cache and handshakes from scratch.
final class ReplaceableSession: Sendable {
    private let configuration: URLSessionConfiguration
    private let delegate: URLSessionDelegate
    private let session: Mutex<URLSession>

    init(configuration: URLSessionConfiguration, delegate: URLSessionDelegate) {
        self.configuration = configuration
        self.delegate = delegate
        session = Mutex(URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil))
    }

    func makeTask<Task: URLSessionTask>(_ make: (URLSession) -> Task) -> Task {
        session.withLock { make($0) }
    }

    func flush() async {
        await withCheckedContinuation { continuation in
            session.withLock { $0.flush { continuation.resume() } }
        }
    }

    /// Requests already running finish on the old session; signing out (`cancelsRunningTasks`)
    /// stops them too, so nothing keeps talking as the previous user.
    func replace(cancelsRunningTasks: Bool) {
        let new = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
        let old = session.withLock { session in
            defer { session = new }
            return session
        }
        if cancelsRunningTasks {
            old.invalidateAndCancel()
        } else {
            old.finishTasksAndInvalidate()
        }
    }
}
