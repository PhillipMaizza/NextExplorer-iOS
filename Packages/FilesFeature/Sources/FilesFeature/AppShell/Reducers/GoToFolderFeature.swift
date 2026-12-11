import ComposableArchitecture
import Foundation

@Reducer
public struct GoToFolderFeature {
    @ObservableState
    public struct State: Equatable {
        public var path = ""

        public init() {}

        var isGoEnabled: Bool {
            !path.trimmingCharacters(in: .whitespaces).isEmpty
        }
    }

    public enum Action: BindableAction, Sendable {
        case binding(BindingAction<State>)
    }

    public init() {}

    public var body: some ReducerOf<Self> {
        BindingReducer()
    }
}
