import Synchronization
import TestUtils

public final class HeldCall: Sendable {
    private struct State {
        var count = 0
        var hasEnded = false
        var heldCalls = Int.max
        var failure: (any Error)?
        var waiter: (count: Int, continuation: CheckedContinuation<Bool, Never>)?
    }

    private let state = Mutex(State())
    private let gate = AsyncGate()

    public init() {}

    public var count: Int {
        state.withLock { $0.count }
    }

    public func callAsFunction() async throws {
        let (number, waiter) = state.withLock { state -> (Int, CheckedContinuation<Bool, Never>?) in
            state.count += 1
            guard let waiter = state.waiter, state.count >= waiter.count else { return (state.count, nil) }
            state.waiter = nil
            return (state.count, waiter.continuation)
        }
        waiter?.resume(returning: true)
        if number > state.withLock({ $0.heldCalls }) {
            return
        }
        try await gate.wait()
        if let failure = state.withLock({ $0.failure }) {
            throw failure
        }
    }

    func letLaterCallsThrough() {
        state.withLock { $0.heldCalls = 1 }
    }

    func answer(failure: (any Error)? = nil) {
        state.withLock { $0.failure = failure }
        gate.open()
    }

    func end() {
        let waiter = state.withLock { state in
            state.hasEnded = true
            defer { state.waiter = nil }
            return state.waiter
        }
        waiter?.continuation.resume(returning: false)
    }

    func arrives(_ count: Int) async -> Bool {
        await withCheckedContinuation { continuation in
            let known = state.withLock { state -> Bool? in
                if state.count >= count {
                    return true
                }
                if state.hasEnded {
                    return false
                }
                state.waiter = (count, continuation)
                return nil
            }
            if let known {
                continuation.resume(returning: known)
            }
        }
    }
}
