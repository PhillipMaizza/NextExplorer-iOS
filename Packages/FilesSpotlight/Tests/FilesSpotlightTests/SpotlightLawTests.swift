import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesSpotlight
import Foundation
import ReducerLaws
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SpotlightLawTests {
    @Test(arguments: [
        StaleAnswerLaw<SpotlightFeature>(
            \.searchResponse,
            state: SpotlightFeature.State(serverURL: TestHost.serverURL, basePath: ""),
            start: [.queryChanged(SampleName.photos)],
            then: [.queryChanged(SampleName.documents)]
        ) { values, held in
            values.filesClient.search = { _, _, term, _ in
                try await held()
                return [SearchResultItem(name: term, path: TestFolder.docs, kind: TestKind.text)]
            }
        },
    ])
    func typingOn(_ law: StaleAnswerLaw<SpotlightFeature>) async {
        await law.check(SpotlightFeature())
    }
}
