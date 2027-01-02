import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesPreview
import FilesSupportTestSupport
import Foundation
import ReducerLaws
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct PreviewLawTests {
    @Test(arguments: [
        ReloadLaw<OfficeEditorFeature>(
            \.launchResponse,
            state: OfficeEditorFeature.State(
                item: BrowseFixtures.file(TestFile.letter), serverURL: TestHost.serverURL
            ),
            load: .task(.light),
            retry: .retryButtonTapped
        ) { values, held in
            values.filesClient.openOfficeDocument = { _, _, _, _ in
                try await held()
                return OfficeLaunch(documentServerURL: TestHost.serverURL, config: Data(), sessionID: nil)
            }
        },
    ])
    func officeEditor(_ law: ReloadLaw<OfficeEditorFeature>) async {
        await law.check(OfficeEditorFeature(), failure: LawError.refused)
    }
}
