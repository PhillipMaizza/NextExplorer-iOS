import ComposableArchitecture
import CoreModels
import FilesClient

protocol ShareRecipientsState {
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

    mutating func toggleUser(_ id: User.ID) {
        if selectedUserIDs.contains(id) {
            selectedUserIDs.remove(id)
        } else {
            selectedUserIDs.insert(id)
        }
    }
}
