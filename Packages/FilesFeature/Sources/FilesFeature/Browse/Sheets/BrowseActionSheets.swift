import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Localization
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
    @AppStorage(AppStorageKeys.showFilenameExtensions) private var shouldShowFilenameExtensions = true
    @Environment(\.isRegularLayout) private var isRegularLayout
    #if os(iOS)
        @State private var versions = VersionsModel()
    #endif

    private var isFrontmost: Bool {
        (store.previewItem != nil) == isInPreview
    }

    func body(content: Content) -> some View {
        content
            .sheet(item: destinationPickerBinding, onDismiss: { isDestinationPickerOnScreen = false }) {
                destinationPicker($0)
            }
            .dsAlert(isPresented: deleteBinding) { deleteSheet }
            .dsAlert(isPresented: keptBinding) { keptSheet }
            .dsSheet(item: renameBinding) { renameSheet($0) }
            .dsSheet(item: shareBinding) { shareSheet($0) }
            .dsAlert(isPresented: transferConflictBinding) { transferConflictAlert }
        #if os(iOS)
            .dsSheet(item: infoBinding) { BrowseInfoSheetContent(store: store, phase: $0, versions: versions) }
            .navigationDestination(item: versionsBinding) { versionsPage($0) }
            .dsSheet(isPresented: bulkDownloadSheetBinding) { bulkDownloadSheet }
            .dsSheet(isPresented: archivePasswordSheetBinding) { archivePasswordSheet }
            .sheet(isPresented: archivePasswordBinding) { archivePasswordAlert }
        #else
            .sheet(isPresented: archivePasswordBinding) { archivePasswordAlert }
            .dsAlert(isPresented: bulkDownloadBinding) { bulkDownloadAlert }
        #endif
    }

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
            store.send(.transferConflictResolved(choice), animation: choice == nil ? nil : DSMotion.listDiff)
        }
    }

    @ViewBuilder
    private var archivePasswordAlert: some View {
        if let prompt = store.archivePasswordPrompt {
            ArchivePasswordAlert(store: store, prompt: prompt)
        }
    }

    #if os(iOS)
        private func versionsPage(_ item: FileItem) -> some View {
            VersionsPage(
                item: item,
                serverURL: store.serverURL,
                account: store.cacheScope,
                model: versions,
                onFilesChanged: { store.send(.refreshButtonTapped) }
            )
        }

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
                ArchivePasswordSheet(store: store, prompt: prompt)
            }
        }
    #else
        private var bulkDownloadAlert: DSAlertSheet {
            DSAlertSheet(
                icon: .download,
                title: L10n.Browse.downloadAsTitle(store.bulkDownloadChoice?.count ?? 0),
                confirmTitle: L10n.Browse.downloadOneArchive,
                dismissTitle: L10n.Common.cancel,
                neutralTitle: L10n.Browse.downloadSeparateFiles,
                onConfirm: { store.send(.bulkDownloadChoiceMade(.oneArchive)) },
                onNeutral: { store.send(.bulkDownloadChoiceMade(.separateFiles)) },
                onDismiss: { store.send(.bulkDownloadChoiceMade(nil)) }
            )
        }
    #endif

    #if os(iOS)
        private var versionsBinding: Binding<FileItem?> {
            Binding(
                get: { isInPreview ? nil : store.versionsItem },
                set: { item in
                    if item == nil, store.versionsItem != nil {
                        store.send(.versionsClosed)
                    }
                }
            )
        }
    #endif

    private var bulkDownloadSheetBinding: Binding<Bool> {
        Binding(
            get: { store.bulkDownloadChoice != nil && isFrontmost },
            set: { isPresented in
                if !isPresented, store.bulkDownloadChoice != nil {
                    store.send(.bulkDownloadChoiceMade(nil))
                }
            }
        )
    }

    private var bulkDownloadBinding: Binding<Bool> {
        Binding(get: { store.bulkDownloadChoice != nil && isFrontmost }, set: { _ in })
    }

    private var archivePasswordSheetBinding: Binding<Bool> {
        Binding(
            get: { store.archivePasswordPrompt != nil && isFrontmost && !isRegularLayout },
            set: { isPresented in
                if !isPresented, store.archivePasswordPrompt != nil {
                    store.send(.archivePasswordCancelled)
                }
            }
        )
    }

    private var archivePasswordBinding: Binding<Bool> {
        Binding(get: { store.archivePasswordPrompt != nil && isFrontmost && showsPasswordAlert }, set: { _ in })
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
        let scoped = $store.scope(state: \.destinationPicker, action: \.destinationPicker)
        return Binding(
            get: { isFrontmost ? scoped.wrappedValue : nil },
            set: { scoped.wrappedValue = $0 }
        )
    }

    /// No op setter: the sheet is dismiss disabled and only closes through one of
    /// `DSAlertSheet`'s own buttons, which drive the reducer directly.
    private var deleteBinding: Binding<Bool> {
        Binding(
            get: {
                store.deleteConfirmationItem != nil && isFrontmost && BrowseDeleteCopy.isReady(store.deleteImpactCheck)
            },
            set: { _ in }
        )
    }

    private var deleteSheet: DSAlertSheet {
        // A single item preview dismisses the cover and defers the delete so the row animates out
        // on the list. The gallery (and the list) delete in place. Either way
        // `deleteConfirmationItem` clears synchronously, so no binding flicker.
        let fromPreview = isInPreview && !store.isPreviewInGallery
        return BrowseDeleteCopy.alert(
            title: BrowseDeleteCopy.title(store),
            check: store.deleteImpactCheck,
            onConfirm: { store.send(fromPreview ? .deleteConfirmedFromPreview : .deleteConfirmed) },
            onDeletePermanently: { store.send(.deletePermanentlyConfirmed(fromPreview: fromPreview)) },
            onDismiss: { store.send(.deleteCancelled) }
        )
    }

    /// Up once a delete left items the trash refused; only the surface on screen shows it.
    private var keptBinding: Binding<Bool> {
        Binding(get: { !store.keptDeletes.isEmpty && isFrontmost }, set: { _ in })
    }

    private var keptSheet: DSAlertSheet {
        BrowseDeleteCopy.keptAlert(
            store.keptDeletes,
            onDeletePermanently: { store.send(.keptDeletePermanentlyConfirmed) },
            onDismiss: { store.send(.keptDeleteDismissed) }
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
        let hidden = hiddenFileExtension(
            item.name,
            isDirectory: item.isDirectory,
            showExtension: shouldShowFilenameExtensions
        )
        return NameInputSheet(
            icon: IconKit.rename,
            title: L10n.Browse.renameTitle,
            placeholder: L10n.Browse.renameNamePlaceholder,
            confirmTitle: L10n.Common.save,
            initialName: displayFileName(
                item.name,
                isDirectory: item.isDirectory,
                showExtension: shouldShowFilenameExtensions
            ),
            isBusy: store.isPerformingFileAction,
            additionalRule: { [items = store.items] name in
                FileNameValidation.takenMessage(name + hidden, in: items, except: item.id)
            },
            onConfirm: { store.send(.renameConfirmed($0 + hidden)) },
            onCancel: { store.send(.renameCancelled) }
        )
    }

    private var shareBinding: Binding<FileItem?> {
        Binding(get: { isFrontmost ? shareTarget : nil }, set: { shareTarget = $0 })
    }

    private func shareSheet(_ item: FileItem) -> some View {
        BrowseShareLinkSheet(store: store, item: item) {
            store.send(isInPreview ? .goToSharedTabFromPreview : .delegate(.goToSharedTab))
        }
    }

    /// The button closures own dismissal (they clear `transferConflict`); the no op setter
    /// keeps a SwiftUI initiated dismiss from firing a second resolve into a torn down sheet.
    /// Waits for the folder picker to finish closing: a card can't present while the sheet under
    /// it is still on its way out, and would be dropped.
    private var transferConflictBinding: Binding<Bool> {
        Binding(
            get: { store.transferConflict != nil && !isDestinationPickerOnScreen && isFrontmost },
            set: { _ in }
        )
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
            get: { isFrontmost && isInfoSheetSurface ? BrowseInfoSheetPhase(store: store) : nil },
            set: {
                if $0 == nil {
                    store.send(.infoDismissed)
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

    func body(content: Content) -> some View {
        content
            .dsAlert(isPresented: Binding(
                get: { store.bulkDeletePhase.isConfirming && BrowseDeleteCopy.isReady(store.deleteImpactCheck) },
                set: { _ in }
            )) { bulkDeleteAlert }
            .dsSheet(isPresented: $isSortSheetPresented) { sortSheet }
            .dsSheet(isPresented: newFolderBinding) { newFolderSheet }
            .dsSheet(isPresented: newFileBinding) { newFileSheet }
            .offlineRemovalAlert(
                store.previewItem == nil ? store.offlineRemoval : nil,
                onConfirm: { store.send(.offlineRemovalConfirmed, animation: DSMotion.listDiff) },
                onCancel: { store.send(.offlineRemovalCancelled) }
            )
        #if os(iOS)
            .keptFilesShareSheet(store.keptShare) { store.send(.keptShareDismissed) }
        #endif
    }

    private var bulkDeleteAlert: DSAlertSheet {
        BrowseDeleteCopy.alert(
            title: BrowseDeleteCopy.bulkTitle(store),
            check: store.deleteImpactCheck,
            onConfirm: { store.send(.bulkDeleteConfirmed) },
            onDeletePermanently: { store.send(.bulkDeletePermanentlyConfirmed) },
            onDismiss: { store.send(.bulkDeleteCancelled) }
        )
    }

    private var sortSheet: some View {
        SortSheet(
            options: BrowseFeature.SortOption.allCases,
            directions: BrowseFeature.SortDirection.allCases,
            sortOption: store.sortOption,
            sortDirection: store.sortDirection,
            optionIcon: { $0.icon },
            optionTitle: { $0.title },
            directionIcon: { $0.icon },
            directionTitle: { $0.title },
            onSelectOption: { store.send(.sortOptionChanged($0), animation: DSMotion.listChange) },
            onSelectDirection: { store.send(.sortDirectionChanged($0), animation: DSMotion.listChange) },
            onDismiss: { isSortSheetPresented = false }
        )
    }

    private var newFolderSheet: some View {
        NameInputSheet(
            icon: IconKit.folder,
            title: L10n.Browse.newFolderTitle,
            placeholder: L10n.Browse.newFolderPlaceholder,
            confirmTitle: L10n.Browse.newFolderConfirm,
            isBusy: store.isPerformingFileAction,
            additionalRule: { [items = store.items] name in
                FileNameValidation.takenMessage(name, in: items)
            },
            onConfirm: { store.send(.newFolderConfirmed($0)) },
            onCancel: { store.send(.newFolderCancelled) }
        )
    }

    private var newFileSheet: some View {
        NameInputSheet(
            icon: IconKit.newFile,
            title: L10n.Browse.newFileTitle,
            placeholder: L10n.Browse.newFilePlaceholder,
            confirmTitle: L10n.Browse.newFolderConfirm,
            isBusy: store.isPerformingFileAction,
            additionalRule: { [extensions = store.newFileServerExtensions, items = store.items] name in
                EditableTextFiles.isEditable(name: name, serverExtensions: extensions)
                    ? FileNameValidation.takenMessage(name, in: items)
                    : L10n.Browse.newFileTypeHint
            },
            hint: L10n.Browse.newFileTypeHint,
            shouldCapitalizeWords: false,
            onConfirm: { store.send(.newFileConfirmed($0)) },
            onCancel: { store.send(.newFileCancelled) }
        )
    }

    private var newFileBinding: Binding<Bool> {
        cancelling(store.isNewFileSheetPresented, .newFileCancelled)
    }

    private var newFolderBinding: Binding<Bool> {
        cancelling(store.isNewFolderSheetPresented, .newFolderCancelled)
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
