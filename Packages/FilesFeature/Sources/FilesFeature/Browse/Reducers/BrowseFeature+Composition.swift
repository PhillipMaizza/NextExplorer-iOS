import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesArchive
import FilesClient
import FilesPermissions
import FilesPreview
import FilesSupport
import FolderPickerFeature
import Foundation

extension BrowseFeature {
    func mirrorChildWork(_ before: State.InFlightWork, _ after: State.InFlightWork) -> some ReducerOf<Self> {
        Reduce { state, _ in
            state.inFlight.formUnion(after.subtracting(before))
            state.inFlight.subtract(before.subtracting(after))
            return .none
        }
    }

    func claimStart(_ state: inout State, _ action: Action) -> Effect<Action> {
        if case let .delete(child) = action {
            state.inFlight.formUnion(state.delete.claim(for: child))
        } else if case let .archive(child) = action {
            state.inFlight.formUnion(state.archive.claim(for: child))
        } else if case let .newItem(child) = action {
            state.inFlight.formUnion(state.newItem.claim(for: child))
        }
        return .none
    }

    func claimTransferStart(_ state: inout State, _ action: Action) -> Effect<Action> {
        if case let .transfer(child) = action {
            state.inFlight.formUnion(state.transfer.claim(after: child))
        }
        return .none
    }

    func showingArchivePeek(_ id: FileItem.ID?) -> Reduce<State, Action> {
        Reduce { state, _ in
            let closing = state.archiveBrowser
            state.archiveBrowser = id == nil
                ? nil
                : state.previewItem.map { ArchiveBrowserFeature.State(archive: $0, serverURL: state.serverURL) }
            return closing.map { ArchiveBrowserFeature.release($0.source) } ?? .none
        }
    }

    func mirroringToasts(of base: some ReducerOf<Self>) -> some ReducerOf<Self> {
        base
            .onChange(of: \.archivePeekID) { _, id in showingArchivePeek(id) }
            .onChange(of: \.fileActionErrorMessage) { _, message in
                raising { state in state.isNameDialogOpen ? nil : message.map(BrowseToastSlot.Kind.warning) }
            }
            .onChange(of: \.downloadSuccessMessage) { _, message in
                raising { state in message.map { .downloaded($0, isInPreview: state.previewItem != nil) } }
            }
            .onChange(of: \.transfer.transferSuccessMessage) { _, message in
                raising { state in message.map { .transferred($0, canUndo: !state.undoStack.isEmpty) } }
            }
            .onChange(of: \.trashNotice) { _, notice in
                raising { state in notice.map { .movedToTrash(count: $0.count, canUndo: state.canUndoTrashing) } }
            }
        #if os(iOS)
            .onChange(of: \.clipboardStagedMessage) { _, message in
                raising { state in message.map { .clipboardStaged($0, isInPreview: state.previewItem != nil) } }
            }
        #endif
            .onChange(of: \.transfer.transferErrorMessage) { _, message in
                raising { _ in message.map(BrowseToastSlot.Kind.transferFailed) }
            }
            .onChange(of: \.inspectorVersions.menuNotice) { _, notice in
                Reduce { state, _ in
                    if let notice {
                        state.raiseInspectorToast(
                            notice.kind == .success
                                ? .success(notice.message)
                                : .failure(notice.message)
                        )
                    }
                    return .none
                }
            }
    }

    func raising(_ kind: @escaping (State) -> BrowseToastSlot.Kind?) -> Reduce<State, Action> {
        Reduce { state, _ in
            if let kind = kind(state) {
                state.toast.raise(kind)
            }
            return .none
        }
    }

