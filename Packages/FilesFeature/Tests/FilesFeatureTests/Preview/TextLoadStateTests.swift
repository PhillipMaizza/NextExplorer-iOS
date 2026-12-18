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

    @Test
    func aLoadedFileWithNothingRunningIsIdle() {
        #expect(state(phase: .loaded).textLoad == .idle)
    }

    @Test
    func aFileBeingFetchedIsLoading() {
        #expect(state(phase: .loading).textLoad == .loading)
    }

    @Test
    func aSaveInFlightIsSaving() {
        #expect(state(phase: .loaded, isSaving: true).textLoad == .saving)
    }

    @Test
    func aFailedFetchCarriesItsMessage() {
        #expect(state(phase: .failed("Offline")).textLoad == .failed("Offline"))
    }

    @Test
    func aFailedSaveCarriesItsMessageOverTheLoadedContent() {
        #expect(state(phase: .loaded, saveError: "Conflict").textLoad == .saveFailed("Conflict"))
    }

    @Test
    func aLoadFailureWinsOverASaveFailure() {
        #expect(state(phase: .failed("Offline"), saveError: "Conflict").textLoad == .failed("Offline"))
    }

    @Test
    func anErrorWinsOverALoadAndOverASaveInFlight() {
        #expect(state(phase: .loading, saveError: "Conflict").textLoad == .saveFailed("Conflict"))
        #expect(state(phase: .loaded, saveError: "Conflict", isSaving: true).textLoad == .saveFailed("Conflict"))
    }

    @Test
    func aLoadWinsOverASaveInFlight() {
        #expect(state(phase: .loading, isSaving: true).textLoad == .loading)
    }
}
