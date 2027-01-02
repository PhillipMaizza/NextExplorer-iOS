import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FolderPickerFeature
import Foundation
import Localization
import ReducerLaws
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct PickerLawTests {
    private nonisolated static func picker() -> DestinationPickerFeature.State {
        var state = DestinationPickerFeature.State(serverURL: TestHost.serverURL, uploadStartingAt: "")
        state.recents = [TestFolder.inbox]
        state.phase = .loaded
        state.currentAccess = access
        return state
    }

    private nonisolated static let access = FileAccess(
        canRead: true, canWrite: true, canUpload: true, canDelete: true, canShare: true, canDownload: true
    )

    private nonisolated static func folder(_ name: String) -> FileItem {
        FileItem(name: name, path: "", dateModified: MockDate.date, size: 0, kind: FileItem.directoryKind)
    }

    @Test(arguments: [
        StaleAnswerLaw<DestinationPickerFeature>(
            \.foldersResponse,
            state: picker(),
            start: [.retryButtonTapped],
            then: [.breadcrumbButtonTapped(path: TestFolder.docs)]
        ) { values, held in
            values.filesClient.serverFeatures = { _ in ServerFeatures() }
            values.filesClient.browse = { _, path in
                try await held()
                return BrowseResult(items: [folder("in \(path)")], access: access, path: path)
            }
        },
        StaleAnswerLaw<DestinationPickerFeature>(
            \.serverFoldersResponse,
            state: DestinationPickerFeature.State(
                serverURL: TestHost.serverURL,
                serverFolderStartingAt: TestPath.srvMedia
            ),
            start: [.retryButtonTapped],
            then: [.breadcrumbButtonTapped(path: TestPath.ffmpeg)]
        ) { values, held in
            values.filesClient.browseAdminDirectories = { _, path in
                try await held()
                return AdminDirectoryListing(current: path ?? "", parent: nil, directories: [])
            }
        },
        StaleAnswerLaw<DestinationPickerFeature>(
            \.searchResultsResponse,
            state: picker(),
            start: [.searchQueryChanged(SampleName.photos)],
            then: [.searchQueryChanged(SampleName.documents)]
        ) { values, held in
            values.filesClient.search = { _, _, term, _ in
                try await held()
                return [SearchResultItem(name: term, path: TestFolder.docs, kind: FileItem.directoryKind)]
            }
        },
    ])
    func movingOn(_ law: StaleAnswerLaw<DestinationPickerFeature>) async {
        await law.check(DestinationPickerFeature())
    }

    @Test(arguments: [
        ReloadLaw<DestinationPickerFeature>(
            \.foldersResponse,
            state: picker(),
            load: .retryButtonTapped,
            shows: L10n.Browse.destinationPickerLoadFailed
        ) { values, held in
            values.filesClient.serverFeatures = { _ in ServerFeatures() }
            values.filesClient.browse = { _, path in
                try await held()
                return BrowseResult(items: [], access: access, path: path)
            }
        },
    ])
    func loading(_ law: ReloadLaw<DestinationPickerFeature>) async {
        await law.check(DestinationPickerFeature(), failure: FilesClientError.server(statusCode: 500))
    }
}
