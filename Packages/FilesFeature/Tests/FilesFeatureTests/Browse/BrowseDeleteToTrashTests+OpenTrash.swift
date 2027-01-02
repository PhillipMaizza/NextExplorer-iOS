import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

extension BrowseDeleteToTrashTests {
    @Test("The Trash row and Open Trash ask the tab to open the trash")
    func openTrash() async {
        let store = BrowseFixtures.store()

        await store.send(.trashButtonTapped)
        await store.receive(.delegate(.openTrashButtonTapped))
    }

    @Test("Features with a trash section offer the Trash row; an older server does not")
    func trashAvailability() async {
        let store = BrowseFixtures.store {
            $0.jsonCacheStore = .inMemory()
        }

        await store.send(.serverFeaturesResponse(ServerFeatures(trash: TrashAvailability(
            isEnabled: true,
            retentionDays: 30
        )))) {
            $0.isTrashAvailable = true
        }
        await store.receive(\.delegate.serverFeaturesLoaded)
        await store.receive(\.folderSizes.modeAdopted)
        await store.send(.serverFeaturesResponse(ServerFeatures())) {
            $0.isTrashAvailable = false
        }
        await store.receive(\.delegate.serverFeaturesLoaded)
        await store.receive(\.folderSizes.modeAdopted)
    }
}
