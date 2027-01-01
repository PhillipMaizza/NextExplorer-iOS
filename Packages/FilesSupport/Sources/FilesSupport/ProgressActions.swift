import ComposableArchitecture

/// Runs `operation` and forwards its progress to the store as `action`. Only the latest position
/// matters: a bar cannot show the ones it skipped. Returns once the last position has been sent.
public func withProgressActions<Action: Sendable, Value>(
    send: Send<Action>,
    bufferingPolicy: AsyncStream<Double>.Continuation.BufferingPolicy = .bufferingNewest(1),
    action: @escaping @Sendable (Double) -> Action,
    operation: (@escaping @Sendable (Double) -> Void) async throws -> Value
) async throws -> Value {
    let (progress, continuation) = AsyncStream<Double>.makeStream(bufferingPolicy: bufferingPolicy)
    return try await withThrowingTaskGroup(of: Void.self) { group in
        defer { continuation.finish() }
        group.addTask {
            for await fraction in progress {
                await send(action(fraction))
            }
        }
        let value = try await operation { continuation.yield($0) }
        continuation.finish()
        try await group.waitForAll()
        return value
    }
}
