import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSettings
import FilesSupport
import Foundation
import Localization
import SwiftUI

extension OfflineTabFeature {
    private func loadSavedDownloads(_ state: inout State) {
        do {
            state.downloads = try IdentifiedArrayOf.firstWins(localDownloadStore.list(state.downloadScope))
            state.phase = .loaded
        } catch {
            let failure = (error as? FilesClientError) ?? .network(String(describing: error))
            state.phase = .failed(failure.userMessage)
        }
    }

    func reduceOfflineTab(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .onAppear:
            guard state.phase.shouldLoadOnAppear else { return .none }
            loadSavedDownloads(&state)
            return .none

        case .failureDetailsButtonTapped:
            state.failureDetails.toggle()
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
                state.actionErrorMessage = error.message(titled: L10n.Error.refreshFailed)
            }
            return .none

        case let .searchQueryChanged(query):
            state.searchQuery = query
            state.selectedDownloadIDs.formIntersection(state.displayedDownloads.map(\.id))
            return .none

        case let .sortChanged(option, direction):
            state.sortOption = option
            state.sortDirection = direction
            return .none

        case let .preferenceToggled(key, value):
            return .syncPreference(key, value, in: state.$preferences, serverURL: state.serverURL)

        default:
            return reduceSavedFileDelegates(&state, action)
        }
    }

    func reduceSavedFileDelegates(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .allDownloadsRemoved:
            state.downloads = []
            return .none

        case let .savedFile(.delegate(.removed(id))):
            state.downloads.remove(id: id)
            return .none

        case let .savedFile(.delegate(.renamed(downloads))):
            state.downloads = IdentifiedArrayOf.firstWins(downloads)
            return .none

        case let .pinnedRename(.delegate(.renamed(from, renamed))):
            return .merge(
                .send(.delegate(.offlineUnpinRequested(path: from))),
                .send(.delegate(.offlinePinRequested([renamed])))
            )

        case let .savedFile(.delegate(.failed(message))), let .pinnedRename(.delegate(.failed(message))):
            state.actionErrorMessage = message
            return .none

        case .savedFile, .pinnedRename, .info:
            return .none

        case let .shareButtonTapped(pinnedPaths, saved):
            return resolveSharedFiles(pinnedPaths: pinnedPaths, saved: saved, cacheScope: state.cacheScope)

        case let .shareResolved(urls):
            guard !urls.isEmpty else {
                state.actionErrorMessage = L10n.Offline.shareNotKept
                return .none
            }
            state.isSelecting = false
            state.clearSelection()
            state.keptShare = KeptFilesShare(urls: urls)
            return .none

        case .shareDismissed:
            state.keptShare = nil
            return .none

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

        case .closeInspectorRequested:
            guard let id = state.stack.path.ids.last else {
                state.tableSelection = []
                return .none
            }
            return .send(.stack(.path(.element(id: id, action: .inspector(.infoDismissed)))))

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

        case let .selectAllButtonTapped(pinnedPaths):
            state.selectedDownloadIDs = Set(state.displayedDownloads.map(\.id))
            state.selectedPinnedPaths = Set(pinnedPaths)
            return .none

        case .deselectAllButtonTapped:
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

        case .bulkDeleteButtonTapped:
            guard state.selectedCount > 0 else { return .none }
            state.bulkDeletePhase = .confirming
            return .none

        case let .deleteSelectionButtonTapped(ids):
            state.clearSelection()
            state.selectedDownloadIDs = ids
            guard !ids.isEmpty else { return .none }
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

        case let .pinnedItemButtonTapped(root):
            let path = root.path
            return .send(root.isDirectory ? .openFolderButtonTapped(path: path) : .pinnedFileButtonTapped(path: path))

        default:
            return reduceOpenFolderTappedAndPinnedFileTapped(&state, action)
        }
    }

    func reduceOpenFolderTappedAndPinnedFileTapped(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .pinnedLaunchFolderToggleButtonTapped(root):
            return .send(.delegate(.launchFolderToggleRequested(path: root.path)))

        case let .enclosingFolderButtonTapped(root):
            return .send(.delegate(.showInEnclosingFolder(path: root.path)))

        case let .openFolderButtonTapped(path):
            let name = (path as NSString).lastPathComponent
            return .send(.stack(.folderJumped(path: path, title: name.isEmpty ? path : name)))

        case let .pinnedFileButtonTapped(path):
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
            host.offline = BrowseOfflineFeature.State(
                cacheScope: host.cacheScope,
                directoryPath: host.directoryPath,
                pinned: [item.id]
            )
            return .send(.previewCover(.opened(host, item: item)))

        default:
            return reducePreviewHost(&state, action)
        }
    }

    func reducePreviewHost(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .previewCover(.delegate(.offlinePinRequested(items))):
            .send(.delegate(.offlinePinRequested(items)))

        case let .previewCover(.delegate(.offlineUnpinRequested(path))):
            .merge(
                .send(.previewCover(.closeRequested)),
                .send(.delegate(.offlineUnpinRequested(path: path)))
            )

        case let .previewCover(.delegate(.downloadRequested(items))):
            .send(.delegate(.downloadRequested(items)))

        case let .previewCover(.delegate(.saveRequested(requests))):
            .send(.delegate(.saveRequested(requests)))

        case .previewCover(.delegate(.goToSharedTab)):
            .send(.delegate(.goToSharedTab))

        case .previewCover(.delegate(.hostSharesRequested)):
            .send(.previewCover(.viewSharesButtonTapped))

        case .previewCover:
            .none

        default:
            reducePathDelegateRelays(&state, action)
        }
    }

    func reducePathDelegateRelays(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .stack(.delegate(.browse(.offlinePinRequested(items)))):
            .send(.delegate(.offlinePinRequested(items)))

        case let .stack(.delegate(.browse(.offlineUnpinRequested(path)))):
            .send(.delegate(.offlineUnpinRequested(path: path)))

        case let .stack(.delegate(.browse(.uploadRequested(files)))):
            .send(.delegate(.uploadRequested(files)))

        case let .stack(.delegate(.browse(.downloadRequested(items)))):
            .send(.delegate(.downloadRequested(items)))

        case let .stack(.delegate(.browse(.saveRequested(requests)))):
            .send(.delegate(.saveRequested(requests)))

        case .stack(.delegate(.browse(.favoritesChanged))):
            .send(.delegate(.favoritesChanged))

        case let .stack(.delegate(.browse(.launchFolderToggleRequested(path)))):
            .send(.delegate(.launchFolderToggleRequested(path: path)))

        case .stack(.delegate(.browse(.launchFolderInfoRequested))):
            .send(.delegate(.launchFolderInfoRequested))

        case .stack(.delegate(.browse(.goToSharedTab))):
            .send(.delegate(.goToSharedTab))

        case .stack(.delegate(.browse(.openTrashButtonTapped))):
            .send(.delegate(.openTrashButtonTapped))

        default:
            reduceOfflineRunPhaseChangedAndSortHeaderTapped(&state, action)
        }
    }

    func reduceOfflineRunPhaseChangedAndSortHeaderTapped(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .offlineRunPhaseChanged(phase):
            state.offlineRunPhase = phase
            return .none

        case let .inspectedLocalFileRequested(row):
            state.inspectedLocalFile = nil
            return resolveLocalFile(of: row)

        case let .inspectedLocalFileResolved(rowID, url):
            state.inspectedLocalFile = InspectedLocalFile(rowID: rowID, url: url)
            return .none

        case let .sortHeaderButtonTapped(option):
            state.sortDirection = state.sortDirection.afterTapping(option, current: state.sortOption)
            state.sortOption = option
            return .none

        case .sortSheetButtonTapped:
            state.isSortSheetPresented = true
            return .none

        case .stack, .delegate:
            return .none

        default:
            return .none
        }
    }
}
