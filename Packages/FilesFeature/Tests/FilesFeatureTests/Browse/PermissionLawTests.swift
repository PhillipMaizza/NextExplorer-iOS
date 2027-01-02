import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesPermissions
import FilesSupportTestSupport
import Foundation
import ReducerLaws
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct PermissionLawTests {
    private nonisolated static let permissions = FilePermissions(
        path: TestPath.docsAText,
        mode: 0o644,
        owner: TestUser.root,
        group: TestUser.wheelGroup,
        uid: 0,
        gid: 0,
        isDirectory: false
    )

    private nonisolated static func loaded(
        _ change: (inout PermissionsFeature.State) -> Void = { _ in }
    ) -> PermissionsFeature.State {
        var state = PermissionsFeature.State(
            serverURL: TestHost.serverURL, item: BrowseFixtures.file(TestFile.aText, in: TestFolder.docs)
        )
        state.permissions = permissions
        state.phase = .loaded
        state.grid = permissions.grid
        state.numericDraft = permissions.octalString
        state.ownerDraft = permissions.owner
        state.groupDraft = permissions.group
        change(&state)
        return state
    }

    @Test(arguments: [
        ChangeLaw<PermissionsFeature>(
            \.modeResponse, state: loaded(), path: [.numericChanged("600"), .saveButtonTapped]
        ) { values, held in
            values.filesClient.changePermissions = { _, _, _, _ in try await held() }
        },
        ChangeLaw<PermissionsFeature>(
            \.ownershipResponse, state: loaded(), path: [.ownerDraftChanged(TestUser.demo), .saveButtonTapped]
        ) { values, held in
            values.filesClient.changeOwnership = { _, _, _, _ in try await held() }
        },
    ])
    func saving(_ law: ChangeLaw<PermissionsFeature>) async {
        await law.check(PermissionsFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        ReloadLaw<PermissionsFeature>(
            \.permissionsResponse, state: loaded(), load: .onAppear, keeps: { $0.permissions as Any }
        ) { values, held in
            values.filesClient.fetchPermissions = { _, _ in
                try await held()
                return permissions
            }
        },
    ])
    func reloading(_ law: ReloadLaw<PermissionsFeature>) async {
        await law.check(PermissionsFeature(), failure: LawError.refused)
    }
}
