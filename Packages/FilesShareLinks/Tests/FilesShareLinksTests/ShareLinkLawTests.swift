import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesShareLinks
import FilesSupportTestSupport
import Foundation
import ReducerLaws
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct ShareLinkLawTests {
    private nonisolated static func newLink() -> CreateShareLinkFeature.State {
        CreateShareLinkFeature.State(
            serverURL: TestHost.serverURL,
            itemName: TestFile.aText,
            itemPath: TestFolder.docs,
            isDirectory: false,
            now: MockDate.date
        )
    }

    @Test(arguments: [
        ChangeLaw<CreateShareLinkFeature>(
            \.createResponse,
            state: newLink(),
            path: [.createButtonTapped]
        ) { values, held in
            values.filesClient.createShareLink = { _, _ in
                try await held()
                throw LawError.refused
            }
        },
    ])
    func creating(_ law: ChangeLaw<CreateShareLinkFeature>) async {
        await law.check(CreateShareLinkFeature(), failure: LawError.refused)
    }

    private nonisolated static func edited(_ presentation: EditShareFeature.Presentation) -> EditShareFeature.State {
        var state = EditShareFeature.State(
            serverURL: TestHost.serverURL, share: .editFixture(), now: MockDate.date, presentation: presentation
        )
        state.label = TestFolder.trips
        return state
    }

    private nonisolated static func saving(
        _ presentation: EditShareFeature
            .Presentation
    ) -> ChangeLaw<EditShareFeature> {
        ChangeLaw<EditShareFeature>(
            \.saveResponse, state: edited(presentation), path: [.saveButtonTapped]
        ) { values, held in
            values.filesClient.updateShareLink = { _, _, _ in
                try await held()
                return .editFixture()
            }
        }
    }

    @Test(arguments: [saving(.sheet), saving(.popover(.inline))])
    func editing(_ law: ChangeLaw<EditShareFeature>) async {
        await law.check(EditShareFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        ReloadLaw<CreateShareLinkFeature>(
            \.shareableUsersResponse,
            state: newLink(),
            load: .targetChanged(.users)
        ) { values, held in
            values.filesClient.shareableUsers = { _ in
                try await held()
                return []
            }
        },
    ])
    func peopleForANewLink(_ law: ReloadLaw<CreateShareLinkFeature>) async {
        await law.check(CreateShareLinkFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        ReloadLaw<EditShareFeature>(
            \.shareableUsersResponse,
            state: edited(.sheet),
            load: .targetChanged(.users)
        ) { values, held in
            values.filesClient.shareableUsers = { _ in
                try await held()
                return []
            }
        },
    ])
    func peopleForAnEditedLink(_ law: ReloadLaw<EditShareFeature>) async {
        await law.check(EditShareFeature(), failure: LawError.refused)
    }
}
