import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization

public extension DestinationPickerFeature {
    @ObservableState
    struct State: Equatable, Sendable {
        static let sidebarRecentLimit = 5

        var serverURL: URL
        public var purpose: Purpose
        public var items: [FileItem]
        var directoryPath: String
        var navigationHistory: [String] = []
        var folders: IdentifiedArrayOf<FileItem> = []
        var currentAccess: FileAccess?
        var selection = Selection.none

        enum Selection: Equatable, Sendable {
            case none
            case folder(String)
            case file(String)
            case pendingFile(String)
        }

        var selectedFolderPath: String? {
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

        var selectedFilePath: String? {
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

        var pendingFileSelection: String? {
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

        var phase: DataPhase = .idle
        var searchQuery = ""
        var searchResults: IdentifiedArrayOf<SearchResultItem> = []
        var searchPhase: DataPhase = .idle
        var recents: [String] = []
        var locations: [FileItem] = []
        var files: [FileItem] = []
        var shareName: String?
        var serverRoot: String?
        @Presents var newFolder: NewFolderFeature.State?

        var crumbs: [PathCrumb] {
            trail(to: directoryPath)
        }

        var destinationTrail: String {
            PathTrail.text(destinationCrumbs.map(\.title).joined(separator: "/"))
        }

        var destinationName: String {
            destinationCrumbs.last?.title ?? ""
        }

        private var destinationCrumbs: [PathCrumb] {
            trail(to: transferDestination)
        }

        private func trail(to path: String) -> [PathCrumb] {
            guard !path.isEmpty else { return [] }
            return purpose == .serverFolder
                ? PathCrumb.serverTrail(for: path, below: serverRoot ?? path)
                : PathCrumb.trail(for: path, shareName: shareName)
        }

        var highlightedRow: String?

        var sidebarRecents: [String] {
            Array(recents.prefix(Self.sidebarRecentLimit))
        }

        var activeLocation: String? {
            guard !sidebarRecents.contains(directoryPath) else { return nil }
            return locations.map(\.id).first { $0 == directoryPath || directoryPath.hasPrefix("\($0)/") }
        }

        var canCreateFolder: Bool {
            !purpose.isPickingFile && !directoryPath.isEmpty && !showsSearchResults
                && (currentAccess?.canCreateFolder ?? false)
        }

        var refusal: FileClipboard.Refusal? {
            guard phase == .loaded else { return nil }
            switch purpose {
            case .move, .copy: return transferRefusal
            case .upload, .restore, .replaceFile, .launchFolder, .accessRule, .serverFolder: return nil
            }
        }

        private var transferRefusal: FileClipboard.Refusal? {
            FileClipboard(items: items, operation: purpose == .copy ? .copy : .move)
                .refusal(into: transferDestination, canReceive: currentAccess?.canReceive(items) ?? false)
        }

        var displayedRecents: [String] {
            recents.filter { $0 != directoryPath }
        }

        var showsRecentsSection: Bool {
            navigationHistory.isEmpty && searchQuery.isEmpty && !displayedRecents.isEmpty
        }

        var showsLocationsSection: Bool {
            navigationHistory.isEmpty && searchQuery.isEmpty && !directoryPath.isEmpty && !locations.isEmpty
        }

        var showsSearchResults: Bool {
            purpose != .serverFolder && SearchTerm(searchQuery).isSearchable
        }

        var isRefiningSearch: Bool {
            searchPhase == .loading && !searchResults.isEmpty
        }

        var isSearchTermTooShort: Bool {
            purpose != .serverFolder && SearchTerm(searchQuery).isTooShort
        }

        var displayedFolders: IdentifiedArrayOf<FileItem> {
            let term = SearchTerm(searchQuery)
            guard term.isTooShort || (purpose == .serverFolder && term.isSearchable) else { return folders }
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

        public init(serverURL: URL, accessRuleStartingAt startPath: String) {
            self.serverURL = serverURL
            purpose = .accessRule
            items = []
            directoryPath = startPath
        }

        public init(serverURL: URL, serverFolderStartingAt startPath: String) {
            self.serverURL = serverURL
            purpose = .serverFolder
            items = []
            directoryPath = startPath
        }

        public init(serverURL: URL, restoringFrom startPath: String, items: [FileItem] = []) {
            self.serverURL = serverURL
            purpose = .restore
            self.items = items
            directoryPath = startPath
        }

        var canNavigateBack: Bool {
            !navigationHistory.isEmpty
        }

        var transferDestination: String {
            selectedFolderPath ?? directoryPath
        }

        var canConfirm: Bool {
            switch purpose {
            case .move, .copy:
                transferRefusal == nil
            case .upload:
                !directoryPath.isEmpty && (currentAccess?.canUpload ?? false)
            case .restore:
                !directoryPath.isEmpty && currentAccess != nil
            case .launchFolder, .accessRule:
                selectedFolderPath != nil || (!directoryPath.isEmpty && currentAccess != nil)
            case .serverFolder:
                phase == .loaded && !transferDestination.isEmpty
            case .replaceFile:
                selectedFilePath != nil && (currentAccess?.canWrite ?? false)
            }
        }
    }
}
