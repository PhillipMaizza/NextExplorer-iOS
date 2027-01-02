import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesShared
import FilesSupportTestSupport
import Foundation
import ReducerLaws
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SharedLawTests {
    private nonisolated static let share = Share(
        id: "1",
        shareToken: TestValue.linkToken,
        ownerId: "me",
        sourcePath: TestPath.documentsReportPDF,
        isDirectory: false,
        accessMode: .readonly,
        sharingType: .anyone,
        hasPassword: false,
        createdAt: MockDate.date,
        updatedAt: MockDate.date
    )

    private nonisolated static func shared() -> SharedFeature.State {
        var state = SharedFeature.State(serverURL: TestHost.serverURL)
        state.byMe = [share]
        state.phases[.byMe] = .loaded
        return state
    }

    @Test(arguments: [
        ChangeLaw<SharedFeature>(
            \.deleteResponse, state: shared(), path: [.deleteButtonTapped(share), .deleteConfirmed]
        ) { values, held in
            values.filesClient.deleteShareLink = { _, _ in try await held() }
        },
    ])
    func deleting(_ law: ChangeLaw<SharedFeature>) async {
        await law.check(SharedFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        ReloadLaw<SharedFeature>(
            \.sharesResponse, state: shared(), load: .refreshRequested, keeps: { $0.byMe }
        ) { values, held in
            values.filesClient.shareableUsers = { _ in [] }
            values.filesClient.mySharedLinks = { _ in
                try await held()
                return []
            }
        },
    ])
    func reloading(_ law: ReloadLaw<SharedFeature>) async {
        await law.check(SharedFeature(), failure: LawError.refused)
    }
}
