import ComposableArchitecture
import CoreModels
import DesignSystem
import FolderPickerFeature
import Foundation

extension BrowseFeature {
    func mirroringToasts(of base: some ReducerOf<Self>) -> some ReducerOf<Self> {
        base
            .onChange(of: \.fileActionErrorMessage) { _, message in
                raising { _ in message.map(BrowseToastSlot.Kind.warning) }
            }
            .onChange(of: \.downloadSuccessMessage) { _, message in
                raising { state in message.map { .downloaded($0, isInPreview: state.previewItem != nil) } }
            }
            .onChange(of: \.transferSuccessMessage) { _, message in
                raising { state in message.map { .transferred($0, canUndo: !state.undoStack.isEmpty) } }
            }
            .onChange(of: \.trashNotice) { _, notice in
                raising { state in notice.map { .movedToTrash(count: $0.count, canUndo: state.canUndoTrashing) } }
            }
        #if os(iOS)
            .onChange(of: \.clipboardStagedMessage) { _, message in
                raising { _ in message.map(BrowseToastSlot.Kind.success) }
            }
        #endif
            .onChange(of: \.launchFolderNotice) { _, message in
                raising { _ in message.map(BrowseToastSlot.Kind.success) }
            }
            .onChange(of: \.transferErrorMessage) { _, message in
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

    @ReducerBuilder<State, Action>
    var browsing: some ReducerOf<Self> {
        Scope(state: \.inspectorVersions, action: \.inspectorVersions) { VersionsFeature() }
        #if os(iOS)
            Scope(state: \.infoSheetVersions, action: \.infoSheetVersions) { VersionsFeature() }
        #endif
        CombineReducers {
            Reduce(reduceListing)
            Reduce(reduceSearch)
            Reduce(reduceItemActions)
            Reduce(reduceSelection)
            Reduce(reduceMoves)
            Reduce(reduceInfo)
            Reduce(reduceVersionsDelegates)
            Reduce(reducePreviewChrome)
            Reduce(reduceFolderSizes)
            Reduce(reduceLaunchFolder)
        }
        .ifLet(\.$destinationPicker, action: \.destinationPicker) {
            DestinationPickerFeature()
        }
        .ifLet(\.$uploadReview, action: \.uploadReview) {
            UploadReviewFeature()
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
        .onChange(of: \.archivePeekID) { _, id in
            Reduce { state, _ in
                let closing = state.archiveBrowser
                state.archiveBrowser = id == nil
                    ? nil
                    : state.previewItem.map {
                        ArchiveBrowserFeature.State(archive: $0, serverURL: state.serverURL)
                    }
                return closing.map { ArchiveBrowserFeature.release($0.source) } ?? .none
            }
        }
        .onChange(of: \.items) { old, items in
            Reduce { state, _ in
                state.selectedItemIDs.formIntersection(items.ids)
                if state.isInfoShowingSelection {
                    return settleSelectionInfo(&state)
                }
                guard let shown = state.infoItem else { return .none }
                if shown.id == state.directoryPath {
                    guard old.count != items.count, let folder = state.folderItem(now: date.now) else { return .none }
                    return loadInfo(&state, item: folder, settle: Constants.inspectorFollowDelay)
                }
                guard items[id: shown.id] == nil else { return .none }
                return closeInfo(&state)
            }
        }
        .onChange(of: \.selectedItemIDs) { _, _ in
            Reduce { state, _ in
                settleSelectionInfo(&state)
            }
        }
    }
}
