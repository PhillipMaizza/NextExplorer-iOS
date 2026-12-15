@testable import DesignSystem
import Testing

@MainActor
struct SaveButtonPhaseTests {
    @Test(arguments: [
        (true, true, DSSaveButton.Phase.saving),
        (false, true, DSSaveButton.Phase.idle),
        (false, false, DSSaveButton.Phase.saved),
    ])
    func phaseFollowsTheSave(isSaving: Bool, isDirty: Bool, expected: DSSaveButton.Phase) {
        #expect(DSSaveButton.Phase.after(isSaving: isSaving, isDirty: isDirty) == expected)
    }
}
