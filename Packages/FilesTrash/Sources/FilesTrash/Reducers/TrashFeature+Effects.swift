import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import Foundation

extension TrashFeature {
    func load(_ state: inout State) -> Effect<Action> {
        if !state.phase.hasLoaded || state.phase.errorMessage != nil {
            state.phase = .loading
        }
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            try await send(.loadResponse(apiResult { try await filesClient.fetchTrash(serverURL) }))
        }
        .cancellable(id: CancelID.load, cancelInFlight: true)
    }

    func received(_ listing: TrashListing, into state: inout State) -> Effect<Action> {
        state.phase = .loaded
        state.items = IdentifiedArrayOf.firstWins(listing.items)
        state.isEnabled = listing.isEnabled
        state.retentionDays = listing.retentionDays
        state.refreshFailure = nil
        state.selectedIDs.formIntersection(state.items.ids)
        if let opened = state.text.opened, state.items[id: opened.itemID] == nil {
            state.text = .closed
            return .cancel(id: CancelID.text)
        }
        return .none
    }

    func purge(_ ids: [TrashItem.ID], forget: Bool, serverURL: URL) -> Effect<Action> {
        .run { [filesClient] send in
            try await send(.purgeResponse(apiResult { try await filesClient.purgeTrash(serverURL, ids, forget) }))
        }
        .cancellable(id: CancelID.mutation, cancelInFlight: true)
    }
}
