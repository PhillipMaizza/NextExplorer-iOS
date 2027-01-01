import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSettings
import FilesSupport
import FilesTransfers
import Localization
import SwiftUI
#if os(iOS)
    import GameController
#endif

struct BrowseEmptyFolderActions: View {
    let store: StoreOf<BrowseFeature>
    let title: String
    let shouldKeepClipboard: Bool
    @Binding var picker: UploadPicker?

    #if os(iOS)
        @Environment(\.screen) private var screen
        @State private var hasKeyboard = GCKeyboard.coalesced != nil
    #endif

    var body: some View {
        #if os(macOS)
            if let guide = store.rootEmptyGuide {
                Color.clear.macEmptyGuide(guide)
            } else if store.canUploadHere, !store.isSelecting {
                MacBrowseDropZone(
                    canCreateFolder: store.createAvailability.canCreateFolder,
                    onCreateFolder: { store.send(.newFolderButtonTapped) },
                    onUpload: { picker = .files }
                )
            } else if let guide = store.readOnlyEmptyGuide {
                MacListGuideView(guide: guide)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                actions
            }
        #elseif os(iOS)
            if isCompact, let guide = store.rootEmptyGuide {
                NoVolumesCard(
                    guide: guide,
                    onOpenShared: { store.send(.delegate(.tab(.goToSharedTab))) },
                    onRefresh: { store.send(.refreshButtonTapped) }
                )
            } else if let guide = store.rootEmptyGuide ?? store.readOnlyEmptyGuide {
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
                EmptyGuideTile(icon: IconKit.folderFill, size: .size112)
            } detail: {
                if let dropHint {
                    Text(dropHint)
                        .type(.body1(.regular), style: .secondary)
                        .frame(maxWidth: EmptyFolderMetrics.dropHintMaxWidth)
                        .multilineTextAlignment(.center)
                }
                DSFlowLayout(horizontalSpacing: .space8, verticalSpacing: .space8, isRowCentered: true) {
                    if store.canUploadHere {
                        uploadMenu { Text(L10n.Uploads.menuTitle) }
                            .menuStyle(.button)
                            .buttonStyle(.ds(.primary))
                    }
                    ForEach(createActions.filter(\.isEnabled)) { action in
                        Button(action.title, action: action.perform)
                            .buttonStyle(.ds(.secondary))
                    }
                }
                .padding(.top, .space8)
            }
        }
    #endif

    @ViewBuilder
    private var actions: some View {
        if hasAnyAction, isCompact {
            compactCard
        } else if hasAnyAction {
            VStack(spacing: .space4) {
                Text(title)
                    .type(.headline4)
                    .foregroundStyle(Color.primaryDS)
                Text(L10n.EmptyState.folderEmpty)
                    .type(.body3(.regular), style: .secondary)
                tiles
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
        store.createAvailability.canCreateFolder && !isCompact
    }

    private var hasAnyAction: Bool {
        !store
            .isSelecting &&
            (store.canUploadHere || store.createAvailability.canCreateFolder || store.createAvailability.canCreateFile)
    }

    private var isCompact: Bool {
        #if os(iOS)
            !screen.isRegular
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
            EmptyFolderMetrics.padMaxWidth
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
            return L10n.EmptyState.dropHintFiles
        #else
            return L10n.EmptyState.dropHintFinder
        #endif
    }

    private var pasteTitle: String {
        store.pasteActionTitle
    }

    private func paste() {
        store.send(.pasteButtonTapped(keepItemsAfterCopy: shouldKeepClipboard), animation: DSMotion.listDiff)
    }

    private func uploadMenu(@ViewBuilder label: @escaping () -> some View) -> some View {
        UploadSourceMenu(
            label: label,
            picker: $picker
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

    private var compactCard: some View {
        EmptyCard(
            icons: EmptyCardIcons(
                leading: [IconKit.film, IconKit.photo],
                highlighted: IconKit.folderFill,
                trailing: [IconKit.document, IconKit.music]
            ),
            title: L10n.EmptyState.folderEmpty,
            message: L10n.EmptyState.folderEmptyBody
        ) {
            VStack(spacing: .space12) {
                if store.canUploadHere {
                    uploadMenu {
                        DSButtonLabel(L10n.Uploads.menuTitle, icon: IconKit.upload)
                    }
                    .menuStyle(.button)
                    .buttonStyle(.ds(.primary, width: .full))
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: .space8) { compactCreateButtons }
                    VStack(spacing: .space8) { compactCreateButtons }
                }
            }
        }
    }

    private var compactCreateButtons: some View {
        ForEach(createActions.filter(\.isEnabled)) { action in
            Button(action: action.perform) {
                DSButtonLabel(action.title, icon: action.icon)
            }
            .buttonStyle(.ds(.secondary, width: .full))
        }
    }

    private var createActions: [EmptyFolderAction] {
        var actions: [EmptyFolderAction] = []
        if store.createAvailability.canCreateFolder {
            actions.append(EmptyFolderAction(
                title: L10n.Browse.actionNewFolder,
                icon: IconKit.newFolder,
                shortcut: BrowseShortcut.newFolder,
                perform: { store.send(.newFolderButtonTapped) }
            ))
        }
        if store.createAvailability.canCreateFile {
            actions.append(EmptyFolderAction(
                title: L10n.Browse.actionNewFile,
                icon: IconKit.newFile,
                shortcut: BrowseShortcut.newFile,
                perform: { store.send(.newFileButtonTapped) }
            ))
        }
        if showsPaste {
            actions.append(EmptyFolderAction(
                title: pasteTitle,
                icon: IconKit.paste,
                shortcut: BrowseShortcut.paste,
                isEnabled: store.canPasteHere,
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
        picker: .constant(nil)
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
