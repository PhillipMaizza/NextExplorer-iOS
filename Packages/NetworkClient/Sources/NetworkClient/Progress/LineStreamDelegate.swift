import Foundation
import Synchronization

/// Per task delegate for a response read as it arrives: keeps the chunks, hands each complete line to
/// `onLine`, and reports the whole body (capped at `maxBytes`) once the task ends. It does not
/// implement the auth challenge method, so the session's `URLSessionAuthDelegate` still handles trust.
final class LineStreamDelegate: NSObject, URLSessionDataDelegate, Sendable {
    private struct Received {
        var body = Data()
        var lineStart = 0
        var isTooLarge = false
    }

    private let received = Mutex(Received())
    private let onLine: (@Sendable (Data) -> Void)?
    private let maxBytes: Int
    private let finish: @Sendable (Result<(Data, URLResponse?), any Error>) -> Void

    init(
        maxBytes: Int,
        onLine: (@Sendable (Data) -> Void)? = nil,
        finish: @escaping @Sendable (Result<(Data, URLResponse?), any Error>) -> Void
    ) {
        self.maxBytes = maxBytes
        self.onLine = onLine
        self.finish = finish
    }

    func urlSession(_: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        received.withLock { state in
            guard !state.isTooLarge else { return }
            state.body.append(data)
            guard state.body.count <= maxBytes else {
                state.isTooLarge = true
                dataTask.cancel()
                return
            }
            guard let onLine else { return }
            while let newline = state.body[state.lineStart...].firstIndex(of: UInt8(ascii: "\n")) {
                onLine(Data(state.body[state.lineStart ..< newline]))
                state.lineStart = newline + 1
            }
        }
    }

    func urlSession(_: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        let (body, isTooLarge) = received.withLock { ($0.body, $0.isTooLarge) }
        if isTooLarge {
            finish(.failure(NetworkError.responseTooLarge))
        } else if let error {
            finish(.failure(error))
        } else {
            finish(.success((body, task.response)))
        }
    }
}
