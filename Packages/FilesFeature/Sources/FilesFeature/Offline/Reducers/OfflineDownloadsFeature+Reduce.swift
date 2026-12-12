import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import Localization
import NetworkClient

extension OfflineDownloadsFeature {
    func pinRoots(_ roots: [FileItem], in state: inout State, store: OfflineFileStore) {
        let existingRoots = store.pinnedRoots()
        let existingPaths = Set(existingRoots.map(\.path))
        let newRoots = roots.map { OfflinePinnedRoot(path: $0.id, isDirectory: $0.isDirectory) }
        state.pendingPinPaths.formUnion(Set(newRoots.map(\.path)).subtracting(existingPaths))
        store.setPinnedRoots(Self.mergedRoots(existing: existingRoots, adding: newRoots))
    }

    static func refusal(_ walk: OfflineWalkResult, freeBytes: Int64) -> Action? {
        if walk.files.isEmpty, walk.hasIncompleteWalk {
            return .waitingForNetwork
        }
        return fits(walk.files, freeBytes: freeBytes) ? nil : .insufficientSpace
    }

    static func fits(_ files: [FileItem], freeBytes: Int64) -> Bool {
        files.reduce(Int64(0)) { $0 + max($1.size, 0) } <= freeBytes
    }

    func beginDownload(_ state: inout State, roots: [FileItem]) -> Effect<Action> {
        let offlineFileStore = offlineFileStore.pinned(to: state.scope)
        guard !roots.isEmpty else { return .none }
        state.$progress.withLock {
            $0 = OfflineDownloadProgress()
            $0.phase = .preparing
        }
        let serverURL = state.serverURL
        let scope = state.scope
        let filesClient = filesClient
        let deviceStorage = deviceStorage
        let now = date.now
        pinRoots(roots, in: &state, store: offlineFileStore)
        return .run { send in
            try await CacheAccountScope.withPinned(scope) {
                let walk = try await Self.walk(
                    roots: roots, serverURL: serverURL, filesClient: filesClient,
                    onListing: Self.listingSink(offlineFileStore, fetchedAt: now)
                )
                let files = walk.files
                if let refusal = Self.refusal(walk, freeBytes: deviceStorage.freeBytes()) {
                    await send(refusal)
                    return
                }
                await send(.prepared(fileCount: files.count))
                offlineFileStore.setInterrupted(true)
                await BackgroundActivity.run(name: Constants.downloadTaskName) {
                    await Self.runDownloads(files, serverURL: serverURL, filesClient: filesClient, send: send)
                }
                offlineFileStore.reconcile()
                if Task.isCancelled {
                    return
                }
                await send(.completed)
            }
        } catch: { error, send in
            guard !(error is CancellationError) else { return }
            await send(.failed((error as? FilesClientError)?.userMessage ?? L10n.Offline.downloadFailed))
        }
        .cancellable(id: CancelID(scope: state.scope), cancelInFlight: true)
    }

    func reduceOfflineDownloads(_ state: inout State, _ action: Action) -> Effect<Action> {
        let offlineFileStore = offlineFileStore.pinned(to: state.scope)
        switch action {
        case let .startDownload(roots):
            return beginDownload(&state, roots: roots)

        case .resyncButtonTapped:
            guard !state.progress.isActive else { return .none }
            guard connectivity.isOnline() else {
                state.$progress.withLock {
                    $0 = OfflineDownloadProgress()
                    $0.phase = .waitingForNetwork
                }
                return .none
            }
            state.$progress.withLock {
                $0 = OfflineDownloadProgress()
                $0.phase = .preparing
            }
            return syncPinnedRoots(state: &state, shouldAnnounceWhenNothingPending: true)

        case let .autoSync(force):
            guard !state.progress.isActive, connectivity.isOnline() else { return .none }
            if state.progress.phase == .waitingForNetwork {
                state.$progress.withLock { $0 = OfflineDownloadProgress() }
            }
            if !force, let last = offlineFileStore.lastAutoSyncAt(),
               date.now.timeIntervalSince(last) < Constants.autoSyncMinInterval
            {
                return .none
            }
            let resuming = offlineFileStore.wasInterrupted()
            if resuming {
                state.$progress.withLock {
                    $0 = OfflineDownloadProgress()
                    $0.phase = .preparing
                }
            }
            return syncPinnedRoots(state: &state, shouldAnnounceWhenNothingPending: resuming)

        default:
            return reduceUploadsLandedAndAccountDeactivated(&state, action)
        }
    }

