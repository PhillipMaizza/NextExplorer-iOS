import ComposableArchitecture
import CoreModels
@testable import FilesSettings
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct ServerReportedFeaturesTests {
    private func state(features: ServerFeatures?) -> ServerInfoFeature.State {
        let state = ServerInfoFeature.State(
            serverURL: SettingsTestSupport.serverURL,
            features: features,
            serverUsage: []
        )
        state.$branding.withLock { $0 = Branding() }
        return state
    }

    @Test("A server that has not reported yet lists no features")
    func notReported() {
        #expect(state(features: nil).reportedFeatures.isEmpty)
    }

    @Test("Each feature follows what the server reports", arguments: [
        (
            ServerFeatures(),
            [false, false, false, false]
        ),
        (
            ServerFeatures(
                isSearchIndexEnabled: true,
                trash: TrashAvailability(isEnabled: true, retentionDays: 30),
                isVersionsEnabled: true,
                officeExtensions: [TestKind.word]
            ),
            [true, true, true, true]
        ),
        (
            ServerFeatures(
                trash: TrashAvailability(isEnabled: false, retentionDays: nil),
                officeExtensions: [TestKind.word]
            ),
            [true, false, false, false]
        ),
    ])
    func reported(features: ServerFeatures, expected: [Bool]) {
        let rows = state(features: features).reportedFeatures

        #expect(rows.map(\.kind) == [.office, .trash, .versions, .searchIndex])
        #expect(rows.map(\.isOn) == expected)
    }
}
