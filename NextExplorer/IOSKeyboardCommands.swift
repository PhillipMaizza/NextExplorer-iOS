#if os(iOS)
    import AppFeature
    import AppStorageKeys
    import ComposableArchitecture
    import DesignSystem
    import FilesFeature
    import FilesSettings
    import FilesSupport
    import Localization
    import SwiftUI
    import UIKit

    /// The menu bar and keyboard shortcuts on an iPad (or an iPhone with a keyboard): new items,
    /// the selection's edit commands, search, refresh and moving between folders and tabs. Undo
    /// comes from the system's own Edit menu, which the visible Browse screen feeds.
    struct IOSKeyboardCommands: Commands {
        let store: StoreOf<AppFeature>

        @AppStorage(AppStorageKeys.keepClipboardAfterCopy) private var shouldKeepClipboardAfterCopy = false
        /// Read by `body`, so every menu title is rebuilt in a newly chosen language.
        @AppStorage(AppStorageKeys.appLanguage) private var appLanguage = ""
        @FocusedValue(\.browseCreateAvailability) private var createAvailability
        @FocusedValue(\.padItemActions) private var itemActions
        @FocusedValue(\.toggleSidebar) private var toggleSidebar
        @FocusedValue(\.printPreview) private var printPreview
        @FocusedValue(\.previewZoom) private var previewZoom
        @FocusedValue(\.textFinder) private var textFinder

        private static var sections: [AppMenu.Section] {
            AppMenu.sections(includingOffline: true)
        }

        var body: some Commands {
            CommandGroup(replacing: .newItem) {
                Button(L10n.Menu.newFolder) { send(.newFolderRequested) }
                    .keyboardShortcut(BrowseShortcut.newFolder)
                    .disabled(createAvailability?.canCreateFolder == false)
                    // Reading the language here rebuilds every menu in a newly chosen one.
                    .id(appLanguage)
                Button(L10n.Menu.newFile) { send(.newFileRequested) }
                    .keyboardShortcut(BrowseShortcut.newFile)
                    .disabled(createAvailability?.canCreateFile == false)
                Divider()
                itemButton(L10n.Browse.open, itemActions?.open)
                    .keyboardShortcut("o")
                itemButton(L10n.Menu.getInfo, itemActions?.getInfo)
                    .keyboardShortcut("i")
                itemButton(L10n.Browse.actionRename, itemActions?.rename)
                    .keyboardShortcut(.return)
                itemButton(L10n.Browse.actionDuplicate, itemActions?.duplicate)
                    .keyboardShortcut("d")
            }
            CommandGroup(replacing: .appSettings) {
                Button(L10n.Tab.settings) { send(.tabSelected(.settings)) }
                    .keyboardShortcut(",")
            }
            CommandGroup(replacing: .printItem) {
                Button(L10n.OpenWith.print) { printPreview?() }
                    .keyboardShortcut("p")
                    .disabled(printPreview == nil)
            }
            CommandGroup(replacing: .pasteboard) {
                Button(L10n.Browse.actionCut) {
                    perform(.cut, textAction: #selector(UIResponderStandardEditActions.cut))
                }
                .keyboardShortcut("x")
                Button(L10n.Browse.actionCopy) {
                    perform(.copy, textAction: #selector(UIResponderStandardEditActions.copy))
                }
                .keyboardShortcut("c")
                Button(L10n.Browse.actionPaste) {
                    perform(
                        .paste(keepItemsAfterCopy: shouldKeepClipboardAfterCopy),
                        textAction: #selector(UIResponderStandardEditActions.paste)
                    )
                }
                .keyboardShortcut(BrowseShortcut.paste)
                Button(L10n.Common.delete) {
                    perform(.delete, textAction: #selector(UIResponderStandardEditActions.delete))
                }
                .keyboardShortcut(.delete)
                Button(L10n.Menu.selectAll) {
                    perform(.selectAll, textAction: #selector(UIResponderStandardEditActions.selectAll))
                }
                .keyboardShortcut("a")
            }
            CommandGroup(after: .pasteboard) {
                itemButton(L10n.Menu.copyPath, itemActions?.copyPath)
                    .keyboardShortcut("c", modifiers: [.command, .option])
                Divider()
                Button(L10n.Common.search) {
                    if let textFinder {
                        textFinder()
                    } else {
                        SearchFocusRequest.post()
                    }
                }
                .keyboardShortcut("f")
            }
            CommandGroup(before: .sidebar) {
                Button(L10n.Menu.refresh) { send(.refreshMenuButtonTapped) }
                    .keyboardShortcut("r")
                Divider()
                Toggle(L10n.Settings.toggleShowHiddenFiles, isOn: shouldShowHiddenFiles)
                    .keyboardShortcut(".", modifiers: [.command, .shift])
                Divider()
                Button(L10n.Menu.zoomIn) { previewZoom?.zoomIn() }
                    .keyboardShortcut("+")
                    .disabled(previewZoom == nil)
                Button(L10n.Menu.zoomOut) { previewZoom?.zoomOut() }
                    .keyboardShortcut("-")
                    .disabled(previewZoom == nil)
                Button(L10n.Menu.zoomToFit) { previewZoom?.zoomToFit() }
                    .keyboardShortcut("0")
                    .disabled(previewZoom == nil)
                Divider()
            }
            CommandGroup(replacing: .sidebar) {
                Button(L10n.Menu.toggleSidebar) { toggleSidebar?() }
                    .keyboardShortcut("s", modifiers: [.command, .control])
                    .disabled(toggleSidebar == nil)
            }
            CommandMenu(L10n.Menu.go) {
                Button(L10n.Common.back) { send(.backRequested) }
                    .keyboardShortcut("[", modifiers: .command, localization: .withoutMirroring)
                Button(L10n.Menu.forward) { send(.forwardRequested) }
                    .keyboardShortcut("]", modifiers: .command, localization: .withoutMirroring)
                Button(L10n.Menu.enclosingFolder) { send(.enclosingFolderRequested) }
                    .keyboardShortcut(.upArrow)
                Button(L10n.Menu.goToFolder) { send(.goToFolderPrompted) }
                    .keyboardShortcut("g", modifiers: [.command, .shift])
                    .disabled(toggleSidebar == nil)
                Divider()
                ForEach(Self.sections, id: \.tab) { section in
                    Button(section.title) { send(.tabSelected(section.tab)) }
                        .keyboardShortcut(section.key)
                }
            }
        }

        /// A text field being edited takes the command first, as its own Edit menu would; with
        /// none, it acts on the visible folder's selection.
        private func perform(_ command: BrowseTabFeature.FolderCommand, textAction: Selector) {
            guard !UIApplication.shared.sendAction(textAction, to: nil, from: nil, for: nil) else { return }
            send(.folderCommandRequested(command))
        }

        private func itemButton(_ title: String, _ action: (() -> Void)?) -> some View {
            Button(title) { action?() }
                .disabled(action == nil)
        }

        private var shouldShowHiddenFiles: Binding<Bool> {
            Binding(
                get: { store.showsHiddenFiles },
                set: { send(.settings(.preferences(.showHiddenFilesToggled($0)))) }
            )
        }

        private func send(_ action: MainTabFeature.Action) {
            AppMenu.send(action, to: store)
        }
    }
#endif
