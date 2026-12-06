import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI
#if os(iOS)
    import GameController
#endif

struct BrowseEmptyFolderActions: View {
    let store: StoreOf<BrowseFeature>
    let title: String
    let shouldKeepClipboard: Bool
    @Binding var isFilesPickerPresented: Bool
    @Binding var isPhotosPickerPresented: Bool
    @Binding var isCameraPresented: Bool
    @Binding var isCameraDeniedAlertPresented: Bool

    #if os(iOS)
        @Environment(\.horizontalSizeClass) private var horizontalSizeClass
        @State private var hasKeyboard = GCKeyboard.coalesced != nil
    #endif

    var body: some View {
        #if os(macOS)
            if let guide = store.rootEmptyGuide {
                Color.clear.macEmptyGuide(guide)
            } else if store.canUploadHere, !store.isSelecting {
                MacBrowseDropZone(
                    canCreateFolder: store.createAvailability.canCreateFolder,
                    onCreateFolder: { store.send(.newFolderTapped) },
                    onUpload: { isFilesPickerPresented = true }
                )
            } else if let guide = store.readOnlyEmptyGuide {
                MacListGuideView(guide: guide)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                actions
            }
        #elseif os(iOS)
            if let guide = store.rootEmptyGuide ?? store.readOnlyEmptyGuide {
                ListGuideView(guide: guide)
            } else if !isCompact, hasAnyAction {
                regularGuide
            } else {
                actions
            }
        #endif
    }

    #if os(iOS)
        private var regularGuide: some View {
            EmptyGuide(title: L10n.EmptyState.folderEmpty) {
                EmptyGuideTile(icon: IconKit.folderFill)
            } detail: {
                if let dropHint {
                    Text(dropHint)
                        .type(.body1(.regular), style: .secondary)
                }
                DSFlowLayout(horizontalSpacing: .space8, verticalSpacing: .space8) {
                    if store.canUploadHere {
                        uploadMenu { Text(L10n.Uploads.menuTitle) }
                            .menuStyle(.button)
                            .buttonStyle(.macDS(.primary))
                    }
                    ForEach(createActions.filter(\.isEnabled)) { action in
                        Button(action.title, action: action.perform)
                            .buttonStyle(.macDS(.outline))
                    }
                }
                .padding(.top, .space8)
            }
        }
    #endif

    @ViewBuilder
    private var actions: some View {
        if hasAnyAction {
            VStack(spacing: .space4) {
                Text(title)
                    .type(.headline4)
                    .foregroundStyle(Color.primaryDS)
                Text(L10n.EmptyState.folderEmpty)
                    .type(.body3(.regular), style: .secondary)
                Group {
                    if isCompact {
                        compactActions
                    } else {
                        tiles
                    }
                }
                .padding(.top, .space16)
                if let dropHint {
                    Text(dropHint)
                        .type(.caption(.regular), style: .secondary)
                        .padding(.top, .space12)
                }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: maxWidth)
            .padding(.horizontal, .space16)
            #if os(iOS)
                .onReceive(NotificationCenter.default.publisher(for: .GCKeyboardDidConnect)) { _ in
                    hasKeyboard = true
                }
                .onReceive(NotificationCenter.default.publisher(for: .GCKeyboardDidDisconnect)) { _ in
                    hasKeyboard = GCKeyboard.coalesced != nil
                }
            #endif
        } else {
            EmptyStateView(icon: IconKit.folder, message: L10n.EmptyState.folderEmpty)
        }
    }

    private var showsPaste: Bool {
        store.createAvailability.canCreateFolder
    }

    private var hasAnyAction: Bool {
        !store
            .isSelecting &&
            (store.canUploadHere || store.createAvailability.canCreateFolder || store.createAvailability.canCreateFile)
    }

    private var isCompact: Bool {
        #if os(iOS)
            horizontalSizeClass == .compact
        #else
            false
        #endif
    }

    private var showsShortcuts: Bool {
        #if os(iOS)
            hasKeyboard
        #else
            true
        #endif
    }

    private var maxWidth: CGFloat {
        #if os(iOS)
            isCompact ? EmptyFolderMetrics.compactMaxWidth : EmptyFolderMetrics.padMaxWidth
        #else
            EmptyFolderMetrics.macMaxWidth
        #endif
    }

    private var columnCount: Int {
        #if os(iOS)
            EmptyFolderMetrics.padColumns
        #else
            EmptyFolderMetrics.macColumns
        #endif
    }

    private var dropHint: String? {
        guard store.canUploadHere else { return nil }
        #if os(iOS)
            return isCompact ? nil : L10n.EmptyState.dropHintFiles
        #else
            return L10n.EmptyState.dropHintFinder
        #endif
    }

