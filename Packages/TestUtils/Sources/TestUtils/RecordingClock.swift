import Foundation
import Synchronization

public final class RecordingClock: Clock, Sendable {
    private let start = ContinuousClock.now
    private let recorded = Mutex<[Duration]>([])

    public init() {}

    public var now: ContinuousClock.Instant {
        start
    }

    public var minimumResolution: Duration {
        .zero
    }

    public var sleeps: [Duration] {
        recorded.withLock { $0 }
    }

    public func sleep(until deadline: ContinuousClock.Instant, tolerance _: Duration?) async throws {
        recorded.withLock { $0.append(start.duration(to: deadline)) }
    }
}