    func reduceParentNotices(_ state: inout State, _ action: Action) -> Effect<Action> {
        let change = Self.folderContentsChange(after: action, directoryPath: state.directoryPath)
        let notice: Action.Delegate? = switch action {
        case let .itemsResponse(.failure(error)) where error.isNotFound:
            .listingAnswered(.notFound)
        case .itemsResponse:
            .listingAnswered(.ok)
        case .preview(.delegate(.closed)):
            .previewClosed
        case .renameResponse(.success):
            .renamed
        case let .delete(.delegate(.deleted(result))) where !result.removedIDs.isEmpty:
            .removed
        default:
            nil
        }
        return .concatenate(
            [change.map(Action.Delegate.contentsChanged), notice].compactMap { $0 }
                .map { .send(.delegate($0)) }
        )
    }

    @ReducerBuilder<State, Action>
    var browsing: some ReducerOf<Self> {
        Scope(state: \.inspector, action: \.inspector) { ItemInspectorFeature() }
        Scope(state: \.preview, action: \.preview) { BrowsePreviewFeature() }
        Scope(state: \.inspectorVersions, action: \.inspectorVersions) { VersionsFeature() }
        #if os(iOS)
            Scope(state: \.infoSheetVersions, action: \.infoSheetVersions) { VersionsFeature() }
        #endif
        Scope(state: \.uploads, action: \.uploads) { BrowseUploadsFeature() }
        Scope(state: \.folderSizing, action: \.folderSizes) { BrowseFolderSizesFeature() }
        Scope(state: \.offline, action: \.offline) { BrowseOfflineFeature() }
        Reduce(claimStart)
        CombineReducers {
            Scope(state: \.delete, action: \.delete) { BrowseDeleteFeature() }
            Scope(state: \.archive, action: \.archive) { BrowseArchiveFeature() }
            Scope(state: \.newItem, action: \.newItem) { BrowseNewItemFeature() }
            Scope(state: \.transfer, action: \.transfer) { BrowseTransferFeature() }
        }
        .onChange(of: \.delete.inFlight) { mirrorChildWork($0, $1) }
        .onChange(of: \.archive.inFlight) { mirrorChildWork($0, $1) }
        .onChange(of: \.createWork) { mirrorChildWork($0, $1) }
        .onChange(of: \.transferWork) { mirrorChildWork($0, $1) }
        Reduce(claimTransferStart)
        Reduce(reduceSearchInspector)
        Scope(state: \.search, action: \.search) { BrowseSearchFeature() }
        CombineReducers {
            Reduce(reduceListing)
            Reduce(reduceSearch)
            Reduce(reduceItemActions)
            Reduce(reduceSelection)
            Reduce(reduceMoves)
            Reduce(reduceInfo)
            Reduce(reduceVersionsDelegates)
            Reduce(reduceFolderSizeDelegates)
            Reduce(reduceLaunchFolder)
            Reduce(reduceParentNotices)
        }
        .ifLet(\.$permissions, action: \.permissions) {
            PermissionsFeature()
        }
        .ifLet(\.$officeEditor, action: \.officeEditor) {
            OfficeEditorFeature()
        }
        .ifLet(\.$archiveBrowser, action: \.archiveBrowser) {
            ArchiveBrowserFeature()
        }
        .onChange(of: \.items) { old, items in
            Reduce { state, _ in
                state.selectedItemIDs.formIntersection(
                    state.isSearching ? items.ids.union(state.selectableHits.ids) : items.ids
                )
                if state.isInfoShowingSelection {
                    return settleSelectionInfo(&state)
                }
                guard let shown = state.infoItem else { return .none }
                if shown.id == state.directoryPath {
                    guard old.count != items.count, let folder = state.folderItem(now: date.now) else { return .none }
                    return loadInfo(item: folder, settle: Constants.inspectorFollowDelay)
                }
                guard items[id: shown.id] == nil else { return .none }
                return .send(.inspector(.infoItemRemoved(shown.id)))
            }
        }
        .onChange(of: \.selectedItemIDs) { _, _ in
            Reduce { state, _ in
                settleSelectionInfo(&state)
            }
        }
    }
}
