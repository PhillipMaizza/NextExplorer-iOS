import ComposableArchitecture
import Testing

public struct ChangeLaw<Feature: Reducer>: Sendable, CustomTestStringConvertible
    where Feature.State: Equatable, Feature.Action: CasePathable & Sendable
{
    private let answer: @Sendable () -> PartialCaseKeyPath<Feature.Action>
    private let state: @Sendable () -> Feature.State
    private let closed: (@Sendable () -> Feature.State)?
    private let trigger: Feature.Action
    private let retry: [Feature.Action]
    private let call: @Sendable (inout DependencyValues, HeldCall) -> Void
    public let testDescription: String

    public init(
        _ answer: @autoclosure @escaping @Sendable () -> PartialCaseKeyPath<Feature.Action>,
        state: @autoclosure @escaping @Sendable () -> Feature.State,
        closed: (@Sendable () -> Feature.State)? = nil,
        trigger: Feature.Action,
        retry: [Feature.Action]? = nil,
        call: @escaping @Sendable (inout DependencyValues, HeldCall) -> Void
    ) {
        self.answer = answer
        self.state = state
        self.closed = closed
        self.trigger = trigger
        self.retry = retry ?? [trigger]
        self.call = call
        testDescription = String(describing: answer())
    }

    @MainActor
    public func check(
        _ feature: @autoclosure () -> Feature, failure: any Error, sourceLocation: SourceLocation = #_sourceLocation
    ) async {
        await checkFailure(feature(), failure: failure, sourceLocation)
        if let closed {
            await checkClosed(feature(), state: closed(), sourceLocation)
        }
    }

    @MainActor
    private func checkFailure(_ feature: Feature, failure: any Error, _ sourceLocation: SourceLocation) async {
        let held = HeldCall()
        let recorded = RecordedStore(state(), feature) { call(&$0, held) }
        let before = recorded.snapshot

        let first = recorded.store.send(trigger)
        let ending = Task {
            await first.finish()
            held.end()
        }
        guard await held.arrives(1) else {
            Issue.record("the trigger made no call", sourceLocation: sourceLocation)
            return
        }
        let second = recorded.store.send(trigger)
        held.answer(failure: failure)
        await ending.value
        await second.finish()

        #expect(held.count == 1, "a second send made another call", sourceLocation: sourceLocation)
        #expect(recorded.received(answer()), "the failure never came back", sourceLocation: sourceLocation)
        #expect(
            recorded.snapshot != before || recorded.hasToldItsParent,
            "nothing shows that it failed",
            sourceLocation: sourceLocation
        )

        let sent = held.count
        for action in retry {
            await recorded.store.send(action).finish()
        }
        #expect(held.count == sent + 1, "it cannot be sent again after a failure", sourceLocation: sourceLocation)
    }

    @MainActor
    private func checkClosed(_ feature: Feature, state: Feature.State, _ sourceLocation: SourceLocation) async {
        let held = HeldCall()
        let recorded = RecordedStore(state, feature) { call(&$0, held) }
        held.answer()
        await recorded.store.send(trigger).finish()
        #expect(held.count == 0, "it was sent although nothing was asked", sourceLocation: sourceLocation)
    }
}
