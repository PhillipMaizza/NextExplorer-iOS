import AuthClient
import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import Localization
import NetworkClient
@testable import ShareExtensionFeature
import ShareUploads
import Testing
import TestUtils

extension ShareUploadFeatureTests {
    @MainActor
    @Suite(.isolatedDependencies)
    struct ShareUploadProgressTests: ShareUploadHarness {
        @Test
        func progressOnlyMovesForward() async {
            var state = ShareUploadFeature.State()
            state.phase = .preparing
            state.preparingTotal = 4
            let store = TestStore(initialState: state) { ShareUploadFeature() }

            await store.send(.progressed(PreparationProgress(completed: 2, fraction: 0.5))) {
                $0.progress = PreparationProgress(completed: 2, fraction: 0.5)
            }
            await store.send(.progressed(PreparationProgress(completed: 1, fraction: 0.9)))
            #expect(
                store.state.progress == PreparationProgress(completed: 2, fraction: 0.5),
                "a late older update never rewinds"
            )
            #expect(store.state.preparationFraction == 0.625)
            #expect(store.state.preparationProgress == 0.625)
            await store.send(.progressed(PreparationProgress(completed: 4, fraction: 0))) {
                $0.progress = PreparationProgress(completed: 4, fraction: 0)
            }
            #expect(store.state.preparationFraction == 1)
            #expect(store.state.preparationProgress == nil, "a file still being copied has no known progress")
        }

        @Test
        func theFractionHandlesAnEmptyPass() {
            var state = ShareUploadFeature.State()
            #expect(state.preparationFraction == 0)
            #expect(state.preparationProgress == nil)
            state.preparingTotal = 2
            state.progress = PreparationProgress(completed: 5, fraction: 1)
            #expect(state.preparationFraction == 1, "never above full")
        }

        @Test
        func theStepShownIsTheItemBeingReadAndNeverPastTheTotal() {
            var state = ShareUploadFeature.State()
            state.preparingTotal = 3
            #expect(state.preparingStep == 1)
            state.progress = PreparationProgress(completed: 1)
            #expect(state.preparingStep == 2)
            state.progress = PreparationProgress(completed: 3)
            #expect(state.preparingStep == 3, "the last item stays at 3 of 3")
            state.preparingTotal = 0
            state.progress = PreparationProgress()
            #expect(state.preparingStep == 0)
        }
    }
}
