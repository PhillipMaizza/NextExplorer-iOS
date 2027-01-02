import ComposableArchitecture

extension MainTabFeature {
    func reduceTabRequest(_ state: inout State, _ request: TabRequest) -> Effect<Action> {
        switch request {
        case .favoritesChanged:
            return .send(.favorites(.refreshButtonTapped))

        case let .favoritesRemoved(paths):
            return .merge(
                .send(.browse(.favoritesRemoved(paths: paths))),
                .send(.sharedBrowse(.favoritesRemoved(paths: paths))),
                .send(.favorites(.stack(.favoritesRemoved(paths: paths)))),
                .send(.downloads(.stack(.favoritesRemoved(paths: paths))))
            )

        case let .launchFolderToggleRequested(path):
            return .send(.launchFolderChoice(.toggleRequested(path: path)))

        case .launchFolderInfoRequested:
            return .send(.launchFolderChoice(.infoRequested))

        case let .uploadRequested(files):
            return .send(.uploads(.enqueue(files)))

        case let .downloadRequested(items):
            return .send(.downloadQueue(.enqueue(items)))

        case let .offlinePinRequested(items):
            return .send(.offline(.startDownload(items)))

        case let .offlineUnpinRequested(path):
            return .send(.offline(.unpinButtonTapped(path: path)))

        case let .saveRequested(requests):
            return .send(.downloadQueue(.enqueueSaves(requests)))

        case .goToSharedTab:
            state.selectedTab = .shared
            return .send(.shared(.byMeRefreshRequested))
        }
    }
}
