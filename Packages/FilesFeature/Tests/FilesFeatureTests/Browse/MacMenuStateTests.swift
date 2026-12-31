#if os(macOS)
    @testable import FilesFeature
    import Testing

    @Suite("Mac menu state")
    struct MacMenuStateTests {
        private func actions(
            cut: Bool = true,
            duplicate: Bool = true,
            undo: Bool = true,
            delete: Bool = true,
            open: Bool = true,
            redo: Bool = true,
            canPaste: Bool = true
        ) -> BrowseKeyboardActions {
            BrowseKeyboardActions(
                cut: cut ? {} : nil,
                copy: {},
                duplicate: duplicate ? {} : nil,
                undo: undo ? {} : nil,
                paste: {},
                delete: delete ? {} : nil,
                rename: {},
                selectAll: {},
                getInfo: {},
                canPaste: canPaste,
                open: open ? {} : nil,
                redo: redo ? {} : nil
            )
        }

        private func state(
            _ fileActions: BrowseKeyboardActions?,
            createAvailability: BrowseCreateAvailability? = nil,
            hasDuplicateSelection: Bool = false,
            hasInspector: Bool = false,
            isSheetInFront: Bool = false
        ) -> MacMenuState {
            MacMenuState(
                fileActions: fileActions,
                createAvailability: createAvailability,
                hasDuplicateSelection: hasDuplicateSelection,
                hasInspector: hasInspector,
                isSheetInFront: isSheetInFront
            )
        }

        @Test("With no file table focused the Edit items stay on for the text field and the file items are off")
        func nothingFocused() {
            let menu = state(nil)
            #expect(menu.isUndoEnabled && menu.isRedoEnabled && menu.isCutEnabled)
            #expect(menu.isPasteEnabled && menu.isDeleteEnabled)
            #expect(!menu.isOpenEnabled && !menu.isGetInfoEnabled && !menu.isCopyPathEnabled)
            #expect(!menu.isDuplicateEnabled)
        }

        @Test("Duplicate and Get Info fall back to the screen level actions when no table is focused")
        func screenLevelFallbacks() {
            let menu = state(nil, hasDuplicateSelection: true, hasInspector: true)
            #expect(menu.isDuplicateEnabled && menu.isGetInfoEnabled)
        }

        @Test("A focused table switches each item on only when its action exists")
        func tableActionsGateTheItems() {
            let full = state(actions())
            #expect(full.isDuplicateEnabled && full.isOpenEnabled && full.isGetInfoEnabled && full.isCopyPathEnabled)
            #expect(full.isUndoEnabled && full.isRedoEnabled && full.isCutEnabled && full.isDeleteEnabled)
            #expect(full.isPasteEnabled)

            let empty = state(actions(
                cut: false, duplicate: false, undo: false, delete: false, open: false, redo: false, canPaste: false
            ), hasDuplicateSelection: true)
            #expect(!empty.isDuplicateEnabled && !empty.isOpenEnabled)
            #expect(!empty.isUndoEnabled && !empty.isRedoEnabled && !empty.isCutEnabled)
            #expect(!empty.isDeleteEnabled && !empty.isPasteEnabled)
            #expect(empty.isGetInfoEnabled && empty.isCopyPathEnabled)
        }

        @Test("A sheet in front keeps Undo, Redo, Cut and Paste on for its text field")
        func sheetKeepsTextEditing() {
            let menu = state(actions(cut: false, undo: false, redo: false, canPaste: false), isSheetInFront: true)
            #expect(menu.isUndoEnabled && menu.isRedoEnabled)
            #expect(menu.isCutEnabled && menu.isPasteEnabled)
        }

        @Test("New Folder and New File follow the screen's create rights", arguments: [
            (true, true), (true, false), (false, true), (false, false),
        ])
        func createRights(canCreateFolder: Bool, canCreateFile: Bool) {
            let availability = BrowseCreateAvailability(canCreateFolder: canCreateFolder, canCreateFile: canCreateFile)
            let menu = state(nil, createAvailability: availability)
            #expect(menu.isNewFolderEnabled == canCreateFolder)
            #expect(menu.isNewFileEnabled == canCreateFile)
            #expect(state(nil).isNewFolderEnabled && state(nil).isNewFileEnabled)
        }
    }
#endif
