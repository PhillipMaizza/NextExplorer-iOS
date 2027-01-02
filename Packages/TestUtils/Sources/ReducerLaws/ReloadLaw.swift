import ComposableArchitecture
import Testing

public struct ReloadLaw<Feature: Reducer>: Sendable, CustomTestStringConvertible
    where Feature.State: Equatable, Feature.Action: CasePathable & Sendable
{
    private let answer: @Sendable () -> PartialCaseKeyPath<Feature.Action>
    private let state: @Sendable () -> Feature.State
    private let load: Feature.Action
    private let retry: Feature.Action
    private let content: (@Sendable (Feature.State) -> Any)?
    private let message: String
    private let call: @Sendable (inout DependencyValues, HeldCall) -> Void

    public var testDescription: String {
        actionName(load)
    }

    public init(
        _ answer: @autoclosure @escaping @Sendable () -> PartialCaseKeyPath<Feature.Action>,
        state: @autoclosure @escaping @Sendable () -> Feature.State,
        load: Feature.Action,
        retry: Feature.Action? = nil,
        keeps content: (@Sendable (Feature.State) -> Any)? = nil,
        shows message: String = LawFailure.text,
        call: @escaping @Sendable (inout DependencyValues, HeldCall) -> Void
    ) {
        self.answer = answer
        self.state = state
        self.load = load
        self.retry = retry ?? load
        self.content = content
        self.message = message
        self.call = call
    }

    @MainActor
    public func check(
        _ feature: @autoclosure () -> Feature, failure: any Error, sourceLocation: SourceLocation = #_sourceLocation
    ) async {
        if let content {
            await checkContent(feature(), content, failure: failure, sourceLocation)
        }
        await checkMessage(feature(), failure: failure, sourceLocation)
    }

    @MainActor
    private func checkContent(
        _ feature: Feature,
        _ content: @escaping @Sendable (Feature.State) -> Any,
        failure: any Error,
        _ sourceLocation: SourceLocation
    ) async {
        let held = HeldCall()
        held.answer(failure: failure)
        let store = RecordedStore(
            state(), feature, describe: { String(customDumping: content($0)) }, dependencies: { call(&$0, held) }
        )
        let before = store.description
        await store.send([load]).value
        #expect(held.count == 1, "\(testDescription) did not load once", sourceLocation: sourceLocation)
        #expect(store.description == before, "a failed reload took the content away", sourceLocation: sourceLocation)
    }

    @MainActor
    private func checkMessage(_ feature: Feature, failure: any Error, _ sourceLocation: SourceLocation) async {
        let held = HeldCall()
        held.answer(failure: failure)
        let store = RecordedStore(state(), feature) { call(&$0, held) }
        await store.send([load]).value
        #expect(store.received(answer()), "the failed load never came back", sourceLocation: sourceLocation)
        #expect(store.shows(message), "nothing says why the reload failed", sourceLocation: sourceLocation)
        await store.send([retry]).value
        #expect(held.count == 2, "it cannot be loaded again after a failure", sourceLocation: sourceLocation)
    }
}
