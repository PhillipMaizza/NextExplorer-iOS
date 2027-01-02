import ComposableArchitecture
import Testing

public struct StaleAnswerLaw<Feature: Reducer>: Sendable, CustomTestStringConvertible
    where Feature.State: Equatable, Feature.Action: CasePathable & Sendable
{
    private let answer: @Sendable () -> PartialCaseKeyPath<Feature.Action>
    private let state: @Sendable () -> Feature.State
    private let start: [Feature.Action]
    private let moveOn: [Feature.Action]
    private let call: @Sendable (inout DependencyValues, HeldCall) -> Void

    public var testDescription: String {
        "\(actionName(start.last)), then \(actionName(moveOn.last))"
    }

    public init(
        _ answer: @autoclosure @escaping @Sendable () -> PartialCaseKeyPath<Feature.Action>,
        state: @autoclosure @escaping @Sendable () -> Feature.State,
        start: [Feature.Action],
        then moveOn: [Feature.Action],
        call: @escaping @Sendable (inout DependencyValues, HeldCall) -> Void
    ) {
        self.answer = answer
        self.state = state
        self.start = start
        self.moveOn = moveOn
        self.call = call
    }

    @MainActor
    public func check(
        _ feature: @autoclosure () -> Feature, sourceLocation: SourceLocation = #_sourceLocation
    ) async {
        let unused = HeldCall()
        unused.answer()
        let waited = RecordedStore(state(), feature()) { call(&$0, unused) }
        await waited.send(start).value
        #expect(
            waited.received(answer()),
            "the answer to \(actionName(start.last)) never comes back",
            sourceLocation: sourceLocation
        )
        let expected = RecordedStore(state(), feature()) { call(&$0, unused) }
        await expected.send(moveOn).value

        let held = HeldCall()
        held.letLaterCallsThrough()
        let store = RecordedStore(state(), feature()) { call(&$0, held) }
        let first = store.send(start)
        let ending = Task {
            await first.value
            held.end()
        }
        guard await held.arrives(1) else {
            Issue.record("\(actionName(start.last)) made no call", sourceLocation: sourceLocation)
            return
        }
        await store.send(moveOn).value
        held.answer()
        await ending.value
        #expect(
            store.description == expected.description,
            "an answer nobody waits for any more changed the screen",
            sourceLocation: sourceLocation
        )
    }
}
