import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Foundation
import Localization
import SwiftUI

extension SharedFeature {
    func failLoad(_ state: inout State, segment: Segment, _ error: FilesClientError) -> Effect<Action> {
        let segmentEmpty = (segment == .byMe ? state.byMe : state.withMe).isEmpty
        if segmentEmpty {
            state.phases[segment] = .failure(error)
            state.refreshFailures[segment] = nil
        } else {
            state.phases[segment] = .loaded
            state.refreshFailures[segment] = state.refreshFailures[segment].next(error)
        }
        return .none
    }

    func cachedShares(_ state: State, _ segment: Segment) -> @Sendable () -> (value: [Share], fetchedAt: Date)? {
        ListCache.reader(
            jsonCacheStore,
            Self.cacheNamespace(segment),
            serverURL: state.serverURL,
            scope: state.cacheScope,
            as: [Share].self
        )
    }

    func load(_ state: inout State, segment: Segment) -> Effect<Action> {
        let current = segment == .byMe ? state.byMe : state.withMe
        let paint: Effect<Action>
        if !(state.phases[segment]?.hasLoaded ?? false), current.isEmpty {
            let cached = cachedShares(state, segment)
            paint = .run { send in
                guard let cached = cached() else { return }
                await send(.cachedSharesPainted(segment, cached.value))
            }
        } else {
            paint = .none
        }
        if state.phases[segment] != .loaded {
            state.phases[segment] = .loading
        }
        return .merge(paint, fetch(state, segment: segment))
    }

    func fetch(_ state: State, segment: Segment) -> Effect<Action> {
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            try await send(.sharesResponse(segment, apiResult {
                try segment == .byMe
                    ? await filesClient.mySharedLinks(serverURL)
                    : await filesClient.sharedWithMeLinks(serverURL)
            }))
        }
        .cancellable(id: CancelID.load(segment), cancelInFlight: true)
    }

    func syncCache(_ state: State, segment: Segment) {
        let shares = segment == .byMe ? state.byMe : state.withMe
        ListCache.save(
            jsonCacheStore,
            Self.cacheNamespace(segment),
            serverURL: state.serverURL,
            scope: state.cacheScope,
            value: Array(shares)
        )
    }

    func refresh(_ state: inout State) -> Effect<Action> {
        let current = state.phases[state.segment]
        state.phases.removeAll()
        state.phases[state.segment] = current == .loaded ? .loaded : nil
        state.requestedShareFileIDs.removeAll()
        return .concatenate(load(&state, segment: state.segment), loadUsers(state))
    }

    func loadUsers(_ state: State) -> Effect<Action> {
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            if let users = try? await filesClient.shareableUsers(serverURL) {
                await send(.usersResponse(users))
            }
        }
        .cancellable(id: CancelID.users, cancelInFlight: true)
    }
}
