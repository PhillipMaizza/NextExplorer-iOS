import DesignSystem
@testable import FilesPreview
import Localization
import SwiftUI
import Testing

@MainActor
struct SystemSharePhaseTests {
    @Test(arguments: SystemShareSource.testCases)
    func unavailableAndLocalSourcesNeverStartPreparing(source: SystemShareSource) {
        let model = SystemShareModel()
        model.prepare(source)

        #expect(model.phase == .idle)
    }
}

private extension SystemShareSource {
    static let testCases: [SystemShareSource] = [.unavailable, .local(nil)]
}
