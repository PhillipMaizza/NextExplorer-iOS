import ComposableArchitecture
import Testing

public struct ChangeLaw<Feature: Reducer>: Sendable, CustomTestStringConvertible
    where Feature.State: Equatable, Feature.Action: CasePathable & Sendable
{
    private let answer: @Sendable () -> PartialCaseKeyPath<Feature.Action>
    private let state: @Sendable () -> Feature.State
    private let path: [Feature.Action]
    private let retry: [Feature.Action]
    private let message: String
    private let call: @Sendable (inout DependencyValues, HeldCall) -> Void

    public var testDescription: String {
        actionName(path.last)
    }

    public init(
        _ answer: @autoclosure @escaping @Sendable () -> PartialCaseKeyPath<Feature.Action>,
        state: @autoclosure @escaping @Sendable () -> Feature.State,
        path: [Feature.Action],
        retry: [Feature.Action]? = nil,
        shows message: String = LawFailure.text,
        call: @escaping @Sendable (inout DependencyValues, HeldCall) -> Void
    ) {
        self.answer = answer
        self.state = state
        self.path = path
        self.retry = retry ?? path
        self.message = message
        self.call = call
    }

    @MainActor
    public func check(
        _ feature: @autoclosure () -> Feature, failure: any Error, sourceLocation: SourceLocation = #_sourceLocation
    ) async {
        await checkFailure(feature(), failure: failure, sourceLocation)
        if path.count > 1 {
            await checkUnasked(feature(), sourceLocation)
        }
    }

    @MainActor
    private func checkFailure(_ feature: Feature, failure: any Error, _ sourceLocation: SourceLocation) async {
        let held = HeldCall()
        let store = RecordedStore(state(), feature) { call(&$0, held) }

        let first = store.send(path)
        let ending = Task {
            await first.value
            held.end()
        }
        guard await held.arrives(1) else {
            Issue.record("\(testDescription) made no call", sourceLocation: sourceLocation)
            return
        }
        let second = store.send(path)
        held.answer(failure: failure)
        await ending.value
        await second.value

        #expect(held.count == 1, "\(testDescription) was sent again while under way", sourceLocation: sourceLocation)
        #expect(
            store.received(answer()),
            "the failure of \(testDescription) never came back",
            sourceLocation: sourceLocation
        )
        #expect(
            store.shows(message),
            "nothing says why \(testDescription) failed",
            sourceLocation: sourceLocation
        )

        let sent = held.count
        await store.send(retry).value
        #expect(
            held.count == sent + 1,
            "\(testDescription) cannot be sent again after a failure",
            sourceLocation: sourceLocation
        )
    }

    @MainActor
    private func checkUnasked(_ feature: Feature, _ sourceLocation: SourceLocation) async {
        let held = HeldCall()
        let store = RecordedStore(state(), feature) { call(&$0, held) }
        held.answer()
        await store.send(path.suffix(1)).value
        #expect(held.count == 0, "\(testDescription) was sent without being asked", sourceLocation: sourceLocation)
    }
}

func actionName(_ action: Any?) -> String {
    guard let action else { return "nothing" }
    return Mirror(reflecting: action).children.first?.label ?? String(describing: action)
}
