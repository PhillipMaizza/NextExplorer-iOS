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
    @Test
    func editingSavesWithCommandSAndReadingOffersEdit() {
        #expect(TextEditMode.reading.toggled == .editing)
        #expect(TextEditMode.editing.toggled == .reading)
        #expect(TextEditMode.reading.actionTitle == L10n.Common.edit)
        #expect(TextEditMode.editing.actionTitle == L10n.Common.save)
        #expect(TextEditMode.reading.actionIcon == IconKit.rename)
        #expect(TextEditMode.editing.actionIcon == IconKit.checkmark)
        #expect(TextEditMode.reading.shortcut == nil)
        #expect(TextEditMode.editing.shortcut == KeyboardShortcut("s"))
    }
}
