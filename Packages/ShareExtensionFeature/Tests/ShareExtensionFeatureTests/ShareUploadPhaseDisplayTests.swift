import Localization
@testable import ShareExtensionFeature
import Testing

struct ShareUploadPhaseDisplayTests {
    @Test(arguments: ShareUploadFeature.Phase.previewCases)
    func onlyAStartedUploadClosesInsteadOfCancelling(phase: ShareUploadFeature.Phase) {
        let expected = phase == .started ? L10n.Common.close : L10n.Common.cancel
        #expect(phase.cancelTitle == expected)
    }
}
