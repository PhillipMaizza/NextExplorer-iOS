import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesShareLinks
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

    @Test("Cancel with edits asks while editing, and changes nothing while asking or saving", arguments: [
        (Stage.editing, Stage.confirmingDiscard),
        (.confirmingDiscard, .confirmingDiscard),
        (.saving, .saving),
    ])
    func cancelButtonTapped(from: Stage, expected: Stage) async {
        let store = TestStore(initialState: state(from)) { EditShareFeature() }

        if from == expected {
            await store.send(.cancelButtonTapped)
        } else {
            await store.send(.cancelButtonTapped) { $0.stage = expected }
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
    func saveButtonTapped(from: Stage, sends: Bool) async {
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
            await store.send(.saveButtonTapped)
            #expect(requests.value == 0)
            return
        }
        await store.send(.saveButtonTapped) { $0.stage = .saving }
        await store.receive(\.saveResponse.failure) {
            $0.stage = .editing
            $0.errorMessage = failure.userMessage
        }
        await store.receive(.delegate(.saveFailed(failure.userMessage)))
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
