import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesPreview
import FilesSupport
import FilesTransfers
import Localization
import SwiftUI

enum MacMenuShortcut {
    static let rename = "\u{21B5}"
    static let duplicate = "\u{2318}D"
    static let delete = "\u{2318}\u{232B}"
}

struct InspectorMoreMenu: View {
    let store: StoreOf<BrowseFeature>
    let item: FileItem
    let onOpenWithFailed: @MainActor @Sendable (String) -> Void

    @Environment(\.dismiss) private var dismiss

    private var rows: InspectorMoreRows {
        store.state.inspectorMoreRows(for: item)
    }

    var body: some View {
        let rows = rows
        if rows.isListed {
            listedItemActions(rows)
        } else {
            downloadAction(rows)
            if rows.actions.canCopy {
                ActionMenuButton(L10n.Browse.actionCopyTo, icon: MenuIcon.copyTo.image) {
                    store.send(.copyToButtonTapped(item))
                }
            }
        }
    }

    @ViewBuilder
    private func downloadAction(_ rows: InspectorMoreRows) -> some View {
        if rows.showsDownload {
            ActionMenuButton(SaveActionStyle.title, icon: MenuIcon.download.image) {
                store.send(.downloadButtonTapped(item))
            }
        }
    }

    @ViewBuilder
    private func listedItemActions(_ rows: InspectorMoreRows) -> some View {
        macOpenActions(rows)
        downloadAction(rows)
        if rows.showsKeepOffline {
            ActionMenuButton(L10n.Browse.actionKeepOffline, icon: MenuIcon.keepOffline.image) {
                store.send(.offlineToggleButtonTapped(item))
            }
        }
        if rows.actions.hasOrganizeActions {
            ActionMenuDivider()
            organizeActions(rows.actions)
        }
        if rows.showsRemoveFromOffline || rows.actions.canDelete {
            ActionMenuDivider()
        }
        if rows.showsRemoveFromOffline {
            ActionMenuButton(
                L10n.Browse.actionRemoveFromOffline,
                icon: MenuIcon.keepOffline.image,
                isDestructive: true
            ) {
                store.send(.offlineToggleButtonTapped(item))
            }
        }
        if rows.actions.canDelete {
            DeleteMenuButton(isTrashAvailable: store.isTrashAvailable) {
                store.send(.deleteButtonTapped(item))
            }
        }
    }

    @ViewBuilder
    private func macOpenActions(_ rows: InspectorMoreRows) -> some View {
        #if os(macOS)
            if rows.showsOpenWith {
                MacInspectorOpenWithRow(item: item, serverURL: store.serverURL, onFailure: onOpenWithFailed)
            }
            if rows.showsKeptCopy {
                MacLocalFilePanelRows(perform: MacLocalFileAction.performer(resolving: store.state.keptCopy(of: item)))
            }
            BrowseVersionsMenu(store: store, item: item, label: {
                ActionMenuRow(L10n.Browse.actionVersions, icon: MenuIcon.versions.image, accessory: .submenu)
            }, onPick: { dismiss() })
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
        #endif
    }

    @ViewBuilder
    private func organizeActions(_ actions: FileItemActions) -> some View {
        if actions.canRename {
            ActionMenuButton(
                L10n.Browse.actionRename,
                icon: MenuIcon.rename.image,
                accessory: .shortcut(MacMenuShortcut.rename)
            ) {
                store.send(.renameButtonTapped(item))
            }
        }
        if actions.canDuplicate {
            ActionMenuButton(
                L10n.Browse.actionDuplicate,
                icon: MenuIcon.duplicate.image,
                accessory: .shortcut(MacMenuShortcut.duplicate)
            ) {
                store.send(.tableSelectionChanged([item.id]))
                store.send(.duplicateSelectionButtonTapped, animation: DSMotion.listDiff)
            }
        }
        if actions.canMove {
            ActionMenuButton(L10n.Browse.actionMoveTo, icon: MenuIcon.move.image) {
                store.send(.moveButtonTapped(item))
            }
        }
        if actions.canCopy {
            ActionMenuButton(L10n.Browse.actionCopyTo, icon: MenuIcon.copyTo.image) {
                store.send(.copyToButtonTapped(item))
            }
        }
        archiveActions(actions)
    }

    @ViewBuilder
    private func archiveActions(_ actions: FileItemActions) -> some View {
        if actions.canExtract {
            ActionMenuButton(L10n.Browse.actionExtract, icon: MenuIcon.extract.image) {
                store.send(.extractButtonTapped(item))
            }
            ActionMenuButton(L10n.Browse.actionExtractHere, icon: MenuIcon.extract.image) {
                store.send(.extractHereButtonTapped(item))
            }
        }
        if let version = actions.extractNeedsServer {
            ActionMenuButton(
                L10n.Browse.actionExtract,
                subtitle: L10n.Settings.serverNeedsVersion(version),
                icon: MenuIcon.extract.image
            ) {}
                .disabled(true)
        }
        if actions.canCompress {
            ActionMenuButton(L10n.Browse.actionCompress, icon: MenuIcon.compress.image) {
                store.send(.compressButtonTapped(item))
            }
        }
    }
}

