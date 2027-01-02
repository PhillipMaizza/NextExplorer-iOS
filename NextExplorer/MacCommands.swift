import CoreModels
import FilesSettings
import FilesSupport
#if os(macOS)
    import AppFeature
    import AppKit
    import AppStorageKeys
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesFeature
    import Localization
    import SwiftUI

    /// Mac menu bar: section switching, refresh, new folder and find wired into the root store,
    /// a native App Store rating prompt in the app menu, and the support site in place of the
    /// default Help item (the app ships no help book).
    struct NextExplorerCommands: Commands {
        let store: StoreOf<AppFeature>

        @FocusedValue(\.focusSearchField) private var focusSearchField
        @FocusedValue(\.textFinder) private var textFinder
        /// Present while the file table has focus; otherwise the Edit menu edits text as usual.
        @FocusedValue(\.browseKeyboardActions) private var fileActions
        @FocusedValue(\.openInspector) private var openInspector
        @FocusedValue(\.duplicateBrowseSelection) private var duplicateSelection
        @FocusedValue(\.archiveFolderBack) private var archiveFolderBack
        @FocusedValue(\.printPreview) private var printPreview
        /// The visible section's toolbar refresh, so ⌘R spins and toasts like clicking it.
        @FocusedValue(\.refreshVisibleScreen) private var refreshVisibleScreen
        @FocusedValue(\.toggleSidebar) private var toggleSidebar
        @FocusedValue(\.closeInspector) private var closeInspector
        @FocusedValue(\.browseViewOptions) private var viewOptions
        /// Present while an image preview is on screen.
        @FocusedValue(\.previewZoom) private var previewZoom
        @FocusedValue(\.browseCreateAvailability) private var createAvailability
        @Environment(\.openWindow) private var openWindow
        private let responderChain = MacResponderChain.live
        /// Read by `body`, so every menu title is rebuilt in a newly chosen language.
        @AppStorage(AppStorageKeys.appLanguage) private var appLanguage = ""

        private static var sections: [AppMenu.Section] {
            AppMenu.sections(includingOffline: false)
        }

        private var menu: MacMenuState {
            MacMenuState(
                fileActions: fileActions,
                createAvailability: createAvailability,
                hasDuplicateSelection: duplicateSelection != nil,
                hasInspector: openInspector != nil,
                isSheetInFront: responderChain.isSheetInFront()
            )
        }

        var body: some Commands {
            let menu = menu
            CommandGroup(replacing: .sidebar) {
                Button(L10n.Menu.toggleSidebar) { toggleSidebar?() }
                    .keyboardShortcut("s", modifiers: [.command, .control])
                    .disabled(toggleSidebar == nil)
            }
            CommandGroup(replacing: .appInfo) {
                Button(L10n.Menu.about) { openWindow(id: RegularAboutView.windowID) }
                    // Reading the language here rebuilds every menu in a newly chosen one.
                    .id(appLanguage)
            }
            CommandGroup(after: .appInfo) {
                RateAppButton()
            }
            CommandGroup(replacing: .newItem) {
                Button(L10n.Menu.newFolder) { sendUnlessSheet(.newFolderRequested) }
                    .keyboardShortcut(BrowseShortcut.newFolder)
                    .disabled(!menu.isNewFolderEnabled)
                Button(L10n.Menu.newFile) { sendUnlessSheet(.newFileRequested) }
                    .keyboardShortcut(BrowseShortcut.newFile)
                    .disabled(!menu.isNewFileEnabled)
                Divider()
                Button(L10n.Browse.actionDuplicate) {
                    if let duplicate = fileActions?.duplicate {
                        duplicate()
                    } else if !isSheetInFront {
                        duplicateSelection?()
                    }
                }
                .keyboardShortcut("d")
                .disabled(!menu.isDuplicateEnabled)
                Button(L10n.Browse.open) { fileActions?.open?() }
                    .keyboardShortcut("o")
                    .disabled(!menu.isOpenEnabled)
                Button(L10n.Menu.getInfo) {
                    if let fileActions {
                        fileActions.getInfo()
                    } else {
                        openInspector?()
                    }
                }
                .keyboardShortcut("i")
                .disabled(!menu.isGetInfoEnabled)
                Button(L10n.Menu.hideInspector) { closeInspector?() }
                    .keyboardShortcut("i", modifiers: [.command, .control])
                    .disabled(closeInspector == nil)
            }
            CommandGroup(replacing: .printItem) {
                Button(L10n.OpenWith.print) { printPreview?() }
                    .keyboardShortcut("p")
                    .disabled(printPreview == nil)
            }
            CommandGroup(replacing: .undoRedo) {
                Button(L10n.Menu.undo) { perform(fileActions?.undo, fallback: Selector(("undo:"))) }
                    .keyboardShortcut("z")
                    .disabled(!menu.isUndoEnabled)
                Button(L10n.Menu.redo) { perform(fileActions?.redo, fallback: Selector(("redo:"))) }
                    .keyboardShortcut("z", modifiers: [.command, .shift])
                    .disabled(!menu.isRedoEnabled)
            }
            CommandGroup(replacing: .pasteboard) {
                Button(L10n.Browse.actionCut) { perform(fileActions?.cut, fallback: #selector(NSText.cut(_:))) }
                    .keyboardShortcut("x")
                    .disabled(!menu.isCutEnabled)
                Button(L10n.Browse.actionCopy) { perform(fileActions?.copy, fallback: #selector(NSText.copy(_:))) }
                    .keyboardShortcut("c")
                Button(L10n.Browse.actionPaste) {
                    perform(
                        fileActions?.canPaste == true ? fileActions?.paste : nil,
                        fallback: #selector(NSText.paste(_:))
                    )
                }
                .keyboardShortcut(BrowseShortcut.paste)
                .disabled(!menu.isPasteEnabled)
                Button(L10n.Common.delete) { perform(fileActions?.delete, fallback: #selector(NSText.delete(_:))) }
                    .keyboardShortcut(.delete)
                    .disabled(!menu.isDeleteEnabled)
                Button(L10n.Menu.selectAll) { perform(
                    fileActions?.selectAll,
                    fallback: #selector(NSText.selectAll(_:))
                ) }
                .keyboardShortcut("a")
            }
            CommandGroup(after: .pasteboard) {
                Button(L10n.Menu.copyPath) { fileActions?.copyPath() }
                    .keyboardShortcut("c", modifiers: [.command, .option])
                    .disabled(!menu.isCopyPathEnabled)
                Divider()
                Button(L10n.Common.search) {
                    if let textFinder {
                        textFinder()
                    } else {
                        focusSearchField?()
                    }
                }
                .keyboardShortcut("f")
                .disabled(textFinder == nil && focusSearchField == nil)
                Button(L10n.Spotlight.placeholder) { send(.spotlightToggled) }
                    .keyboardShortcut("k")
            }
            CommandGroup(before: .sidebar) {
                sortMenu
                Toggle(L10n.Settings.toggleShowHiddenFiles, isOn: shouldShowHiddenFiles)
                    .keyboardShortcut(".", modifiers: [.command, .shift])
                Divider()
                Button(L10n.Menu.refresh) {
                    if let refreshVisibleScreen {
                        refreshVisibleScreen()
                    } else {
                        send(.refreshMenuButtonTapped)
                    }
                }
                .keyboardShortcut("r")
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
            CommandMenu(L10n.Menu.go) {
                Button(L10n.Common.back) {
                    if let archiveFolderBack {
                        archiveFolderBack()
                    } else {
                        sendUnlessSheet(.backRequested)
                    }
                }
                .keyboardShortcut("[", modifiers: .command, localization: .withoutMirroring)
                Button(L10n.Menu.forward) { sendUnlessSheet(.forwardRequested) }
                    .keyboardShortcut("]", modifiers: .command, localization: .withoutMirroring)
                Button(L10n.Menu.enclosingFolder) { sendUnlessSheet(.enclosingFolderRequested) }
                    .keyboardShortcut(.upArrow)
                Divider()
                Button(L10n.Menu.goToFolder) { sendUnlessSheet(.goToFolderPrompted) }
                    .keyboardShortcut("g", modifiers: [.command, .shift])
                recentFoldersMenu
                Divider()
                ForEach(Self.sections, id: \.tab) { section in
                    Button(section.title) { send(.tabSelected(section.tab)) }
                        .keyboardShortcut(section.key)
                }
            }
            CommandGroup(replacing: .help) {
                SupportButton()
            }
        }

        private var recentFoldersMenu: some View {
            Menu(L10n.Menu.recentFolders) {
                if !store.recentFolders.isEmpty {
                    ForEach(store.recentFolders, id: \.self) { path in
                        Button(PersonalSpace.folderTitle(path)) { send(.goToFolderRequested(path)) }
                    }
                    Divider()
                }
                Button(L10n.Menu.clearRecent) { send(.recentFoldersCleared) }
                    .disabled(store.recentFolders.isEmpty)
            }
        }

        private var sortMenu: some View {
            Menu(L10n.Sort.sheetTitle) {
                Picker(L10n.Sort.sheetTitle, selection: Binding(
                    get: { viewOptions?.sortOption ?? .name },
                    set: { viewOptions?.setSortOption($0) }
                )) {
                    ForEach(SortOption.allCases, id: \.self) { Text($0.menuTitle).tag($0) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
                Picker(L10n.Sort.sheetTitle, selection: Binding(
                    get: { viewOptions?.sortDirection ?? .ascending },
                    set: { viewOptions?.setSortDirection($0) }
                )) {
                    ForEach(SortDirection.allCases, id: \.self) { Text($0.menuTitle).tag($0) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
            .disabled(viewOptions == nil)
        }

        private var shouldShowHiddenFiles: Binding<Bool> {
            Binding(
                get: { store.showsHiddenFiles },
                set: { send(.settings(.preferences(.showHiddenFilesToggled($0)))) }
            )
        }

        /// File table actions when the table has focus, otherwise the standard text action down
        /// the responder chain (search field, rename sheet, editor).
        private func perform(_ fileAction: (() -> Void)?, fallback: Selector) {
            if let fileAction, !isSheetInFront {
                fileAction()
            } else {
                responderChain.send(fallback)
            }
        }

        private func sendUnlessSheet(_ action: MainTabFeature.Action) {
            guard !isSheetInFront else { return }
            send(action)
        }

        private var isSheetInFront: Bool {
            responderChain.isSheetInFront()
        }

        private func send(_ action: MainTabFeature.Action) {
            AppMenu.send(action, to: store)
        }
    }

    private struct RateAppButton: View {
        @Environment(\.openURL) private var openURL

        var body: some View {
            Button(L10n.Menu.rateApp) { openURL(AppIdentity.reviewPage) }
        }
    }

    private struct SupportButton: View {
        @Environment(\.openURL) private var openURL

        var body: some View {
            Button(L10n.Menu.support) { openURL(AppLinks.supportMail) }
        }
    }

    #Preview("Rate app button") {
        RateAppButton().padding()
    }

    #Preview("Support button") {
        SupportButton().padding()
    }
#endif
