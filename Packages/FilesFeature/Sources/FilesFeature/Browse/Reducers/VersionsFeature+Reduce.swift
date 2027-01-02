import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import Localization

extension VersionsFeature {
    enum CancelID { case load }

    typealias Operation = @Sendable (FilesClient, URL, String, Send<Action>) async throws -> Void

    func reduceVersions(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .loadRequested(item, serverURL, account, settle):
            return load(&state, item: item, serverURL: serverURL, account: account, settle: settle)

        case let .featuresLoaded(serverURL, isVersionsEnabled):
            state.featuresServerURL = serverURL
            state.isServerEnabled = isVersionsEnabled
            return .none

        case let .historyLoaded(history, fileID, serverURL, account):
            guard state.serverURL == serverURL, state.account == account else { return .none }
            state.isServerEnabled = history.isEnabled
            state.histories[fileID] = history
            state.failedLoads.remove(fileID)
            return .none

        case let .historyFailed(fileID, serverURL, account):
            guard state.serverURL == serverURL, state.account == account else { return .none }
            state.failedLoads.insert(fileID)
            return .none

        case let .revealRequested(id):
            state.revealRequest = id
            return .none

        case .revealHandled:
            state.revealRequest = nil
            return .none

        case .delegate:
            return .none

        default:
            return reduceChanges(&state, action)
        }
    }

    func reduceChanges(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .changeRefreshed(refreshed, fileID, serverURL, account):
            guard state.serverURL == serverURL, state.account == account else { return .none }
            if let refreshed {
                state.histories[fileID] = refreshed
            }
            return .none

        case let .changeFailed(message, fileID, isFromMenu):
            #if os(iOS)
                state.openingVersionID = nil
            #endif
            if isFromMenu || state.item?.id == fileID {
                state.notice = state.notice.next(.failure, message)
            }
            return .none

        case let .changeEnded(change):
            state.runningChanges.remove(change)
            return .none

        case let .changeSucceeded(message, fileID, isFromMenu):
            if isFromMenu || state.item?.id == fileID {
                state.notice = state.notice.next(.success, message)
            }
            return .none

        default:
            return reduceVersionActions(&state, action)
        }
    }

    func reduceVersionActions(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .downloadDestinationChosen(version, target, destination):
            return perform(&state, on: target) { client, serverURL, path, _ in
                try await client.downloadVersion(serverURL, path, version.id, destination)
            }

        case let .pinToggled(version):
            return perform(&state, .pin(version.id)) { client, serverURL, path, _ in
                _ = try await client.updateVersion(serverURL, path, version.id, nil, !version.isPinned)
            }

        case let .saveCopyButtonTapped(version, target):
            guard let folder = (target ?? state.item)?.path else { return .none }
            return perform(
                &state,
                .saveCopy(version.id),
                on: target,
                changesFiles: true
            ) { client, serverURL, path, _ in
                _ = try await client.copyVersion(serverURL, path, version.id, folder)
            }

        default:
            return reduceDialogs(&state, action)
        }
    }

    private func load(
        _ state: inout State,
        item: FileItem,
        serverURL: URL,
        account: String,
        settle: Duration
    ) -> Effect<Action> {
        if state.serverURL != serverURL || state.account != account {
            state.histories = [:]
            state.failedLoads = []
            state.featuresServerURL = nil
        }
        if state.item?.id != item.id {
            state.dialog = nil
            state.replacePicker = nil
            #if os(iOS)
                state.openingVersionID = nil
            #endif
        }
        state.item = item
        state.serverURL = serverURL
        state.account = account
        state.notice = nil
        state.failedLoads.remove(item.id)
        guard !item.isDirectory else { return .cancel(id: CancelID.load) }
        return fetchHistory(
            item: item,
            serverURL: serverURL,
            account: account,
            settle: settle,
            needsFeatures: state.featuresServerURL != serverURL
        )
        .cancellable(id: CancelID.load, cancelInFlight: true)
    }

    private func fetchHistory(
        item: FileItem,
        serverURL: URL,
        account: String,
        settle: Duration,
        needsFeatures: Bool
    ) -> Effect<Action> {
        let clock = clock
        let filesClient = filesClient
        return .run { send in
            if settle > .zero {
                try? await clock.sleep(for: settle)
                guard !Task.isCancelled else { return }
            }
            if needsFeatures, let features = try? await filesClient.serverFeatures(serverURL) {
                await send(.featuresLoaded(serverURL: serverURL, isVersionsEnabled: features.isVersionsEnabled))
            }
            guard !Task.isCancelled else { return }
            do {
                let loaded = try await filesClient.fetchVersions(serverURL, item.id)
                await send(.historyLoaded(loaded, fileID: item.id, serverURL: serverURL, account: account))
            } catch is CancellationError {
                return
            } catch {
                await send(.historyFailed(fileID: item.id, serverURL: serverURL, account: account))
            }
        }
    }

    func perform(
        _ state: inout State,
        _ kind: VersionChange.Kind? = nil,
        on target: FileItem? = nil,
        changesFiles: Bool = false,
        success: String? = nil,
        failure: String? = nil,
        operation: @escaping Operation
    ) -> Effect<Action> {
        guard let serverURL = state.serverURL, let account = state.account, let file = target ?? state.item else {
            return .none
        }
        let change = kind.map { VersionChange(kind: $0, fileID: file.id) }
        if let change, !state.runningChanges.insert(change).inserted {
            return .none
        }
        let isFromMenu = target != nil
        let filesClient = filesClient
        state.notice = nil
        return .run { send in
            do {
                try await operation(filesClient, serverURL, file.id, send)
                if changesFiles {
                    await send(.delegate(.filesChanged))
                }
                if let success {
                    await send(.changeSucceeded(success, fileID: file.id, isFromMenu: isFromMenu))
                }
                let refreshed = try? await filesClient.fetchVersions(serverURL, file.id)
                await send(.changeRefreshed(
                    refreshed,
                    fileID: file.id,
                    serverURL: serverURL,
                    account: account
                ))
            } catch {
                noteSessionExpiry(error)
                let message = (error as? FilesClientError)?.userMessage ?? error.localizedDescription
                await send(.changeFailed(
                    [failure, message].compactMap(\.self).joined(separator: "\n"),
                    fileID: file.id,
                    isFromMenu: isFromMenu
                ))
            }
            if let change {
                await send(.changeEnded(change))
            }
        }
    }
}

extension VersionsNotice? {
    func next(_ kind: VersionsNotice.Kind, _ message: String) -> VersionsNotice {
        VersionsNotice(kind: kind, message: message, serial: (self?.serial ?? 0) + 1)
    }
}
