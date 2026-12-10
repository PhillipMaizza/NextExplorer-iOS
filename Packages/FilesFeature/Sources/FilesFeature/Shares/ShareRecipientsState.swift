import ComposableArchitecture
import CoreModels
import FilesClient
import FolderPickerFeature
import Foundation

protocol ShareRecipientsState {
    var serverURL: URL { get }
    var target: ShareTarget { get }
    var shareableUsers: IdentifiedArrayOf<User> { get set }
    var selectedUserIDs: Set<User.ID> { get set }
    var usersPhase: DataPhase { get set }
}

extension ShareRecipientsState {
    mutating func apply(shareableUsers result: Result<[User], FilesClientError>) {
        switch result {
        case let .success(users):
            usersPhase = .loaded
            shareableUsers = IdentifiedArrayOf.firstWins(users)
        case let .failure(error):
            usersPhase = .failed(error.userMessage)
        }
    }

    /// Specific users needs the list of people to pick from; it loads once per page.
    mutating func loadUsersIfNeeded<Action>(
        _ filesClient: @autoclosure () -> FilesClient,
        as response: @escaping @Sendable (Result<[User], FilesClientError>) -> Action
    ) -> Effect<Action> {
        guard target == .users, usersPhase.shouldLoadOnAppear else { return .none }
        usersPhase = .loading
        let serverURL = serverURL
        let client = filesClient()
        return .run { send in
            try await send(response(apiResult { try await client.shareableUsers(serverURL) }))
        }
    }

    mutating func toggleUser(_ id: User.ID) {
        selectedUserIDs.formSymmetricDifference([id])
    }
}
