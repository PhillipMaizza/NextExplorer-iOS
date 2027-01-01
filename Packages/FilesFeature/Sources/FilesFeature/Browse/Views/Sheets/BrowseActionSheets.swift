import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSettings
import FilesSupport
import FolderPickerFeature
import Localization
import NXTSwiftUI
import SwiftUI

/// The sheets and alerts a file action raises, over whichever surface is frontmost: the list, or
/// the preview cover. One reducer state drives both, so each presentation is bound only while its
/// surface is the one on screen.
struct BrowseActionSheets: ViewModifier {
    @Bindable var store: StoreOf<BrowseFeature>
    let isInPreview: Bool
    @Binding var shareTarget: FileItem?
    /// From the folder picker appearing until its sheet has fully closed.
    @Binding var isDestinationPickerOnScreen: Bool
    @AppStorage(AppStorageKeys.showExtensionWhenRenaming) private var shouldShowExtensionWhenRenaming = false
    @Environment(\.isRegularLayout) private var isRegularLayout
    private var isFrontmost: Bool {
        (store.previewItem != nil) == isInPreview
    }

    func body(content: Content) -> some View {
        content
            .sheet(item: destinationPickerBinding, onDismiss: { isDestinationPickerOnScreen = false }) {
                destinationPicker($0)
            }
            .dsAlert(isPresented: .shown(isDeleteShown)) { deleteSheet }
            .dsAlert(isPresented: .shown(isKeptShown)) { keptSheet }
            .dsSheet(item: renameBinding) { renameSheet($0) }
            .dsSheet(item: isFrontmost ? $shareTarget : .constant(nil)) { shareSheet($0) }
            .dsAlert(isPresented: .shown(isTransferConflictShown)) { transferConflictAlert }
        #if os(iOS)
            .dsSheet(item: infoBinding) { infoSheet($0) }
            .dsSheet(isPresented: .shown(
                store.bulkDownloadChoice != nil && isFrontmost,
                onDismiss: cancelBulkDownload
            )) {
                bulkDownloadSheet
            }
            .dsSheet(isPresented: .shown(
                store.archivePasswordPrompt != nil && isFrontmost && !isRegularLayout,
                onDismiss: cancelArchivePassword
            )) { archivePasswordSheet }
            .sheet(isPresented: .shown(isArchivePasswordAlertShown)) { archivePasswordAlert }
        #else
            .sheet(isPresented: .shown(isArchivePasswordAlertShown)) { archivePasswordAlert }
            .dsAlert(isPresented: .shown(store.bulkDownloadChoice != nil && isFrontmost)) { bulkDownloadAlert }
        #endif
    }

    #if os(iOS)
        private func infoSheet(_ phase: BrowseInfoSheetPhase) -> some View {
            BrowseInfoSheetContent(
                phase: phase,
                metadata: store.infoMetadata,
                usage: store.infoUsage,
                errorMessage: store.infoErrorMessage,
                isVersionsEnabled: store.isVersionsEnabled,
                serverURL: store.serverURL,
                account: store.cacheScope,
                versions: store.scope(state: \.infoSheetVersions, action: \.infoSheetVersions),
                onRetry: { store.send(.inspector(.infoRetryButtonTapped)) },
                onDismiss: { store.send(.inspector(.infoDismissed)) },
                onShowAllVersions: { store.send(.versionsButtonTapped($0)) }
            )
        }
    #endif

    private func destinationPicker(_ pickerStore: StoreOf<DestinationPickerFeature>) -> some View {
        DestinationPickerView(store: pickerStore)
            .onAppear { isDestinationPickerOnScreen = true }
        #if os(macOS)
            .environment(\.pickerItemTile, PickerItemTile { [serverURL = store.serverURL] item, size in
                AnyView(FileTile(item: item, serverURL: serverURL, size: size, shouldShowPlayBadge: false))
            })
        #endif
    }

    private var transferConflictAlert: DSAlertSheet {
        DSAlertSheet.transferConflict(store.transferConflict) { choice in
            store.send(.transfer(.transferConflictResolved(choice)), animation: choice == nil ? nil : DSMotion.listDiff)
        }
    }

