import ComposableArchitecture
import CoreModels
import DesignSystem
import Foundation
import NXTFoundation

@Reducer
public struct NewFolderFeature {
    @ObservableState
    public struct State: Equatable, Sendable {
        public var name = ""
        public var phase: DataPhase = .idle

        public var trimmedName: String {
            name.trimmed
        }

        public var problem: String? {
            FileNameRule.problem(forTrimmed: trimmedName)?.message
        }

        public var canCreate: Bool {
            FileNameRule.isAcceptable(trimmed: trimmedName) && phase != .loading
        }
    }

    public enum Action: BindableAction, Equatable, Sendable {
        case binding(BindingAction<State>)
    }

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, _ in
            if state.phase.errorMessage != nil {
                state.phase = .idle
            }
            return .none
        }
    }
}
