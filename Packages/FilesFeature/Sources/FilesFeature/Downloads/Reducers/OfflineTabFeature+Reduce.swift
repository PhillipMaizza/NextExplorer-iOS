import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import SwiftUI

extension OfflineTabFeature {
    func reduceOfflineTab(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .onAppear:
            guard state.phase.shouldLoadOnAppear else { return .none }
            do {
                state.downloads = try IdentifiedArrayOf.firstWins(localDownloadStore.list(state.downloadScope))
                state.phase = .loaded
            } catch {
                let failure = (error as? FilesClientError) ?? .network(String(describing: error))
                state.phase = .failed(failure.userMessage)
            }
            return .none

        case .refreshButtonTapped:
            return load(&state)

        case let .downloadsResponse(.success(downloads)):
            state.phase = .loaded
            state.downloads = IdentifiedArrayOf.firstWins(downloads)
            return .none

        case let .downloadsResponse(.failure(error)):
            if state.downloads.isEmpty {
                state.phase = .failed(error.userMessage)
            } else {
                state.phase = .loaded
                state.actionErrorMessage = error.userMessage
            }
            return .none

        case let .deleteTapped(download):
            state.previewedDownload = nil
            state.deleteConfirmationItem = download
            return .none

        case .deleteCancelled:
            state.deleteConfirmationItem = nil
            return .none

        case .deleteConfirmed:
            return confirmDelete(&state)

        default:
            return reduceDeleteResponse(&state, action)
        }
    }

    func reduceDeleteResponse(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .deleteResponse(.success(id)):
            state.downloads.remove(id: id)
            return .none

        case let .deleteResponse(.failure(error)):
            state.actionErrorMessage = error.userMessage
            return .none

        case let .renameTapped(download):
            state.previewedDownload = nil
            state.renameItem = download
            return .none

        case .renameCancelled:
            state.renameItem = nil
            return .none

        case let .renameConfirmed(newName):
            return confirmRename(&state, newName: newName)

        case let .renameResponse(.success(downloads)):
            state.renameItem = nil
            state.downloads = IdentifiedArrayOf.firstWins(downloads)
            return .none

        case let .renameResponse(.failure(error)):
            state.renameItem = nil
            state.actionErrorMessage = error.userMessage
            return .none

        case let .searchQueryChanged(query):
            state.searchQuery = query
            return .none

        case let .sortOptionChanged(option):
            state.sortOption = option
            return .none

        case let .sortDirectionChanged(direction):
            state.sortDirection = direction
            return .none

        case let .preferenceToggled(key, value):
            return .syncPreference(key, value, in: state.$preferences, serverURL: state.serverURL)

        default:
            return reduceSelectModeToggledAndTableSelectionChanged(&state, action)
        }
    }

    func reduceSelectModeToggledAndTableSelectionChanged(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .selectModeToggled:
            state.isSelecting.toggle()
            state.clearSelection()
            state.tableSelection = []
            return .none

        case let .tableSelectionChanged(selection):
            state.tableSelection = selection
            return .none

        case let .itemSelectionToggled(id):
            state.selectedDownloadIDs.formSymmetricDifference([id])
            return .none

        case let .pinnedSelectionToggled(path):
            state.selectedPinnedPaths.formSymmetricDifference([path])
            return .none

        case let .selectionSwept(pinnedPaths, downloadIDs):
            guard state.isSelecting else { return .none }
            state.selectedPinnedPaths = pinnedPaths
            state.selectedDownloadIDs = downloadIDs.intersection(state.downloads.map(\.id))
            return .none

        case let .selectAllTapped(pinnedPaths):
            state.selectedDownloadIDs = Set(state.displayedDownloads.map(\.id))
            state.selectedPinnedPaths = Set(pinnedPaths)
            return .none

        case .deselectAllTapped:
            state.clearSelection()
            return .none

        default:
            return reducePinnedSelectionRemovedAndShownPinnedPathsChanged(&state, action)
        }
    }

    func reducePinnedSelectionRemovedAndShownPinnedPathsChanged(
        _ state: inout State,
        _ action: Action
    ) -> Effect<Action> {
        switch action {
        case .pinnedSelectionRemoved:
            state.isSelecting = false
            state.clearSelection()
            return .none

        case let .shownPinnedPathsChanged(paths):
            state.selectedPinnedPaths.formIntersection(paths)
            return .none

        case .bulkDeleteTapped:
            guard !state.selectedDownloadIDs.isEmpty else { return .none }
            state.bulkDeletePhase = .confirming
            return .none

        case .bulkDeleteCancelled:
            state.bulkDeletePhase = .idle
            return .none

        case .bulkDeleteConfirmed:
            return confirmBulkDelete(&state)

        case let .bulkDeleteResponse(deletedIDs):
            for id in deletedIDs {
                state.downloads.remove(id: id)
            }
            state.selectedDownloadIDs.subtract(deletedIDs)
            if state.selectedDownloadIDs.isEmpty {
                state.isSelecting = false
                state.clearSelection()
            }
            return .none

        case let .pinnedItemTapped(root):
            return .send(root.isDirectory ? .openFolderTapped(path: root.path) : .pinnedFileTapped(path: root.path))

        default:
            return reduceOpenFolderTappedAndPinnedFileTapped(&state, action)
        }
    }

    func reduceOpenFolderTappedAndPinnedFileTapped(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .openFolderTapped(path):
            guard let serverURL = state.serverURL else { return .none }
            let name = (path as NSString).lastPathComponent
            state.forwardStack = []
            BrowseNavigation.jump(
                to: path,
                title: name.isEmpty ? path : name,
                serverURL: serverURL,
                isKeptOffline: true,
                stack: &state.path
            )
            return .none

        case let .pinnedFileTapped(path):
            guard let serverURL = state.serverURL else { return .none }
            let name = (path as NSString).lastPathComponent
            let parent = (path as NSString).deletingLastPathComponent
            let item = offlineFileStore.pinned(to: state.cacheScope).matchingPinnedCopy(FileItem(
                name: name,
                path: parent,
                dateModified: date.now,
                size: 0,
                kind: (name as NSString).pathExtension.lowercased()
            ))
            let folderName = (parent as NSString).lastPathComponent
            var host = BrowseFeature.State.previewHost(
                for: item,
                serverURL: serverURL,
                folderTitle: folderName.isEmpty ? L10n.Browse.navigationTitle : folderName
            )
            host.offlineItemIDs = [item.id]
            host.offlinePinnedItemIDs = [item.id]
            state.previewHost = host
            return .send(.previewHost(.presented(.rowTapped(item))))

        default:
            return reducePreviewHost(&state, action)
        }
    }

    func reducePreviewHost(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .previewHost(.presented(.delegate(.offlinePinRequested(items)))):
            return .send(.delegate(.offlinePinRequested(items)))

        case let .previewHost(.presented(.delegate(.offlineUnpinRequested(path)))):
            state.previewHost = nil
            return .send(.delegate(.offlineUnpinRequested(path: path)))

        case let .previewHost(.presented(.delegate(.downloadRequested(items)))):
            return .send(.delegate(.downloadRequested(items)))

        case let .previewHost(.presented(.delegate(.saveRequested(requests)))):
            return .send(.delegate(.saveRequested(requests)))

        case .previewHost(.presented(.delegate(.goToSharedTab))), .viewSharesFromPreviewTapped:
            guard state.previewHost?.hasOpenOfficeEditor != true else {
                return .merge(.send(.previewHost(.presented(.previewDismissed))), .send(.delegate(.goToSharedTab)))
            }
            state.previewHost = nil
            return .send(.delegate(.goToSharedTab))

        case .previewHost(.presented(.previewDismissed)):
            guard state.previewHost?.previewItem == nil else { return .none }
            state.previewHost = nil
            return .none

        case let .previewHost(.presented(.deleteResponse(.success(result)))) where !result.removedIDs.isEmpty:
            state.previewHost = nil
            return .none

        case .previewHost:
            return .none

        case .goBack:
            state.goBack()
            return .none

        case .goForward:
            state.goForward()
            return .none

        default:
            return reducePathDelegateRelays(&state, action)
        }
    }

    func reducePathDelegateRelays(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .path(.element(id: _, action: .delegate(.openFolder(item)))):
            guard let serverURL = state.serverURL else { return .none }
            state.forwardStack = []
            state.path.append(BrowseNavigation.screen(for: item, serverURL: serverURL, isKeptOffline: true))
            return .none

        case let .path(.element(id: _, action: .delegate(.openPath(path, title)))):
            guard let serverURL = state.serverURL else { return .none }
            state.forwardStack = []
            BrowseNavigation.jump(
                to: path,
                title: title,
                serverURL: serverURL,
                isKeptOffline: true,
                stack: &state.path
            )
            return .none

        case let .path(.element(id: _, action: .delegate(.offlinePinRequested(items)))):
            return .send(.delegate(.offlinePinRequested(items)))

        case let .path(.element(id: _, action: .delegate(.offlineUnpinRequested(path)))):
            return .send(.delegate(.offlineUnpinRequested(path: path)))

        case let .path(.element(id: _, action: .delegate(.uploadRequested(files)))):
            return .send(.delegate(.uploadRequested(files)))

        case let .path(.element(id: _, action: .delegate(.downloadRequested(items)))):
            return .send(.delegate(.downloadRequested(items)))

        case let .path(.element(id: _, action: .delegate(.saveRequested(requests)))):
            return .send(.delegate(.saveRequested(requests)))

        case .path(.element(id: _, action: .delegate(.favoritesChanged))):
            return .send(.delegate(.favoritesChanged))

        case .path(.element(id: _, action: .delegate(.goToSharedTab))):
            return .send(.delegate(.goToSharedTab))

        case .path(.element(id: _, action: .delegate(.openTrashTapped))):
            return .send(.delegate(.openTrashTapped))

        default:
            return reducePathContentsChanged(&state, action)
        }
    }

    func reducePathContentsChanged(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .path(.element(id: id, action: .delegate(.keptFolderEmptied(removedPaths)))):
            state.path.pop(from: id)
            return .merge(state.path.ids.map {
                .send(.path(.element(id: $0, action: .keptItemsRemoved(paths: removedPaths))))
            })

        case .path(.element(id: _, action: .delegate(.directoryContentsChanged))):
            return .merge(state.path.ids.map { .send(.path(.element(id: $0, action: .refreshButtonTapped))) })

        case let .downloadPreviewTapped(download):
            state.previewedDownload = download
            return .none

        case let .offlineRunPhaseChanged(phase):
            state.offlineRunPhase = phase
            return .none

        case let .inspectedLocalFileRequested(row):
            state.inspectedLocalFile = nil
            return resolveLocalFile(of: row)

        case let .inspectedLocalFileResolved(rowID, url):
            state.inspectedLocalFile = InspectedLocalFile(rowID: rowID, url: url)
            return .none

        case let .sortHeaderTapped(option):
            state.sortDirection = state.sortDirection.afterTapping(option, current: state.sortOption)
            state.sortOption = option
            return .none

        case .sortSheetTapped:
            state.isSortSheetPresented = true
            return .none

        case .offlineAvailabilityChanged:
            return .merge(
                state.path.ids
                    .map { .send(.path(.element(id: $0, action: .offlineAvailabilityRequested))) }
            )

        case .path, .delegate:
            return .none

        default:
            return .none
        }
    }
}
