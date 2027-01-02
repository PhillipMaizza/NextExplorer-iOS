import ComposableArchitecture
import Foundation
import TestUtils

public enum LawFailure {
    public static let text = "Refused by the server"
}

@MainActor
struct RecordedStore<Feature: Reducer> where Feature.Action: CasePathable & Sendable {
    private let store: StoreOf<RecordingReducer<Feature>>
    private let record: LockIsolated<Record<Feature.Action>>

    init(
        _ state: Feature.State,
        _ feature: Feature,
        describe: @escaping (Feature.State) -> String = { String(customDumping: $0) },
        dependencies: @escaping (inout DependencyValues) -> Void
    ) {
        let description = describe(state)
        let record = LockIsolated(Record<Feature.Action>(description: description))
        self.record = record
        store = Store(initialState: state) {
            RecordingReducer(feature: feature, record: record, describe: describe)
        } withDependencies: {
            $0.date = .constant(MockDate.date)
            $0.uuid = .incrementing
            $0.continuousClock = ImmediateClock()
            dependencies(&$0)
        }
    }

    var description: String {
        record.value.description
    }

    func received(_ answer: PartialCaseKeyPath<Feature.Action>) -> Bool {
        record.value.actions.contains { $0[case: answer] != nil }
    }

    func shows(_ text: String) -> Bool {
        description.contains(text) || record.value.actions.contains {
            Mirror(reflecting: $0).children.first?.label == "delegate" && String(customDumping: $0).contains(text)
        }
    }

    func send(_ path: [Feature.Action]) -> Task<Void, Never> {
        let tasks = path.map { store.send($0) }
        return Task {
            for task in tasks {
                await task.finish()
            }
        }
    }
}

struct Record<Action: Sendable>: Sendable {
    var actions: [Action] = []
    var description: String
}

struct RecordingReducer<Feature: Reducer>: Reducer where Feature.Action: Sendable {
    let feature: Feature
    let record: LockIsolated<Record<Feature.Action>>
    let describe: (Feature.State) -> String

    var body: some Reducer<Feature.State, Feature.Action> {
        feature
        Reduce { state, action in
            let description = describe(state)
            record.withValue {
                $0.actions.append(action)
                $0.description = description
            }
            return .none
        }
    }
}
