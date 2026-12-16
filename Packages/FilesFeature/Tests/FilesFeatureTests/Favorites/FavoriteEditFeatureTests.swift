import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct FavoriteEditFeatureTests {
    private let serverURL = TestHost.serverURL

    private nonisolated func favorite(
        label: String? = TestFolder.docs, icon: String = "outline:StarIcon", color: String? = nil
    ) -> Favorite {
        Favorite(
            id: "f1", path: SampleName.documents, label: label, icon: icon, color: color,
            position: 0, createdAt: MockDate.date.addingTimeInterval(100_000_000), updatedAt: MockDate.date
        )
    }

    @Test
    func seedsDraftsFromTheFavoriteAndStartsClean() {
        let state = FavoriteEditFeature.State(
            serverURL: serverURL,
            favorite: favorite(icon: "solid:BriefcaseIcon", color: TestValue.accentHex)
        )
        #expect(state.nameDraft == TestFolder.docs)
        #expect(state.nameError == nil)
        #expect(state.iconDraft == "BriefcaseIcon")
        #expect(state.iconStyleDraft == .solid)
        #expect(state.colorDraft == TestValue.accentHex)
        #expect(state.iconToken == "solid:BriefcaseIcon")
        #expect(state.isDirty == false)
    }

    @Test
    func fieldChangesFlipDirtyAndClearErrors() async {
        var initial = FavoriteEditFeature.State(serverURL: serverURL, favorite: favorite())
        initial.errorMessage = TestValue.stale
        let store = TestStore(initialState: initial) { FavoriteEditFeature() }

        await store.send(.nameChanged(TestFolder.projects)) {
            $0.nameDraft = TestFolder.projects
            $0.errorMessage = nil
        }
        #expect(store.state.isDirty)

        await store.send(.iconSelected("BriefcaseIcon")) { $0.iconDraft = "BriefcaseIcon" }
        await store.send(.iconStyleSelected(.solid)) { $0.iconStyleDraft = .solid }
        await store.send(.colorSelected("#0bd336")) { $0.colorDraft = "#0bd336" }
    }

    @Test
    func theIconPickerOpensAndBackReturnsToTheForm() async {
        let store = TestStore(
            initialState: FavoriteEditFeature.State(serverURL: serverURL, favorite: favorite())
        ) { FavoriteEditFeature() }

        await store.send(.iconPickerOpened) { $0.page = .iconPicker }
        await store.send(.iconPickerClosed) { $0.page = .form }
    }

    @Test
    func pickingAnIconReturnsToTheFormButChangingTheStyleStays() async {
        var initial = FavoriteEditFeature.State(serverURL: serverURL, favorite: favorite())
        initial.page = .iconPicker
        let store = TestStore(initialState: initial) { FavoriteEditFeature() }

        await store.send(.iconStyleSelected(.solid)) { $0.iconStyleDraft = .solid }
        await store.send(.iconSelected("BriefcaseIcon")) {
            $0.iconDraft = "BriefcaseIcon"
            $0.page = .form
        }
    }

    @Test
    func togglingOnlyTheIconWeightIsADirtyChange() async {
        let store = TestStore(
            initialState: FavoriteEditFeature.State(serverURL: serverURL, favorite: favorite(icon: "outline:StarIcon"))
        ) { FavoriteEditFeature() }

        await store.send(.iconStyleSelected(.solid)) { $0.iconStyleDraft = .solid }
        #expect(store.state.isDirty)
        #expect(store.state.iconToken == "solid:StarIcon")
    }

    @Test
    func saveSendsTheDraftsAndForwardsTheUpdate() async {
        var initial = FavoriteEditFeature.State(serverURL: serverURL, favorite: favorite())
        initial.nameDraft = TestFolder.projects
        initial.iconDraft = "BriefcaseIcon"
        initial.colorDraft = "#0bd336"

        let updated = Favorite(
            id: "f1", path: SampleName.documents, label: TestFolder.projects, icon: "BriefcaseIcon", color: "#0bd336",
            position: 0, createdAt: initial.favorite.createdAt, updatedAt: MockDate.date
        )
        let store = TestStore(initialState: initial) {
            FavoriteEditFeature()
        } withDependencies: {
            $0.filesClient.updateFavorite = { _, id, label, icon, color in
                #expect(id == "f1")
                #expect(label == TestFolder.projects)
                #expect(icon == "outline:BriefcaseIcon")
                #expect(color == "#0bd336")
                return updated
            }
        }

        await store.send(.saveButtonTapped) { $0.isSaving = true }
        await store.receive(\.saveResponse.success) { $0.isSaving = false }
        await store.receive(\.delegate)
    }

    @Test
    func keepingTheFolderNameSavesNoLabelSoARenameStillShows() async {
        var initial = FavoriteEditFeature.State(serverURL: serverURL, favorite: favorite(label: nil))
        initial.colorDraft = "#0bd336"
        let saved = favorite(label: nil, color: "#0bd336")
        let store = TestStore(initialState: initial) {
            FavoriteEditFeature()
        } withDependencies: {
            $0.filesClient.updateFavorite = { _, _, label, _, _ in
                #expect(label == nil)
                return saved
            }
        }

        await store.send(.saveButtonTapped) { $0.isSaving = true }
        await store.receive(\.saveResponse.success) { $0.isSaving = false }
        await store.receive(\.delegate)
    }

    @Test
    func anEmptyNameFlagsAnErrorAndBlocksSaving() async {
        var initial = FavoriteEditFeature.State(serverURL: serverURL, favorite: favorite())
        initial.iconDraft = "BriefcaseIcon" // dirty, so only the name gates the save
        let store = TestStore(initialState: initial) { FavoriteEditFeature() }

        await store.send(.nameChanged(TestValue.blank)) { $0.nameDraft = TestValue.blank }
        #expect(store.state.nameError == .empty)
        #expect(store.state.isSaveEnabled == false)

        await store.send(.saveButtonTapped) // guarded: no effect
    }

    @Test
    func aSaveFailureSurfacesAMessage() async {
        var initial = FavoriteEditFeature.State(serverURL: serverURL, favorite: favorite())
        initial.nameDraft = TestFolder.projects
        let store = TestStore(initialState: initial) {
            FavoriteEditFeature()
        } withDependencies: {
            $0.filesClient.updateFavorite = { _, _, _, _, _ in throw FilesClientError.server(statusCode: 404) }
        }

        await store.send(.saveButtonTapped) { $0.isSaving = true }
        await store.receive(\.saveResponse.failure) {
            $0.isSaving = false
            $0.errorMessage = FilesClientError.server(statusCode: 404).userMessage
        }
    }
}