    @ViewBuilder
    private var archivePasswordAlert: some View {
        if let prompt = store.archivePasswordPrompt {
            ArchivePasswordAlert(
                prompt: prompt,
                isBusy: store.isPerformingFileAction,
                onSubmit: { store.send(.archivePasswordSubmitted($0)) },
                onCancel: { store.send(.archivePasswordCancelled) }
            )
        }
    }

    #if os(iOS)
        private var bulkDownloadSheet: some View {
            BrowseDownloadChoiceSheet(
                count: store.bulkDownloadChoice?.count ?? 0,
                archiveName: store.bulkArchiveName,
                onSave: { store.send(.bulkDownloadSaved($0, to: $1)) },
                onCancel: { store.send(.bulkDownloadChoiceMade(nil)) }
            )
        }

        @ViewBuilder
        private var archivePasswordSheet: some View {
            if let prompt = store.archivePasswordPrompt {
                ArchivePasswordSheet(
                    prompt: prompt,
                    isBusy: store.isPerformingFileAction,
                    onSubmit: { store.send(.archivePasswordSubmitted($0)) },
                    onCancel: { store.send(.archivePasswordCancelled) }
                )
            }
        }
    #else
        private var bulkDownloadAlert: DSAlertSheet {
            DSAlertSheet(
                icon: .download,
                title: L10n.Browse.downloadAsTitle(store.bulkDownloadChoice?.count ?? 0),
                confirmTitle: L10n.Browse.downloadOneArchive,
                dismissTitle: L10n.Dialog.dontDownload,
                neutralTitle: L10n.Browse.downloadSeparateFiles,
                onConfirm: { store.send(.bulkDownloadChoiceMade(.oneArchive)) },
                onNeutral: { store.send(.bulkDownloadChoiceMade(.separateFiles)) },
                onDismiss: { store.send(.bulkDownloadChoiceMade(nil)) }
            )
        }
    #endif

    private func cancelBulkDownload() {
        if store.bulkDownloadChoice != nil {
            store.send(.bulkDownloadChoiceMade(nil))
        }
    }

    private func cancelArchivePassword() {
        if store.archivePasswordPrompt != nil {
            store.send(.archivePasswordCancelled)
        }
    }

    private var isArchivePasswordAlertShown: Bool {
        store.archivePasswordPrompt != nil && isFrontmost && showsPasswordAlert
    }

    private var showsPasswordAlert: Bool {
        #if os(macOS)
            true
        #else
            isRegularLayout
        #endif
    }

    /// The folder picker over whichever surface is frontmost.
    private var destinationPickerBinding: Binding<StoreOf<DestinationPickerFeature>?> {
        let scoped = $store.scope(state: \.transfer.destinationPicker, action: \.transfer.destinationPicker)
        return Binding(
            get: { isFrontmost ? scoped.wrappedValue : nil },
            set: { scoped.wrappedValue = $0 }
        )
    }

    /// The sheet is dismiss disabled and only closes through one of `DSAlertSheet`'s own buttons,
    /// which drive the reducer directly.
    private var isDeleteShown: Bool {
        store.deleteConfirmationItem != nil && isFrontmost && BrowseDeleteCopy.isReady(store.deleteImpactCheck)
    }

    private var deleteSheet: DSAlertSheet {
        // A single item preview dismisses the cover and defers the delete so the row animates out
        // on the list. The gallery (and the list) delete in place. Either way
        // `deleteConfirmationItem` clears synchronously, so no binding flicker.
        let fromPreview = isInPreview && !store.isPreviewInGallery
        func confirmAction(permanent: Bool) -> BrowseFeature.Action {
            fromPreview
                ? .deleteConfirmedFromPreview(permanent: permanent)
                : .delete(.deleteConfirmed(permanent: permanent))
        }
        return BrowseDeleteCopy.alert(
            title: BrowseDeleteCopy.title(confirming: store.deleteConfirmationItem, check: store.deleteImpactCheck),
            check: store.deleteImpactCheck,
            onConfirm: { store.send(confirmAction(permanent: false)) },
            onDeletePermanently: { store.send(confirmAction(permanent: true)) },
            onDismiss: { store.send(.delete(.deleteCancelled)) }
        )
    }

