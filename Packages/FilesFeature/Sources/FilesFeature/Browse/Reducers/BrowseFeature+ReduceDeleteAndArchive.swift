import ComposableArchitecture
import CoreModels
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import SwiftUI

extension BrowseFeature {
    func reduceNewFileFinishAndDelete(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .newFileResponse(.success(file)):
            state.isPerformingFileAction = false
            state.isNewFileSheetPresented = false
            state.items.append(file)
            state.selectedItemIDs = [file.id]
            state.scrollTargetID = file.id
            recordUndo(&state, FileUndoEntry(.madeNew(file)))
            syncListingCache(state)
            state.newlyCreatedFileID = file.id
            let clock = clock
            return .run { send in
                try await clock.sleep(for: Constants.previewActionSettleDelay)
                await send(.rowTapped(file))
            }
            .cancellable(id: state.cancelID(.previewDeferredAction), cancelInFlight: true)

        case let .newFileResponse(.failure(error)):
            state.isPerformingFileAction = false
            state.fileActionErrorMessage = error.userMessage
            return .none

        case .deleteCancelled:
            state.deleteConfirmationItem = nil
            state.deleteImpactCheck = .idle
            return .cancel(id: state.cancelID(.deleteImpact))

        case let .deleteImpactResponse(.success(impact)):
            state.deleteImpactCheck = .loaded(impact)
            return .none

        case .deleteImpactResponse(.failure):
            state.deleteImpactCheck = .unavailable
            return .none

        case .deleteConfirmed:
            return confirmDelete(&state)

        default:
            return reduceDeleteOutcome(&state, action)
        }
    }

    func reduceDeleteOutcome(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .deleteConfirmedFromPreview:
            return .merge(
                .send(.previewDismissed),
                confirmDelete(&state, deferred: true)
            )

        case let .deletePermanentlyConfirmed(fromPreview):
            guard fromPreview else { return confirmDelete(&state, permanent: true) }
            return .merge(
                .send(.previewDismissed),
                confirmDelete(&state, deferred: true, permanent: true)
            )

        case .keptDeletePermanentlyConfirmed:
            return deleteKeptPermanently(&state)

        case .keptDeleteDismissed:
            state.keptDeletes = []
            return .none

        case let .deleteResponse(.success(result)):
            state.isPerformingFileAction = false
            return applyDeleteResult(&state, result)

        case let .deleteResponse(.failure(error)):
            state.isPerformingFileAction = false
            state.fileActionErrorMessage = error.userMessage
            return refetchAfterAmbiguousFailure(&state, error)

        case let .extractTapped(item, entryPaths):
            guard let entryPaths else {
                return extractZip(&state, ArchivePasswordPrompt(item: item, destination: .newFolder), password: nil)
            }
            return extract(&state, item) { filesClient, serverURL in
                try await filesClient.extractArchiveEntries(serverURL, item, entryPaths)
            }

        case let .extractHereTapped(item):
            return extractZip(&state, ArchivePasswordPrompt(item: item, destination: .currentFolder), password: nil)

        default:
            return reduceArchivePassword(&state, action)
        }
    }

    func reduceArchivePassword(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case var .archivePasswordRequired(prompt):
            state.isPerformingFileAction = false
            state.fileActionProgressMessage = nil
            if let shown = state.archivePasswordPrompt, shown.item == prompt.item,
               shown.destination == prompt.destination
            {
                prompt = shown
                prompt.invalidAttempts += 1
            }
            state.archivePasswordPrompt = prompt
            return .none

        case let .archivePasswordSubmitted(password):
            guard let prompt = state.archivePasswordPrompt, !password.isEmpty else { return .none }
            return extractZip(&state, prompt, password: password)

        case .archivePasswordCancelled:
            guard !state.isPerformingFileAction else { return .none }
            state.archivePasswordPrompt = nil
            return .none

        case let .extractResponse(.success(extracted)):
            state.isPerformingFileAction = false
            state.fileActionProgressMessage = nil
            state.archivePasswordPrompt = nil
            let here = extracted.filter { $0.path == state.directoryPath }
            guard !here.isEmpty else { return refreshSearch(&state) }
            for item in here where state.items[id: item.id] == nil {
                state.items.append(item)
            }
            state.selectedItemIDs = Set(here.map(\.id))
            state.scrollTargetID = here.first?.id
            syncListingCache(state)
            return .none

        default:
            return reduceCompress(&state, action)
        }
    }

    func reduceCompress(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .extractResponse(.failure(error)):
            state.isPerformingFileAction = false
            state.fileActionProgressMessage = nil
            state.archivePasswordPrompt = nil
            state.fileActionErrorMessage = error.userMessage
            return refetchAfterAmbiguousFailure(&state, error)

        case let .compressTapped(item):
            return compress(&state, items: [item])

        case .compressSelectionTapped:
            return compress(&state, items: state.selectedItems)

        case let .compressResponse(.success(compressed)):
            state.isPerformingFileAction = false
            state.fileActionProgressMessage = nil
            guard compressed.path == state.directoryPath else { return refreshSearch(&state) }
            state.items.append(compressed)
            state.selectedItemIDs = [compressed.id]
            state.scrollTargetID = compressed.id
            syncListingCache(state)
            return load(&state)

        case let .compressResponse(.failure(error)):
            state.isPerformingFileAction = false
            state.fileActionProgressMessage = nil
            state.fileActionErrorMessage = error.userMessage
            return refetchAfterAmbiguousFailure(&state, error)

        case let .keptShareTapped(items):
            state.fileActionErrorMessage = nil
            let files = items.filter { !$0.isDirectory }
            let store = offlineFileStore.pinned(to: state.cacheScope)
            return .run { send in
                await send(.keptShareResolved(files.compactMap { store.localURLIgnoringStaleness($0) }))
            }

        default:
            return reduceKeptShareAndDownload(&state, action)
        }
    }

    func reduceKeptShareAndDownload(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .keptShareResolved(urls):
            guard !urls.isEmpty else {
                state.fileActionErrorMessage = L10n.Offline.shareNotKept
                return .none
            }
            state.isSelecting = false
            state.selectedItemIDs = []
            state.keptShare = KeptFilesShare(urls: urls)
            return .none

        case .keptShareDismissed:
            state.keptShare = nil
            return .none

        case let .downloadTapped(item):
            guard state.actions(for: item).canDownload else { return .none }
            #if os(macOS)
                return startDownload(&state, item: item)
            #else
                guard !item.isDirectory else { return .none }
                if state.previewItem != nil {
                    state.downloadSuccessMessage = L10n.DownloadQueue.barTitleOne(item.name)
                }
                return .send(.delegate(.downloadRequested([item])))
            #endif

        default:
            return .none
        }
    }
}
