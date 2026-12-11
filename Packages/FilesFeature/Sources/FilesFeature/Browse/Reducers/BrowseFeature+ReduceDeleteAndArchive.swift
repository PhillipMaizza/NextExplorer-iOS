import ComposableArchitecture
import CoreModels
import FilesClient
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
            return sendAfterSettle(state, .rowTapped(file))

        case let .newFileResponse(.failure(error)):
            state.isPerformingFileAction = false
            state.fileActionErrorMessage = error.userMessage
            return .none

        default:
            return reduceDeleteOutcome(&state, action)
        }
    }

    func reduceDeleteOutcome(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .deleteConfirmedFromPreview:
            return .merge(
                .send(.previewDismissed),
                BrowseDeleteFeature().confirm(&state.deleteContext, deferred: true).map(Action.delete)
            )

        case .deletePermanentlyConfirmedFromPreview:
            return .merge(
                .send(.previewDismissed),
                BrowseDeleteFeature().confirm(&state.deleteContext, deferred: true, permanent: true)
                    .map(Action.delete)
            )

        case let .delete(.delegate(.deleted(result))):
            return applyDeleteResult(&state, result)

        case let .extractTapped(item, entryPaths):
            guard let entryPaths else {
                return extractZip(&state, ArchivePasswordPrompt(item: item, destination: .newFolder))
            }
            return extract(&state, item) { filesClient, serverURL in
                try await filesClient.extractArchiveEntries(serverURL, item, entryPaths)
            }

        case let .extractHereTapped(item):
            return extractZip(&state, ArchivePasswordPrompt(item: item, destination: .currentFolder))

        default:
            return reduceArchivePassword(&state, action)
        }
    }

    func reduceArchivePassword(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .archive(.delegate(.extracted(extracted))):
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
        case let .archive(.delegate(.failed(error))):
            state.fileActionErrorMessage = error.userMessage
            return refetchAfterAmbiguousFailure(&state, error)

        case let .compressTapped(item):
            return compress(&state, items: [item])

        case .compressSelectionTapped:
            return compress(&state, items: state.selectedItems)

        case let .archive(.delegate(.compressed(compressed))):
            guard compressed.path == state.directoryPath else { return refreshSearch(&state) }
            state.items.append(compressed)
            state.selectedItemIDs = [compressed.id]
            state.scrollTargetID = compressed.id
            syncListingCache(state)
            return load(&state)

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