    private var pasteTitle: String {
        BrowsePasteMenu.actionTitle(store)
    }

    private func paste() {
        store.send(.pasteTapped(keepItemsAfterCopy: shouldKeepClipboard), animation: DSMotion.listDiff)
    }

    private func uploadMenu(@ViewBuilder label: @escaping () -> some View) -> some View {
        UploadSourceMenu(
            label: label,
            isFilesPickerPresented: $isFilesPickerPresented,
            isPhotosPickerPresented: $isPhotosPickerPresented,
            isCameraPresented: $isCameraPresented,
            isCameraDeniedAlertPresented: $isCameraDeniedAlertPresented
        )
        .accessibilityLabelWithTooltip(L10n.Uploads.menuTitle)
    }

    private var tiles: some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: .space8), count: columnCount),
            spacing: .space8
        ) {
            if store.canUploadHere {
                uploadMenu {
                    EmptyFolderTile(title: L10n.Uploads.menuTitle, icon: IconKit.upload, shortcut: nil)
                }
            }
            ForEach(createActions) { action in
                Button(action: action.perform) {
                    EmptyFolderTile(
                        title: action.title,
                        icon: action.icon,
                        shortcut: showsShortcuts ? action.shortcut.glyphs : nil
                    )
                }
                .buttonStyle(DSPressableButtonStyle())
                .disabled(!action.isEnabled)
            }
        }
    }

    private var compactActions: some View {
        VStack(spacing: .space12) {
            if store.canUploadHere {
                uploadMenu { EmptyFolderUploadLabel() }
            }
            DSFlowLayout(horizontalSpacing: .space8, verticalSpacing: .space8, isRowCentered: true) {
                ForEach(createActions) { action in
                    Button(action: action.perform) {
                        EmptyFolderPill(title: action.title, icon: action.icon)
                    }
                    .buttonStyle(DSPressableButtonStyle())
                    .disabled(!action.isEnabled)
                }
            }
        }
    }

    private var createActions: [EmptyFolderAction] {
        var actions: [EmptyFolderAction] = []
        if store.createAvailability.canCreateFolder {
            actions.append(EmptyFolderAction(
                title: L10n.Browse.actionNewFolder,
                icon: IconKit.newFolder,
                shortcut: BrowseShortcut.newFolder,
                perform: { store.send(.newFolderTapped) }
            ))
        }
        if store.createAvailability.canCreateFile {
            actions.append(EmptyFolderAction(
                title: L10n.Browse.actionNewFile,
                icon: IconKit.newFile,
                shortcut: BrowseShortcut.newFile,
                perform: { store.send(.newFileTapped) }
            ))
        }
        if showsPaste {
            actions.append(EmptyFolderAction(
                title: pasteTitle,
                icon: IconKit.paste,
                shortcut: BrowseShortcut.paste,
                isEnabled: BrowsePasteMenu.canPaste(store),
                perform: paste
            ))
        }
        return actions
    }
}

@MainActor
private func emptyFolderPreview(
    access: FileAccess = FileAccess(
        canRead: true, canWrite: true, canUpload: true, canDelete: true, canShare: true, canDownload: true
    ),
    clipboard: FileClipboard? = nil
) -> some View {
    let store = Store(initialState: BrowseFeature.State.preview(mutate: {
        $0.access = access
        $0.$clipboard.withLock { $0 = clipboard }
    })) {
        BrowseFeature()
    }
    return BrowseEmptyFolderActions(
        store: store,
        title: SampleName.projects,
        shouldKeepClipboard: false,
        isFilesPickerPresented: .constant(false),
        isPhotosPickerPresented: .constant(false),
        isCameraPresented: .constant(false),
        isCameraDeniedAlertPresented: .constant(false)
    )
}

#Preview("Empty folder: clipboard empty") {
    emptyFolderPreview()
}

#Preview("Empty folder: three items to paste") {
    emptyFolderPreview(clipboard: FileClipboard(
        items: [
            FileItem(name: "a.pdf", path: SampleName.documents, dateModified: Date(), size: 1_024, kind: "pdf"),
            FileItem(name: "b.pdf", path: SampleName.documents, dateModified: Date(), size: 1_024, kind: "pdf"),
            FileItem(name: "c.pdf", path: SampleName.documents, dateModified: Date(), size: 1_024, kind: "pdf"),
        ],
        operation: .copy
    ))
}

#Preview("Empty folder: read only") {
    emptyFolderPreview(access: FileAccess(
        canRead: true, canWrite: false, canUpload: false, canDelete: false, canShare: true, canDownload: true,
        canCreateFolder: false, canCreateFile: false
    ))
}
