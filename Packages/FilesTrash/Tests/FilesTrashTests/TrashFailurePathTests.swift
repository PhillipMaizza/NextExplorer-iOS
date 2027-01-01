import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesTrash
import Foundation
import Localization
import Testing
import TestUtils

extension TrashFeatureTests {
    private var serverError: FilesClientError {
        FilesClientError.server(statusCode: 500)
    }

    @Test("Deleting for good that fails shows the error, then reloads so the list is true")
    func aFailedPurgeIsReportedThenReloaded() async {
        var state = loadedState([report])
        state.confirmPhase = .running
        let store = store(state) { $0.filesClient.fetchTrash = { _ in Self.listing([report]) } }

        await store.send(.purgeResponse(.failure(serverError))) {
            $0.confirmPhase = .idle
            $0.notice = TrashNotice(
                title: L10n.Error.deleteFailed,
                reason: serverError.userMessage,
                kind: .failure,
                sequence: 1
            )
        }
        await store.receive(\.loadResponse.success)
    }

    @Test("Emptying the trash that fails shows the error, then reloads so the list is true")
    func aFailedEmptyIsReportedThenReloaded() async {
        var state = loadedState([report])
        state.confirmPhase = .running
        let store = store(state) { $0.filesClient.fetchTrash = { _ in Self.listing([report]) } }

        await store.send(.emptyResponse(.failure(serverError))) {
            $0.confirmPhase = .idle
            $0.notice = TrashNotice(
                title: L10n.Error.emptyTrashFailed,
                reason: serverError.userMessage,
                kind: .failure,
                sequence: 1
            )
        }
        await store.receive(\.loadResponse.success)
    }
}
