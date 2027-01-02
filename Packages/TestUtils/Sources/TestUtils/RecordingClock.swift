import Foundation
import Synchronization

final class RecordingClock: Clock, Sendable {
    private let start = ContinuousClock.now
    private let recorded = Mutex<[Duration]>([])

    var now: ContinuousClock.Instant {
        start
    }

    var minimumResolution: Duration {
        .zero
    }

    var sleeps: [Duration] {
        recorded.withLock { $0 }
    }

    func sleep(until deadline: ContinuousClock.Instant, tolerance _: Duration?) async throws {
        recorded.withLock { $0.append(start.duration(to: deadline)) }
    }
}
