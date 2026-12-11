import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import SwiftUI

extension SharedFeature {
    func reduceShared(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .onAppear:
            guard state.phase.shouldLoadOnAppear else { return .none }
            return .concatenate(load(&state, segment: state.segment), loadUsers(state))

        case .expiryClockStarted:
            return expiryClock()

        case let .expiryTick(now):
            let previousNow = state.now
            let crossesExpiry: (Share) -> Bool = { share in
                guard let expiresAt = share.expiresAt else { return false }
                return Self.expiryBoundaries(of: expiresAt).contains { $0 > previousNow && $0 <= now }
            }
            guard previousNow == .distantPast
                || state.byMe.contains(where: crossesExpiry)
                || state.withMe.contains(where: crossesExpiry)
            else {
                return .none
            }
            state.now = now
            return .none

        case .externalRevisionChanged:
            state.phases.removeAll()
            return load(&state, segment: state.segment)

        case let .segmentChanged(segment):
            state.segment = segment
            state.detail = nil
            switch state.phase(for: segment) {
            case .loading: return .none
            case .loaded: return fetch(state, segment: segment)
            case .idle, .failed: return load(&state, segment: segment)
            }

        case let .searchQueryChanged(query):
            state.searchQuery = query
            return .none

        default:
            return reduceFilterChangedAndRefreshRequested(&state, action)
        }
    }

    private func expiryClock() -> Effect<Action> {
        let clock = clock
        let date = date
        return .run { send in
            while !Task.isCancelled {
                await send(.expiryTick(date.now))
                try await clock.sleep(for: Self.expiryCheckInterval)
            }
        }
        .cancellable(id: CancelID.expiryClock, cancelInFlight: true)
    }

    func reduceFilterChangedAndRefreshRequested(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .filterChanged(segment, tapped):
            let filter = state.filter(afterTapping: tapped, in: segment)
            state.filters[segment] = filter == .all ? nil : filter
            return .none

        case .refreshRequested:
            state.phases.removeAll()
            state.requestedShareFileIDs.removeAll()
            return .concatenate(load(&state, segment: state.segment), loadUsers(state))

        case let .sortOptionChanged(option):
            state.sortOption = option
            return .none

        case let .sortDirectionChanged(direction):
            state.sortDirection = direction
            return .none

        case let .sharesResponse(segment, .success(shares)):
            state.phases[segment] = .loaded
            state.dataSources[segment] = .live
            let identified = IdentifiedArrayOf.firstWins(shares)
            if segment == .byMe {
                state.byMe = identified
            } else {
                state.withMe = identified
            }
            state.sharesChanged()
            syncCache(state, segment: segment)
            return .none

        default:
            return reduceSharesResponseAndOfflineSharesResolved(&state, action)
        }
    }

    func reduceSharesResponseAndOfflineSharesResolved(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .sharesResponse(segment, .failure(error)):
            guard error == .offline else { return failLoad(&state, segment: segment, error) }
            let readCached = cachedShares(state, segment)
            return .run { send in
                let cached = readCached()
                await send(.offlineSharesResolved(
                    segment,
                    cached: cached?.value,
                    fetchedAt: cached?.fetchedAt,
                    error: error
                ))
            }
            .cancellable(id: CancelID.load(segment))

        case let .offlineSharesResolved(segment, cached, fetchedAt, error):
            guard let cached, let fetchedAt else { return failLoad(&state, segment: segment, error) }
            let identified = IdentifiedArrayOf.firstWins(cached)
            if segment == .byMe {
                state.byMe = identified
            } else {
                state.withMe = identified
            }
            state.phases[segment] = .loaded
            state.dataSources[segment] = .cached(fetchedAt: fetchedAt)
            state.sharesChanged()
            return .none

        default:
            return reduceCachedSharesPaintedAndUsersResponse(&state, action)
        }
    }

    func reduceCachedSharesPaintedAndUsersResponse(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .cachedSharesPainted(segment, cached):
            let isEmpty = (segment == .byMe ? state.byMe : state.withMe).isEmpty
            guard state.phases[segment] == .loading, isEmpty else { return .none }
            let identified = IdentifiedArrayOf.firstWins(cached)
            if segment == .byMe {
                state.byMe = identified
            } else {
                state.withMe = identified
            }
            state.sharesChanged()
            return .none

        case let .usersResponse(users):
            state.userNames = Dictionary(
                users.map { ($0.id, $0.displayLabel) },
                uniquingKeysWith: { first, _ in first }
            )
            state.userEmails = Dictionary(
                users.compactMap { user in user.email.map { (user.id, $0) } },
                uniquingKeysWith: { first, _ in first }
            )
            state.sharesChanged()
            return .none

        case let .deleteTapped(share):
            state.deleteConfirmationShare = share
            return .none

        case .deleteCancelled:
            state.deleteConfirmationShare = nil
            return .none

        default:
            return reduceDeleteConfirmedAndDeleteResponse(&state, action)
        }
    }

    func reduceDeleteConfirmedAndDeleteResponse(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .deleteConfirmed:
            guard let share = state.deleteConfirmationShare else { return .none }
            state.deleteConfirmationShare = nil
            state.deletingIDs.insert(share.id)
            let serverURL = state.serverURL
            let filesClient = filesClient
            return .run { send in
                try await send(.deleteResponse(share.id, apiResult {
                    try await filesClient.deleteShareLink(serverURL, share.id)
                    return true
                }), animation: DSMotion.listDiff)
            }

        case let .deleteResponse(id, .success):
            state.deletingIDs.remove(id)
            state.byMe.remove(id: id)
            state.sharesChanged()
            syncCache(state, segment: .byMe)
            return .none

        case let .deleteResponse(id, .failure(error)):
            state.deletingIDs.remove(id)
            state.actionErrorMessage = error.userMessage
            return .none

        default:
            return reduceShareFileNeededAndShareFileResponse(&state, action)
        }
    }

    func reduceShareFileNeededAndShareFileResponse(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .shareFileNeeded(share):
            guard !state.requestedShareFileIDs.contains(share.id),
                  share.fileItem() != nil,
                  let path = share.browsePath
            else { return .none }
            state.requestedShareFileIDs.insert(share.id)
            let serverURL = state.serverURL
            let filesClient = filesClient
            return .run { send in
                do {
                    try await send(.shareFileResponse(share.id, filesClient.fetchMetadata(serverURL, path)))
                } catch {
                    await send(.shareFileFailed(share.id))
                }
            }

        case let .shareFileFailed(id):
            state.requestedShareFileIDs.remove(id)
            return .none

        case let .shareFileResponse(id, metadata):
            guard let share = state.byMe[id: id] else { return .none }
            state.shareFiles[id] = share.fileItem(size: metadata.size, modified: metadata.dateModified)
            return .none

        case let .editTapped(share):
            state.editPopover = nil
            state.editSheet = EditShareFeature.State(serverURL: state.serverURL, share: share, now: date.now)
            return .none

        case let .editPopoverTapped(share, popover):
            var edit = EditShareFeature.State(serverURL: state.serverURL, share: share, now: date.now)
            if popover == .limit {
                edit.target = .users
            }
            state.editPopover = popover
            state.editSheet = edit
            return .none

        default:
            return reduceAccessChoiceChosenAndPermissionsChosen(&state, action)
        }
    }

    func reduceAccessChoiceChosenAndPermissionsChosen(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .accessChoiceChosen(share, choice):
            var edit = EditShareFeature.State(serverURL: state.serverURL, share: share, now: date.now)
            guard edit.accessChoice != choice, state.editPopover != .inline else { return .none }
            if choice == .custom {
                state.customShareID = share.id
                return .none
            }
            state.customShareID = nil
            edit.permissions = choice.applied(to: edit.permissions, from: edit.accessChoice)
            edit.accessChoice = choice
            state.editPopover = .inline
            state.editSheet = edit
            return .send(.editSheet(.presented(.saveTapped)))

        case let .permissionsChosen(share, permissions):
            guard state.editPopover != .inline else { return .none }
            var edit = EditShareFeature.State(serverURL: state.serverURL, share: share, now: date.now)
            edit.accessChoice = .custom
            edit.permissions = permissions
            state.customShareID = share.id
            state.editPopover = .inline
            state.editSheet = edit
            return .send(.editSheet(.presented(.saveTapped)))

        case let .editSheet(.presented(.saveResponse(.failure(error))))
            where state.editPopover == .inline || state.editPopover == .label:
            state.actionErrorMessage = error.userMessage
            return .send(.editPopoverDismissed)

        case .labelEditEnded:
            guard state.editPopover == .label, let edit = state.editSheet else { return .none }
            if edit.hasChanges, !edit.trimmedLabel.isEmpty {
                return .send(.editSheet(.presented(.saveTapped)))
            }
            return .send(.editPopoverDismissed)

        default:
            return reduceEditPopoverDismissedAndEditSheet(&state, action)
        }
    }

    func reduceEditPopoverDismissedAndEditSheet(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .editPopoverDismissed:
            state.editPopover = nil
            state.editSheet = nil
            return .none

        case let .editSheet(.presented(.delegate(.updated(share)))):
            state.byMe[id: share.id] = share
            state.editSheet = nil
            state.editPopover = nil
            state.actionSuccessMessage = L10n.EditShare.saved
            state.sharesChanged()
            return .none

        case .editSheet:
            return .none

        case .actionToastShown:
            state.actionErrorMessage = nil
            state.actionSuccessMessage = nil
            return .none

        case let .detailOpened(segment, id):
            state.detail = Detail(segment: segment, id: id)
            return .none

        case .detailDismissed:
            state.detail = nil
            state.editSheet = nil
            return .none

        case let .detailShareSelected(id):
            if id != state.detail?.pushedShareID {
                state.editSheet = nil
            }
            state.detail?.pushedShareID = id
            return .none

        default:
            return reduceOpenTappedAndDownloadTapped(&state, action)
        }
    }

    func reduceOpenTappedAndDownloadTapped(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .openTapped(share):
            guard share.isDirectory, state.withMe[id: share.id] != nil, !state.isExpired(share) else {
                return .none
            }
            return .send(.delegate(.openFolder(path: share.receivedPath, title: share.itemName)))

        case let .downloadTapped(share):
            guard state.withMe[id: share.id] != nil, !state.isExpired(share), share.isDownloadAllowed,
                  let item = share.receivedFileItem
            else { return .none }
            return .send(.delegate(.downloadRequested([item])))

        case .delegate:
            return .none

        default:
            return .none
        }
    }
}
