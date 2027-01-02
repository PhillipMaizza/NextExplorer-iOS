import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import ReducerLaws
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct InfoLawTests {
    private nonisolated static let item = BrowseFixtures.file(TestFile.aText, in: TestFolder.docs)

    @Sendable
    private nonisolated static func holdMetadata(_ values: inout DependencyValues, _ held: HeldCall) {
        values.filesClient.fetchUsage = { _, _ in StorageUsage() }
        values.filesClient.fetchMetadata = { _, _ in
            try await held()
            throw LawError.refused
        }
    }

    @Test(arguments: [
        ReloadLaw<ItemInspectorFeature>(
            \.infoMetadataResponse,
            state: ItemInspectorFeature.State(serverURL: TestHost.serverURL, screen: .favorites),
            load: .infoButtonTapped(item),
            retry: .infoRetryButtonTapped,
            call: holdMetadata
        ),
    ])
    func inspector(_ law: ReloadLaw<ItemInspectorFeature>) async {
        await law.check(ItemInspectorFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        ReloadLaw<OfflineInfoFeature>(
            \.metadataResponse,
            state: OfflineInfoFeature.State(serverURL: TestHost.serverURL),
            load: .infoButtonTapped(OfflinePinnedRoot(path: TestPath.docsAText, isDirectory: false)),
            retry: .retryButtonTapped,
            call: holdMetadata
        ),
    ])
    func offlineFile(_ law: ReloadLaw<OfflineInfoFeature>) async {
        await law.check(OfflineInfoFeature(), failure: LawError.refused)
    }
}