    /// Up once a delete left items the trash refused; only the surface on screen shows it.
    private var isKeptShown: Bool {
        !store.keptDeletes.isEmpty && isFrontmost
    }

    private var keptSheet: DSAlertSheet {
        BrowseDeleteCopy.keptAlert(
            store.keptDeletes,
            onDeletePermanently: { store.send(.keptDeletePermanentlyConfirmed) },
            onDismiss: { store.send(.delete(.keptDeleteDismissed)) }
        )
    }

    /// Drives the rename `NameInputSheet`; a swipe down dismiss routes back through the reducer
    /// so `renameSheetItem` clears. The reducer also nils it itself on a completed rename.
    private var renameBinding: Binding<FileItem?> {
        Binding(
            get: { isFrontmost && (isInPreview || isRenameSheetSurface) ? store.renameSheetItem : nil },
            set: {
                if $0 == nil {
                    store.send(.renameCancelled)
                }
            }
        )
    }

    private func renameSheet(_ item: FileItem) -> some View {
        let naming = RenameNaming(
            name: item.name,
            isDirectory: item.isDirectory,
            showsExtension: shouldShowExtensionWhenRenaming
        )
        return NameInputSheet(
            icon: IconKit.rename,
            title: L10n.Browse.renameTitle,
            label: L10n.Browse.renameLabel,
            confirmTitle: L10n.Common.save,
            initialName: naming.initialName,
            isBusy: store.isPerformingFileAction,
            serverError: store.fileActionErrorMessage,
            additionalRule: { [items = store.items] name in
                FileNameValidation.takenMessage(naming.saved(name), in: items, except: item.id)
            },
            shouldEditEnding: !item.isDirectory && shouldShowExtensionWhenRenaming,
            onConfirm: { store.send(.renameConfirmed(naming.saved($0))) },
            onCancel: { store.send(.renameCancelled) }
        )
    }

    private func shareSheet(_ item: FileItem) -> some View {
        BrowseShareLinkSheet(store: store, item: item) {
            store.send(isInPreview ? .goToSharedTabFromPreview : .delegate(.tab(.goToSharedTab)))
        }
    }

    /// The button closures own dismissal (they clear `transferConflict`), so SwiftUI closing it fires no
    /// second resolve into a torn down sheet. Waits for the folder picker to finish closing: a card can't
    /// present while the sheet under it is still on its way out, and would be dropped.
    private var isTransferConflictShown: Bool {
        store.transferConflict != nil && !isDestinationPickerOnScreen && isFrontmost
    }

    private var isRenameSheetSurface: Bool {
        switch store.renameSurface {
        case .sheet: true
        case .table: false
        case .inspector: !isRegularLayout
        }
    }

    private var isInfoSheetSurface: Bool {
        isInPreview ? store.isInfoFromPreview : !isRegularLayout
    }

    private var infoBinding: Binding<BrowseInfoSheetPhase?> {
        Binding(
            get: { isFrontmost && isInfoSheetSurface ? store.infoSheetPhase : nil },
            set: {
                if $0 == nil {
                    store.send(.inspector(.infoDismissed))
                }
            }
        )
    }
}

/// The sheets and alerts only the list raises: sort, new folder, new file, bulk delete, and the
/// offline removal and kept file share prompts.
struct BrowseListSheets: ViewModifier {
    @Bindable var store: StoreOf<BrowseFeature>
    @Binding var isSortSheetPresented: Bool
    @Binding var isReadOnlyInfoPresented: Bool

