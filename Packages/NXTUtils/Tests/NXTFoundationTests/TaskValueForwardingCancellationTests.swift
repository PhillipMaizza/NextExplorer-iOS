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
}
