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
struct BrowseLawTests {
    private nonisolated static let file = BrowseFixtures.file(TestFile.aText, in: TestFolder.docs)
    private nonisolated static let folder = BrowseFixtures.folder(SampleName.photos, in: TestFolder.docs)
    private nonisolated static let zip = BrowseFixtures.file(TestFile.photosArchive, in: TestFolder.docs)

    private nonisolated static func browse() -> BrowseFeature.State {
        var state = BrowseFeature.State(
            serverURL: TestHost.serverURL, directoryPath: TestFolder.docs, title: TestFolder.docs
        )
        state.access = BrowseTestSupport.fullAccess
        state.items = [file, folder, zip]
        state.phase = .loaded
        state.hasLoadedFavorites = true
        state.folderSizing.folderSizeMode = .full
        return state
    }

    private nonisolated static func selecting() -> BrowseFeature.State {
        var state = browse()
        state.isSelecting = true
        state.selectedItemIDs = [file.id, folder.id]
        return state
    }

    private nonisolated static let changes = [
        ChangeLaw<BrowseFeature>(
            \.newItem.newFolderResponse, state: browse(), path: [.newFolderConfirmed(TestFolder.reports)]
        ) { values, held in
            values.filesClient.createFolder = { _, _, _ in
                try await held()
                return folder
            }
        },
        ChangeLaw<BrowseFeature>(
            \.newItem.newFileResponse, state: browse(), path: [.newFileConfirmed(TestFile.bText)]
        ) { values, held in
            values.filesClient.createFile = { _, _, _ in
                try await held()
                return file
            }
        },
        ChangeLaw<BrowseFeature>(
            \.renameResponse, state: browse(), path: [.renameButtonTapped(file), .renameConfirmed(TestFile.bText)]
        ) { values, held in
            values.filesClient.renameItem = { _, _, _ in
                try await held()
                return file
            }
        },
        ChangeLaw<BrowseFeature>(
            \.delete.deleteResponse,
            state: browse(),
            path: [.deleteButtonTapped(file), .delete(.deleteConfirmed(permanent: false))],
            call: holdDelete
        ),
        ChangeLaw<BrowseFeature>(
            \.delete.bulkDeleteResponse,
            state: selecting(),
            path: [.bulkDeleteButtonTapped, .bulkDeleteConfirmed(permanent: false)],
            call: holdDelete
        ),
        ChangeLaw<BrowseFeature>(
            \.archive.extractResponse, state: browse(), path: [.extractHereButtonTapped(zip)]
        ) { values, held in
            values.filesClient.extractZipHere = { _, _, _ in
                try await held()
                return []
            }
        },
        ChangeLaw<BrowseFeature>(
            \.archive.compressResponse, state: browse(), path: [.compressButtonTapped(file)]
        ) { values, held in
            values.filesClient.compressItems = { _, _ in
                try await held()
                return zip
            }
        },
        ChangeLaw<BrowseFeature>(
            \.favoriteToggleResponse, state: browse(), path: [.favoriteToggleButtonTapped(folder)]
        ) { values, held in
            values.filesClient.addFavorite = { _, path in
                try await held()
                return BrowseFixtures.favorite(path)
            }
        },
        ChangeLaw<BrowseFeature>(
            \.folderSizes.folderSizeRefreshResponse,
            state: browse(),
            path: [.folderSizeRefreshButtonTapped(folder.id)]
        ) { values, held in
            values.filesClient.refreshFolderSize = { _, _ in
                try await held()
                throw LawError.refused
            }
        },
    ]

    @Sendable
    private nonisolated static func holdDelete(_ values: inout DependencyValues, _ held: HeldCall) {
        values.filesClient.deleteImpact = { _, _ in DeleteImpact(shareCount: 0) }
        values.filesClient.deleteItems = { _, _, _, _ in
            try await held()
            return DeleteOutcome()
        }
    }

    @Test(arguments: changes)
    func changing(_ law: ChangeLaw<BrowseFeature>) async {
        await law.check(BrowseFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        ReloadLaw<BrowseFeature>(
            \.itemsResponse, state: browse(), load: .refreshButtonTapped, keeps: { $0.items }
        ) { values, held in
            values.filesClient.favorites = { _ in [] }
            values.filesClient.serverFeatures = { _ in ServerFeatures() }
            values.filesClient.browse = { _, _ in
                try await held()
                return BrowseResult(items: [], access: BrowseTestSupport.fullAccess, path: TestFolder.docs)
            }
        },
    ])
    func reloading(_ law: ReloadLaw<BrowseFeature>) async {
        await law.check(BrowseFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        StaleAnswerLaw<BrowseFeature>(
            \.search.searchResultsResponse,
            state: browse(),
            start: [.search(.searchQueryChanged(SampleName.photos))],
            then: [.search(.searchQueryChanged(SampleName.documents))]
        ) { values, held in
            values.filesClient.search = { _, _, term, _ in
                try await held()
                return [SearchResultItem(name: term, path: TestFolder.docs, kind: TestKind.text)]
            }
        },
    ])
    func typingOn(_ law: StaleAnswerLaw<BrowseFeature>) async {
        await law.check(BrowseFeature())
    }
}
