import ComposableArchitecture
import CoreModels
@testable import FilesFeature
@testable import FilesPreview
import FilesSupportTestSupport
import Testing
import TestUtils

@MainActor
struct TextLoadStateTests {
    private func state(
        phase: DataPhase = .idle,
        saveError: String? = nil,
        isSaving: Bool = false
    ) -> BrowseFeature.State {
        var state = BrowseFixtures.state(access: BrowseTestSupport.fullAccess)
        let item = BrowseFixtures.file(SampleName.notesText, size: 10)
        state.preview.previewItem = item
        state.preview.textContent = TestValue.hello
        state.preview.textPhase = phase
        state.preview.textSaveError = saveError
        if isSaving {
            state.preview.savingTexts[item.id] = "draft"
        }
        return state
    }

    @Test("A failed load wins over a failed save, any failure over a load, and a load over a save", arguments: [
        (phase: DataPhase.loaded, saveError: nil as String?, isSaving: false, expected: TextLoadState.idle),
        (.loading, nil, false, .loading),
        (.loading, nil, true, .loading),
        (.loaded, nil, true, .saving),
        (.failed("Offline"), nil, false, .failed("Offline")),
        (.failed("Offline"), "Conflict", false, .failed("Offline")),
        (.loading, "Conflict", false, .saveFailed("Conflict")),
        (.loaded, "Conflict", false, .saveFailed("Conflict")),
        (.loaded, "Conflict", true, .saveFailed("Conflict")),
    ])
    func textLoad(phase: DataPhase, saveError: String?, isSaving: Bool, expected: TextLoadState) {
        #expect(state(phase: phase, saveError: saveError, isSaving: isSaving).textLoad == expected)
    }
}
