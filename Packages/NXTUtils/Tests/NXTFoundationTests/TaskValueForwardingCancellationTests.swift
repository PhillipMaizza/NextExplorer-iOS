import NXTFoundation
import Testing

struct TaskValueForwardingCancellationTests {
    @Test("Cancelling the awaiting task cancels the detached task it waits on")
    func cancellationReachesTheDetachedTask() async {
        let (never, _) = AsyncStream<Void>.makeStream()
        let detached = Task.detached {
            for await _ in never {}
            return Task.isCancelled
        }
        let waiter = Task { await detached.valueForwardingCancellation }
        waiter.cancel()

        #expect(await waiter.value)
    }

    @Test("Without cancellation the result is the detached task's own")
    func returnsTheResult() async {
        #expect(await Task.detached { 7 }.valueForwardingCancellation == 7)
    }
}
