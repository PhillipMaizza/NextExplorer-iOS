import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization

public extension DestinationPickerFeature {
    @ObservableState
    struct State: Equatable, Sendable {
        public static let sidebarRecentLimit = 5

        public var serverURL: URL
        public var purpose: Purpose
        public var items: [FileItem]
        public var directoryPath: String
        public var navigationHistory: [String] = []
        public var folders: IdentifiedArrayOf<FileItem> = []
        public var currentAccess: FileAccess?
        public var selection = Selection.none

        public enum Selection: Equatable, Sendable {
            case none
            case folder(String)
            case file(String)
            case pendingFile(String)
        }

        public var selectedFolderPath: String? {
            get {
                if case let .folder(path) = selection {
                    path
                } else {
                    nil
                }
            }
            set {
                if let newValue {
                    selection = .folder(newValue)
                } else if case .folder = selection {
                    selection = .none
                }
            }
        }

        public var selectedFilePath: String? {
            get {
                if case let .file(path) = selection {
                    path
                } else {
                    nil
                }
            }
            set {
                if let newValue {
                    selection = .file(newValue)
                } else if case .file = selection {
                    selection = .none
                }
            }
        }

        public var pendingFileSelection: String? {
            get {
                if case let .pendingFile(path) = selection {
                    path
                } else {
                    nil
                }
            }
            set {
                if let newValue {
                    selection = .pendingFile(newValue)
                } else if case .pendingFile = selection {
                    selection = .none
                }
            }
        }

        public var phase: DataPhase = .idle
        public var searchQuery = ""
        public var searchResults: IdentifiedArrayOf<SearchResultItem> = []
        public var searchPhase: DataPhase = .idle
        public var recents: [String] = []
        public var locations: [FileItem] = []
        public var files: [FileItem] = []
        public var shareName: String?
        public var newFolder: NewFolderDraft?

        public var crumbs: [PathCrumb] {
            PathCrumb.trail(for: directoryPath, shareName: shareName)
        }

        public var destinationTrail: String {
            PathTrail.text(destinationCrumbs.map(\.title).joined(separator: "/"))
        }

        public var destinationName: String {
            destinationCrumbs.last?.title ?? ""
        }

        private var destinationCrumbs: [PathCrumb] {
            PathCrumb.trail(for: transferDestination, shareName: shareName)
        }

        public var sidebarRecents: [String] {
            Array(recents.prefix(Self.sidebarRecentLimit))
        }

        public var activeLocation: String? {
            guard !sidebarRecents.contains(directoryPath) else { return nil }
            return locations.map(\.id).first { $0 == directoryPath || directoryPath.hasPrefix("\($0)/") }
        }

        public var canCreateFolder: Bool {
            !purpose.isPickingFile && !directoryPath.isEmpty && !showsSearchResults
                && (currentAccess?.canCreateFolder ?? false)
        }

        public var refusal: FileClipboard.Refusal? {
            guard phase == .loaded else { return nil }
            switch purpose {
            case .move, .copy: return transferRefusal
            case .upload, .restore, .replaceFile, .launchFolder: return nil
            }
        }

        private var transferRefusal: FileClipboard.Refusal? {
            FileClipboard(items: items, operation: purpose == .copy ? .copy : .move)
                .refusal(into: transferDestination, canReceive: currentAccess?.canReceive(items) ?? false)
        }

        public var displayedRecents: [String] {
            recents.filter { $0 != directoryPath }
        }

        public var showsRecentsSection: Bool {
            navigationHistory.isEmpty && searchQuery.isEmpty && !displayedRecents.isEmpty
        }

        public var showsLocationsSection: Bool {
            navigationHistory.isEmpty && searchQuery.isEmpty && !directoryPath.isEmpty && !locations.isEmpty
        }

        public var showsSearchResults: Bool {
            SearchTerm(searchQuery).isSearchable
        }

        public var isRefiningSearch: Bool {
            searchPhase == .loading && !searchResults.isEmpty
        }

        public var isSearchTermTooShort: Bool {
            SearchTerm(searchQuery).isTooShort
        }

        public var displayedFolders: IdentifiedArrayOf<FileItem> {
            let term = SearchTerm(searchQuery)
            guard term.isTooShort else { return folders }
            return folders.filter { folder in
                term.matches(PersonalSpace.displayName(forSegment: folder.name, isFirstSegment: folder.path.isEmpty))
            }
        }

        public init(serverURL: URL, items: [FileItem], isCopy: Bool = false) {
            self.serverURL = serverURL
            purpose = isCopy ? .copy : .move
            self.items = items
            directoryPath = items.first?.path ?? ""
        }

        public init(serverURL: URL, replacing file: FileItem) {
            self.serverURL = serverURL
            purpose = .replaceFile
            items = [file]
            directoryPath = file.path
        }

        public init(serverURL: URL, uploadStartingAt startPath: String, files: [FileItem] = []) {
            self.serverURL = serverURL
            purpose = .upload
            items = files
            directoryPath = startPath
        }

        public init(serverURL: URL, launchFolderStartingAt startPath: String) {
            self.serverURL = serverURL
            purpose = .launchFolder
            items = []
            directoryPath = startPath
        }

        public init(serverURL: URL, restoringFrom startPath: String) {
            self.serverURL = serverURL
            purpose = .restore
            items = []
            directoryPath = startPath
        }

        public var canNavigateBack: Bool {
            !navigationHistory.isEmpty
        }

        public var transferDestination: String {
            selectedFolderPath ?? directoryPath
        }

        public var canConfirm: Bool {
            switch purpose {
            case .move, .copy:
                transferRefusal == nil
            case .upload:
                !directoryPath.isEmpty && (currentAccess?.canUpload ?? false)
            case .restore:
                !directoryPath.isEmpty && currentAccess != nil
            case .launchFolder:
                selectedFolderPath != nil || (!directoryPath.isEmpty && currentAccess != nil)
            case .replaceFile:
                selectedFilePath != nil && (currentAccess?.canWrite ?? false)
            }
        }
    }

    struct NewFolderDraft: Equatable, Sendable {
        public var name = ""
        public var phase: DataPhase = .idle

        public var trimmedName: String {
            name.trimmed
        }

        public var problem: String? {
            FileNameRule.problem(forTrimmed: trimmedName)?.message
        }

        public var canCreate: Bool {
            FileNameRule.isAcceptable(trimmed: trimmedName) && phase != .loading
        }
    }
}
