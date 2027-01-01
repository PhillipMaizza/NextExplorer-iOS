import ComposableArchitecture

public extension Reducer {
    func ignoringLateActions(
        when isLate: @escaping (State, Action) -> Bool
    ) -> some Reducer<State, Action> {
        Reduce { state, action in
            isLate(state, action) ? .none : self._reduce(into: &state, action: action)
        }
    }
}
