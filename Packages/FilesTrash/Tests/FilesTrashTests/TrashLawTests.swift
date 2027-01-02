import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupportTestSupport
@testable import FilesTrash
import Foundation
import ReducerLaws
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct TrashLawTests {
    private nonisolated static let item = TrashItem(id: "t1", name: SampleName.reportPDF)
    private nonisolated static let folder = TrashItem(id: "t2", name: SampleName.photos, isDirectory: true)
    private nonisolated static let listing = TrashListing(isEnabled: true, retentionDays: nil, items: [item])

    private nonisolated static func trash() -> TrashFeature.State {
        var state = TrashFeature.State(serverURL: TestHost.serverURL)
        state.items = [item]
        state.phase = .loaded
        return state
    }

    @Sendable
    private nonisolated static func holdPurge(_ values: inout DependencyValues, _ held: HeldCall) {
        values.filesClient.fetchTrash = { _ in listing }
        values.filesClient.purgeTrash = { _, _, _ in
            try await held()
            return TrashActionResult(items: [])
        }
    }

    @Test(arguments: [
        ChangeLaw<TrashFeature>(
            \.purgeResponse,
            state: trash(),
            path: [.deletePermanentlyButtonTapped([item]), .confirmationConfirmed],
            call: holdPurge
        ),
        ChangeLaw<TrashFeature>(
            \.purgeResponse, state: trash(), path: [.forgetButtonTapped(item), .confirmationConfirmed], call: holdPurge
        ),
        ChangeLaw<TrashFeature>(
            \.emptyResponse, state: trash(), path: [.emptyTrashButtonTapped, .confirmationConfirmed], call: holdPurge
        ),
    ])
    func purging(_ law: ChangeLaw<TrashFeature>) async {
        await law.check(TrashFeature(), failure: LawError.refused)
    }

    private nonisolated static func restore(
        _ path: [TrashRestoreFeature.Action]
    ) -> ChangeLaw<TrashRestoreFeature> {
        ChangeLaw<TrashRestoreFeature>(
            \.response, state: TrashRestoreFeature.State(serverURL: TestHost.serverURL), path: path
        ) { values, held in
            values.filesClient.restoreTrash = { _, _, _, _, _ in
                try await held()
                return TrashActionResult(items: [])
            }
        }
    }

    @Test(arguments: [
        restore([.restore(.items([item.id]), shareCount: 0)]),
        restore([.restore(.items([item.id]), shareCount: 1), .shareChoiceMade(.restore)]),
    ])
    func restoring(_ law: ChangeLaw<TrashRestoreFeature>) async {
        await law.check(TrashRestoreFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        ReloadLaw<TrashFeature>(
            \.loadResponse, state: trash(), load: .refreshPulled, keeps: { $0.items }
        ) { values, held in
            values.filesClient.fetchTrash = { _ in
                try await held()
                return listing
            }
        },
    ])
    func reloading(_ law: ReloadLaw<TrashFeature>) async {
        await law.check(TrashFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        StaleAnswerLaw<TrashFolderFeature>(
            \.loadResponse,
            state: TrashFolderFeature.State(serverURL: TestHost.serverURL, item: folder),
            start: [.task],
            then: [.entryButtonTapped(TrashEntry(name: TestFolder.trips, isDirectory: true))]
        ) { values, held in
            values.filesClient.fetchTrashEntries = { _, _, path in
                try await held()
                return TrashFolderListing(item: folder, path: path, entries: [TrashEntry(name: "in \(path)")])
            }
        },
    ])
    func openingAFolder(_ law: StaleAnswerLaw<TrashFolderFeature>) async {
        await law.check(TrashFolderFeature())
    }
}
