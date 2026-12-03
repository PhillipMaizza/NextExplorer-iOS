import DesignSystem
@testable import FilesFeature
import Localization
import SwiftUI
import Testing

@MainActor
struct SystemSharePhaseTests {
    @Test(arguments: SystemSharePhase.allCases)
    func failureAloneTurnsTheShareRedAndAnnounced(phase: SystemSharePhase) {
        let isFailed = phase == .failed

        #expect(phase.tint == (isFailed ? Color.negative : Color.primaryDS))
        #expect(phase.glyphTint == (isFailed ? Color.negativeText : Color.primaryDS))
        #expect(phase.accessibilityValue == (isFailed ? L10n.OpenWith.failed : ""))
    }

    @Test
    func aFreshModelIsIdleAndClearingAFailureKeepsItIdle() {
        let model = SystemShareModel()
        model.clearFailure()
        model.cancel()

        #expect(model.phase == .idle)
        #expect(!model.isPreparing)
        #expect(!model.hasFailed)
    }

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

struct TextEditModeTests {
    @Test(arguments: TextEditMode.allCases)
    func togglingFlipsTheModeAndTheSaveAffordances(mode: TextEditMode) {
        let isEditing = mode == .editing

        #expect(mode.toggled == (isEditing ? .reading : .editing))
        #expect(mode.actionTitle == (isEditing ? L10n.Common.save : L10n.Common.edit))
        #expect((mode.shortcut != nil) == isEditing)
    }
}
