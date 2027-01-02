import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
import Foundation
import ReducerLaws
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct ServerSettingsLawTests {
    private nonisolated static let token = APIToken(
        id: "t1",
        name: "Backup",
        scope: .read,
        createdAt: TestValue.timestampNov10
    )

    private nonisolated static func tokens(
        _ dialog: APITokensFeature.Dialog? = nil
    ) -> APITokensFeature.State {
        var state = APITokensFeature.State(serverURL: TestHost.serverURL, phase: .loaded, tokens: [token])
        state.dialog = dialog
        return state
    }

    @Test(arguments: [
        ChangeLaw<APITokensFeature>(
            \.createResponse,
            state: tokens(.create(.init(name: "New", password: TestUser.alice))),
            closed: { tokens() },
            trigger: .createSubmitted
        ) { $0.filesClient.createAPIToken = { [call = $1] _, _, _, _, _ in
            try await call()
            throw FilesClientError.offline
        } },
        ChangeLaw(
            \.renameResponse,
            state: tokens(.rename(.init(id: token.id, name: "Other"))),
            closed: { tokens() },
            trigger: .renameSubmitted,
            retry: [.retryChangeButtonTapped]
        ) { $0.filesClient.renameAPIToken = { [call = $1] _, _, _ in
            try await call()
            return token
        } },
        ChangeLaw(
            \.revokeResponse,
            state: tokens(.revoke(token)),
            closed: { tokens() },
            trigger: .revokeConfirmed,
            retry: [.retryChangeButtonTapped]
        ) { $0.filesClient.revokeAPIToken = { [call = $1] _, _ in try await call() } },
    ])
    func apiTokens(_ law: ChangeLaw<APITokensFeature>) async {
        await law.check(APITokensFeature(), failure: FilesClientError.offline)
    }
}
