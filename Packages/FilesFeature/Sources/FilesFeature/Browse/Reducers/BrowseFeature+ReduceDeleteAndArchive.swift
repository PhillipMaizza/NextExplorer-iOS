import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import Localization
import SwiftUI

extension BrowseFeature {
    func reduceDeleteOutcome(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .deleteConfirmedFromPreview:
            return .merge(.send(.previewDismissed), .send(.delete(.deleteConfirmedAfterPreview(permanent: false))))

        case .deletePermanentlyConfirmedFromPreview:
            return .merge(.send(.previewDismissed), .send(.delete(.deleteConfirmedAfterPreview(permanent: true))))

        case let .delete(.delegate(.deleted(result))):
            return applyDeleteResult(&state, result)

        case let .extractButtonTapped(item, entryPaths):
            let extraction = entryPaths.map { BrowseArchiveFeature.Extraction.entries(item, $0) }
                ?? .zip(ArchivePasswordPrompt(item: item, destination: .newFolder))
            return extract(state, item, extraction)

        case let .extractHereButtonTapped(item):
            return extract(state, item, .zip(ArchivePasswordPrompt(item: item, destination: .currentFolder)))

        case let .archivePasswordSubmitted(password):
            let canExtract = state.archivePasswordPrompt.map { state.actions(for: $0.item).canExtract } ?? false
            return .send(.archive(.archivePasswordSubmitted(
                password, canExtract: canExtract, screenWork: state.inFlight
            )))

        case .archivePasswordCancelled:
            return .send(.archive(.archivePasswordCancelled(screenWork: state.inFlight)))

        default:
            return reduceArchivePassword(&state, action)
        }
    }

    func reduceArchivePassword(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .archive(.delegate(.extracted(extracted))):
            let here = extracted.filter { $0.path == state.directoryPath }
            guard !here.isEmpty else { return refreshSearch(state) }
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

        case let .compressButtonTapped(item):
            return compress(state, items: [item])

        case .compressSelectionButtonTapped:
            return compress(state, items: state.selectedItems)

        case let .archive(.delegate(.compressed(compressed))):
            guard compressed.path == state.directoryPath else { return refreshSearch(state) }
            state.items.append(compressed)
            state.selectedItemIDs = [compressed.id]
            state.scrollTargetID = compressed.id
            syncListingCache(state)
            return load(&state)

        case let .keptShareButtonTapped(items):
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

        case let .downloadButtonTapped(item):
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