struct InspectorMoreRows: Equatable {
    struct Shown: OptionSet, Equatable {
        let rawValue: Int

        static let listed = Shown(rawValue: 1 << 0)
        static let openWith = Shown(rawValue: 1 << 1)
        static let keptCopy = Shown(rawValue: 1 << 2)
        static let download = Shown(rawValue: 1 << 3)
        static let keepOffline = Shown(rawValue: 1 << 4)
        static let removeFromOffline = Shown(rawValue: 1 << 5)
    }

    var actions = FileItemActions()
    var shown: Shown = []

    var isListed: Bool {
        shown.contains(.listed)
    }

    var showsOpenWith: Bool {
        shown.contains(.openWith)
    }

    var showsKeptCopy: Bool {
        shown.contains(.keptCopy)
    }

    var showsDownload: Bool {
        shown.contains(.download)
    }

    var showsKeepOffline: Bool {
        shown.contains(.keepOffline)
    }

    var showsRemoveFromOffline: Bool {
        shown.contains(.removeFromOffline)
    }

    var isEmpty: Bool {
        let listedRows = !shown.isDisjoint(with: [.openWith, .keptCopy, .keepOffline, .removeFromOffline])
            || actions.hasOrganizeActions || actions.canDelete
        return !showsDownload && !(isListed ? listedRows : actions.canCopy)
    }
}

extension BrowseFeature.State {
    func inspectorMoreRows(for item: FileItem) -> InspectorMoreRows {
        let actions = actions(for: item)
        let isListed = items[id: item.id] != nil
        let isOffline = offlineItemIDs.contains(item.id)
        let showsKeptCopy = isListed && shouldShowDeviceContent && isOffline && !item.isDirectory
        var shown: InspectorMoreRows.Shown = []
        if isListed {
            shown.insert(.listed)
        }
        if isListed, !item.isDirectory, actions.canExport {
            shown.insert(.openWith)
        }
        if showsKeptCopy {
            shown.insert(.keptCopy)
        }
        if !showsKeptCopy, actions.canDownload, !shouldShowDeviceContent {
            shown.insert(.download)
        }
        if isListed, actions.canKeepOffline, !isOffline {
            shown.insert(.keepOffline)
        }
        if isListed, isOffline {
            shown.insert(.removeFromOffline)
        }
        return InspectorMoreRows(actions: actions, shown: shown)
    }
}

#if os(macOS)
    private struct MacInspectorOpenWithRow: View {
        @State private var store: StoreOf<OpenWithFeature>
        @Environment(\.dismiss) private var dismiss

        init(item: FileItem, serverURL: URL, onFailure: @escaping @MainActor @Sendable (String) -> Void) {
            _store = State(initialValue: OpenWithFeature.store(
                source: .remote(item, serverURL: serverURL),
                onFailure: onFailure
            ))
        }

        var body: some View {
            let apps = store.apps?.all ?? []
            Menu {
                ForEach(apps) { app in
                    Button { open(with: app) } label: {
                        Label { Text(app.name) } icon: { app.icon }
                    }
                }
            } label: {
                ActionMenuRow(L10n.OpenWith.openWith, icon: MenuIcon.openWith.image, accessory: .submenu)
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .disabled(apps.isEmpty)
        }

        private func open(with app: MacOpenWithApp) {
            dismiss()
            store.send(.openButtonTapped(app))
        }
    }
#endif

struct DeleteMenuButton: View {
    let isTrashAvailable: Bool
    let action: () -> Void

    var body: some View {
        ActionMenuButton(
            isTrashAvailable ? L10n.Trash.moveToTrash : L10n.Browse.actionDelete,
            icon: MenuIcon.delete.image,
            accessory: .shortcut(MacMenuShortcut.delete),
            isDestructive: true,
            action: action
        )
    }
}

#Preview("Delete item") {
    ActionMenuPanel {
        DeleteMenuButton(isTrashAvailable: true) {}
        DeleteMenuButton(isTrashAvailable: false) {}
    }
}

#Preview("More menu") {
    let item = FileItem(
        name: "portrait.dng",
        path: SampleName.photos,
        dateModified: .distantPast,
        size: 1,
        kind: "dng"
    )
    var state = BrowseFeature.State(
        serverURL: URL(fileURLWithPath: "/"),
        directoryPath: SampleName.photos,
        title: SampleName.photos
    )
    state.items = [item]
    state.access = FileAccess(
        canRead: true,
        canWrite: true,
        canUpload: true,
        canDelete: true,
        canShare: true,
        canDownload: true
    )
    state.isTrashAvailable = true
    return ActionMenuPanel {
        InspectorMoreMenu(store: Store(initialState: state) { BrowseFeature() }, item: item) { _ in }
    }
    .background(Color.regularCard)
}
