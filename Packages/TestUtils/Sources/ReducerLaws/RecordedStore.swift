import ComposableArchitecture

@MainActor
struct RecordedStore<Feature: Reducer> where Feature.State: Equatable, Feature.Action: CasePathable & Sendable {
    let store: StoreOf<RecordingReducer<Feature>>
    private let record: LockIsolated<Record<Feature.Action>>

    init(
        _ state: Feature.State,
        _ feature: Feature,
        dependencies: @escaping (inout DependencyValues) -> Void
    ) {
        let snapshot = String(customDumping: state)
        let record = LockIsolated(Record<Feature.Action>(snapshot: snapshot))
        self.record = record
        store = Store(initialState: state) {
            RecordingReducer(feature: feature, record: record)
        } withDependencies: {
            dependencies(&$0)
        }
    }

    var snapshot: String {
        record.value.snapshot
    }

    func received(_ answer: PartialCaseKeyPath<Feature.Action>) -> Bool {
        record.value.actions.contains { $0[case: answer] != nil }
    }

    var hasToldItsParent: Bool {
        record.value.actions.contains { Mirror(reflecting: $0).children.first?.label == "delegate" }
    }
}

struct Record<Action: Sendable>: Sendable {
    var actions: [Action] = []
    var snapshot: String
}

struct RecordingReducer<Feature: Reducer>: Reducer where Feature.Action: Sendable {
    let feature: Feature
    let record: LockIsolated<Record<Feature.Action>>

    var body: some Reducer<Feature.State, Feature.Action> {
        feature
        Reduce { state, action in
            let snapshot = String(customDumping: state)
            record.withValue {
                $0.actions.append(action)
                $0.snapshot = snapshot
            }
            return .none
        }
    }
}
