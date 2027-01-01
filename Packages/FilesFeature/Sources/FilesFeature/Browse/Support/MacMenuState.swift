#if os(macOS)
    public struct MacMenuState: Equatable {
        public let isNewFolderEnabled: Bool
        public let isNewFileEnabled: Bool
        public let isDuplicateEnabled: Bool
        public let isOpenEnabled: Bool
        public let isGetInfoEnabled: Bool
        public let isUndoEnabled: Bool
        public let isRedoEnabled: Bool
        public let isCutEnabled: Bool
        public let isPasteEnabled: Bool
        public let isDeleteEnabled: Bool
        public let isCopyPathEnabled: Bool

        public init(
            fileActions: BrowseKeyboardActions?,
            createAvailability: BrowseCreateAvailability?,
            hasDuplicateSelection: Bool,
            hasInspector: Bool,
            isSheetInFront: Bool
        ) {
            isNewFolderEnabled = createAvailability?.canCreateFolder != false
            isNewFileEnabled = createAvailability?.canCreateFile != false
            isDuplicateEnabled = fileActions.map { $0.duplicate != nil } ?? hasDuplicateSelection
            isOpenEnabled = fileActions.map { $0.open != nil } ?? false
            isGetInfoEnabled = fileActions != nil || hasInspector
            isUndoEnabled = isSheetInFront || (fileActions.map { $0.undo != nil } ?? true)
            isRedoEnabled = isSheetInFront || (fileActions.map { $0.redo != nil } ?? true)
            isCutEnabled = isSheetInFront || (fileActions.map { $0.cut != nil } ?? true)
            isPasteEnabled = isSheetInFront || (fileActions.map(\.canPaste) ?? true)
            isDeleteEnabled = fileActions.map { $0.delete != nil } ?? true
            isCopyPathEnabled = fileActions != nil
        }
    }
#endif
