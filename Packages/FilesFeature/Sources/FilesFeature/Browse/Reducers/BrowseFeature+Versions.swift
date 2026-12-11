import ComposableArchitecture

extension BrowseFeature {
    func reduceVersionsDelegates(_: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .inspectorVersions(.delegate(.filesChanged)):
            .send(.refreshButtonTapped)

        #if os(iOS)
            case .infoSheetVersions(.delegate(.filesChanged)):
                .send(.refreshButtonTapped)
        #endif

        default:
            .none
        }
    }
}
