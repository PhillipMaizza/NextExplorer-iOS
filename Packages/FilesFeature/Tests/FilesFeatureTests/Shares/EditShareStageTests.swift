import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct EditShareStageTests {
    typealias Stage = EditShareFeature.State.Stage

    private func state(_ stage: Stage) -> EditShareFeature.State {
        var state = EditShareFeature.State(serverURL: TestHost.serverURL, share: .editFixture(), now: MockDate.date)
        state.label = TestFolder.docs
        state.stage = stage
        return state
    }

    struct ReadingCase: Sendable {
        let stage: Stage
        let isConfirmingDiscard: Bool
        let isSaving: Bool
        let isSaveEnabled: Bool
    }

    @Test("Each stage reads as one screen state, and a running save can't be sent again", arguments: [
        ReadingCase(stage: .editing, isConfirmingDiscard: false, isSaving: false, isSaveEnabled: true),
        ReadingCase(stage: .confirmingDiscard, isConfirmingDiscard: true, isSaving: false, isSaveEnabled: true),
        ReadingCase(stage: .saving, isConfirmingDiscard: false, isSaving: true, isSaveEnabled: false),
    ])
    func readings(_ testCase: ReadingCase) {
        let state = state(testCase.stage)

        #expect(state.isConfirmingDiscard == testCase.isConfirmingDiscard)
        #expect(state.isSaving == testCase.isSaving)
        #expect(state.isSaveEnabled == testCase.isSaveEnabled)
    }

    @Test("Cancel with edits asks while editing, and changes nothing while asking or saving", arguments: [
        (Stage.editing, Stage.confirmingDiscard),
        (.confirmingDiscard, .confirmingDiscard),
        (.saving, .saving),
    ])
    func cancelTapped(from: Stage, expected: Stage) async {
        let store = TestStore(initialState: state(from)) { EditShareFeature() }

        if from == expected {
            await store.send(.cancelTapped)
        } else {
            await store.send(.cancelTapped) { $0.stage = expected }
        }
    }

    @Test("Keep Editing answers only the question; a late answer never stops a save", arguments: [
        (Stage.editing, Stage.editing),
        (.confirmingDiscard, .editing),
        (.saving, .saving),
    ])
    func discardCancelled(from: Stage, expected: Stage) async {
        let store = TestStore(initialState: state(from)) { EditShareFeature() }

        if from == expected {
            await store.send(.discardCancelled)
        } else {
            await store.send(.discardCancelled) { $0.stage = expected }
        }
    }

    @Test("Save sends one request from a form at rest, and never a second over a running save", arguments: [
        (Stage.editing, true),
        (.confirmingDiscard, true),
        (.saving, false),
    ])
    func saveTapped(from: Stage, sends: Bool) async {
        let requests = LockIsolated(0)
        let failure = FilesClientError.server(statusCode: 403)
        let store = TestStore(initialState: state(from)) { EditShareFeature() } withDependencies: {
            $0.date = .constant(MockDate.date)
            $0.filesClient.updateShareLink = { _, _, _ in
                requests.withValue { $0 += 1 }
                throw failure
            }
        }

        guard sends else {
            await store.send(.saveTapped)
            #expect(requests.value == 0)
            return
        }
        await store.send(.saveTapped) { $0.stage = .saving }
        await store.receive(\.saveResponse.failure) {
            $0.stage = .editing
            $0.errorMessage = failure.userMessage
        }
        #expect(requests.value == 1)
    }

    @Test("Discard leaves the sheet from every stage and closes the question", arguments: [
        (Stage.editing, Stage.editing),
        (.confirmingDiscard, .editing),
        (.saving, .saving),
    ])
    func discardConfirmed(from: Stage, expected: Stage) async {
        let dismissals = LockIsolated(0)
        let store = TestStore(initialState: state(from)) { EditShareFeature() } withDependencies: {
            $0.dismiss = DismissEffect { dismissals.withValue { $0 += 1 } }
        }

        if from == expected {
            await store.send(.discardConfirmed)
        } else {
            await store.send(.discardConfirmed) { $0.stage = expected }
        }
        await store.finish()

        #expect(dismissals.value == 1)
    }
}