    func body(content: Content) -> some View {
        content
            .dsAlert(isPresented: .shown(
                store.isConfirmingBulkDelete && BrowseDeleteCopy.isReady(store.deleteImpactCheck)
            )) { bulkDeleteAlert }
            .dsSheet(isPresented: $isSortSheetPresented) { sortSheet }
            .dsAlert(isPresented: $isReadOnlyInfoPresented) { readOnlyAlert }
            .dsSheet(isPresented: cancelling(store.isNewFolderSheetPresented, .newItem(.newFolderCancelled))) {
                newFolderSheet
            }
            .dsSheet(isPresented: cancelling(store.isNewFileSheetPresented, .newItem(.newFileCancelled))) {
                newFileSheet
            }
            .offlineRemovalAlert(
                store.previewItem == nil ? store.offlineRemoval : nil,
                onConfirm: { store.send(.offline(.offlineRemovalConfirmed), animation: DSMotion.listDiff) },
                onCancel: { store.send(.offline(.offlineRemovalCancelled)) }
            )
        #if os(iOS)
            .keptFilesShareSheet(store.keptShare) { store.send(.keptShareDismissed) }
        #endif
    }

    private var bulkDeleteAlert: DSAlertSheet {
        BrowseDeleteCopy.alert(
            title: BrowseDeleteCopy.bulkTitle(selected: store.bulkDeleteItems, check: store.deleteImpactCheck),
            check: store.deleteImpactCheck,
            onConfirm: { store.send(.bulkDeleteConfirmed(permanent: false)) },
            onDeletePermanently: { store.send(.bulkDeleteConfirmed(permanent: true)) },
            onDismiss: { store.send(.delete(.deleteCancelled)) }
        )
    }

    private var readOnlyAlert: DSAlertSheet {
        DSAlertSheet(
            icon: .lock,
            title: L10n.EmptyGuide.readOnlyTitle,
            message: L10n.EmptyGuide.readOnlyLocked + " " + L10n.EmptyGuide.listFailedNoAccessBody,
            confirmTitle: L10n.Common.done,
            dismissTitle: nil,
            isDismissedByTappingOutside: true,
            onConfirm: { isReadOnlyInfoPresented = false },
            onDismiss: { isReadOnlyInfoPresented = false }
        )
    }

    private var sortSheet: some View {
        SortSheet(
            options: SortOption.allCases,
            sortOption: store.sortOption,
            sortDirection: store.sortDirection,
            onSelectOption: { store.send(.sortOptionChanged($0), animation: DSMotion.listChange) },
            onSelectDirection: { store.send(.sortDirectionChanged($0), animation: DSMotion.listChange) },
            onDismiss: { isSortSheetPresented = false }
        )
    }

    private var newFolderSheet: some View {
        NameInputSheet(
            icon: IconKit.newFolder,
            title: L10n.Browse.actionNewFolder,
            label: L10n.Browse.newFolderPlaceholder,
            confirmTitle: L10n.Browse.newFolderConfirm,
            isBusy: store.isPerformingFileAction,
            serverError: store.fileActionErrorMessage,
            additionalRule: { [items = store.items] name in
                FileNameValidation.takenMessage(name, in: items)
            },
            onConfirm: { store.send(.newFolderConfirmed($0)) },
            onCancel: { store.send(.newItem(.newFolderCancelled)) }
        )
    }

    private var newFileSheet: some View {
        NameInputSheet(
            icon: IconKit.newFile,
            title: L10n.Browse.actionNewFile,
            label: L10n.Browse.newFileLabel,
            placeholder: L10n.Browse.newFilePlaceholder,
            confirmTitle: L10n.Browse.newFolderConfirm,
            isBusy: store.isPerformingFileAction,
            serverError: store.fileActionErrorMessage,
            additionalRule: { [extensions = store.newItem.newFileServerExtensions, items = store.items] name in
                EditableTextFiles.isEditable(name: name, serverExtensions: extensions)
                    ? FileNameValidation.takenMessage(name, in: items)
                    : L10n.Browse.newFileTypeHint
            },
            hint: L10n.Browse.newFileTypeHint,
            shouldCapitalizeWords: false,
            onConfirm: { store.send(.newFileConfirmed($0)) },
            onCancel: { store.send(.newItem(.newFileCancelled)) }
        )
    }

    private func cancelling(_ isPresented: Bool, _ action: BrowseFeature.Action) -> Binding<Bool> {
        Binding(
            get: { isPresented },
            set: {
                if !$0 {
                    store.send(action)
                }
            }
        )
    }
}