    func reduceUploadsLandedAndAccountDeactivated(_ state: inout State, _ action: Action) -> Effect<Action> {
        let offlineFileStore = offlineFileStore.pinned(to: state.scope)
        switch action {
        case let .uploadsLanded(destinations):
            guard !state.progress.isActive, connectivity.isOnline() else { return .none }
            let covering = offlineFileStore.pinnedRoots().filter { root in
                root.isDirectory && destinations.contains { root.keeps($0) }
            }
            guard !covering.isEmpty else { return .none }
            return syncPinnedRoots(
                state: &state,
                shouldAnnounceWhenNothingPending: false,
                limitedTo: Set(covering.map(\.path))
            )

        case let .accountDeactivated(scope):
            state.pendingPinPaths = []
            state.$progress.withLock { $0 = OfflineDownloadProgress() }
            return .cancel(id: CancelID(scope: scope))

        case .autoSyncFailed:
            offlineFileStore.setInterrupted(false)
            state.$progress.withLock {
                if $0.isActive {
                    $0 = OfflineDownloadProgress()
                }
            }
            return .none

        case let .prepared(fileCount):
            let now = date.now
            state.$progress.withLock {
                $0.phase = .downloading
                $0.filesTotal = fileCount
                $0.downloadStartedAt = now
            }
            return .send(.delegate(.runChanged(.prepared)))

        case let .willDownload(name):
            state.$progress.withLock { $0.currentName = name }
            return .none

        default:
            return reduceProgressedAndCompleted(&state, action)
        }
    }

    private func finish(
        _ state: inout State,
        _ phase: OfflineDownloadProgress.Phase,
        as change: Action.RunChange
    ) -> Effect<Action> {
        offlineFileStore.pinned(to: state.scope).setInterrupted(false)
        state.pendingPinPaths = []
        state.$progress.withLock {
            $0.phase = phase
            $0.currentName = ""
        }
        return .send(.delegate(.runChanged(change)))
    }

    func reduceProgressedAndCompleted(_ state: inout State, _ action: Action) -> Effect<Action> {
        let offlineFileStore = offlineFileStore.pinned(to: state.scope)
        switch action {
        case let .progressed(filesDone, unitsDone):
            state.$progress.withLock {
                $0.filesDone = max($0.filesDone, filesDone)
                $0.unitsDone = max($0.unitsDone, unitsDone)
            }
            return .none

        case .completed:
            return finish(&state, .completed, as: .completed)

        case .waitingForNetwork:
            return finish(&state, .waitingForNetwork, as: .waitingForNetwork)

        case let .failed(message):
            offlineFileStore.setInterrupted(false)
            state.pendingPinPaths = []
            state.$progress.withLock { $0.phase = .failed(message) }
            return .send(.delegate(.runChanged(.failed)))

        case .insufficientSpace:
            offlineFileStore.setInterrupted(false)
            state.$progress.withLock { $0.phase = .failed(L10n.Offline.selectionInsufficientSpace) }
            return rollBackPendingPins(&state)

        default:
            return reduceCancelTappedAndDismissStatusTapped(&state, action)
        }
    }

    func rollBackPendingPins(_ state: inout State) -> Effect<Action> {
        let offlineFileStore = offlineFileStore.pinned(to: state.scope)
        let rolledBack = state.pendingPinPaths
        state.pendingPinPaths = []
        guard !rolledBack.isEmpty else { return .none }
        return .run { _ in
            offlineFileStore.setPinnedRoots(offlineFileStore.pinnedRoots().filter { !rolledBack.contains($0.path) })
            offlineFileStore.reconcile()
        }
    }

    func reduceCancelTappedAndDismissStatusTapped(_ state: inout State, _ action: Action) -> Effect<Action> {
        let offlineFileStore = offlineFileStore.pinned(to: state.scope)
        switch action {
        case .cancelButtonTapped:
            offlineFileStore.setInterrupted(false)
            state.$progress.withLock { $0 = OfflineDownloadProgress() }
            return .concatenate(.cancel(id: CancelID(scope: state.scope)), rollBackPendingPins(&state))

        case .dismissStatusButtonTapped:
            state.$progress.withLock { $0 = OfflineDownloadProgress() }
            return .none

        case let .unpinButtonTapped(path):
            state.pendingPinPaths.remove(path)
            let remove: Effect<Action> = .run { send in
                offlineFileStore.removeRoot(path)
                await send(.unpinFinished)
            }
            guard state.progress.isActive else { return remove }
            state.$progress.withLock { $0 = OfflineDownloadProgress() }
            return .concatenate(
                .cancel(id: CancelID(scope: state.scope)),
                remove,
                .send(.autoSync(force: true))
            )

        case .unpinFinished:
            return .send(.delegate(.runChanged(.unpinned)))

        default:
            return reducePinnedRootsRemovedAndRemoveAllOfflineTapped(&state, action)
        }
    }

    func reducePinnedRootsRemovedAndRemoveAllOfflineTapped(_ state: inout State, _ action: Action) -> Effect<Action> {
        let offlineFileStore = offlineFileStore.pinned(to: state.scope)
        switch action {
        case .pinnedRootsRemoved:
            guard state.progress.isActive else { return .none }
            state.$progress.withLock { $0 = OfflineDownloadProgress() }
            return .concatenate(
                .cancel(id: CancelID(scope: state.scope)),
                .send(.autoSync(force: true))
            )

        case .removeAllOfflineButtonTapped:
            state.$progress.withLock { $0 = OfflineDownloadProgress() }
            return .concatenate(
                .cancel(id: CancelID(scope: state.scope)),
                .run { _ in offlineFileStore.removeCurrentAccount() }
            )

        default:
            return .none
        }
    }
}
