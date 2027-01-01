#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import NXTSwiftUI
    import SwiftUI

    struct BrowseVersionsDestination: ViewModifier {
        let store: StoreOf<BrowseFeature>

        func body(content: Content) -> some View {
            content.navigationDestination(item: .presented(store.versionsItem) {
                if store.versionsItem != nil {
                    store.send(.versionsClosed)
                }
            }) { item in
                VersionsPage(
                    item: item,
                    serverURL: store.serverURL,
                    account: store.cacheScope,
                    store: store.scope(state: \.infoSheetVersions, action: \.infoSheetVersions)
                )
            }
        }
    }
#endif
