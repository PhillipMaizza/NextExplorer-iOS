import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
import TestUtils

extension DependencyValues {
    /// The folder answers with `items` and `access`. A listing of non empty items starts an offline
    /// availability check whose answer arrives on its own, so tests that follow it with the favorites
    /// answer hold that behind `holdFavorites(_:)`.
    mutating func serveListing(_ items: [FileItem], access: FileAccess = BrowseTestSupport.readOnlyAccess) {
        filesClient.browse = { _, path in BrowseResult(items: items, access: access, path: path) }
    }

    mutating func holdFileActions(_ gate: AsyncGate) {
        let client = filesClient
        filesClient.transferItems = {
            try await gate.wait()
            return try await client.transferItems($0, $1, $2, $3, $4)
        }
        filesClient.renameItem = {
            try await gate.wait()
            return try await client.renameItem($0, $1, $2)
        }
        filesClient.deleteItems = {
            try await gate.wait()
            return try await client.deleteItems($0, $1, $2, $3)
        }
        filesClient.createFolder = {
            try await gate.wait()
            return try await client.createFolder($0, $1, $2)
        }
        filesClient.restoreTrash = {
            try await gate.wait()
            return try await client.restoreTrash($0, $1, $2, $3, $4)
        }
    }

    /// The favorites answer empty once the test opens the gate, after it has received the offline
    /// availability check that the listing started, so the two arrive in a fixed order.
    mutating func holdFavorites(_ gate: AsyncGate) {
        filesClient.favorites = { _ in
            try await gate.wait()
            return []
        }
    }
}

extension TestStoreOf<BrowseFeature> {
    func undo(holding answers: AsyncGate) async {
        answers.close()
        await send(.undoButtonTapped) {
            $0.$undoStack.withLock { $0 = [] }
            $0.isPerformingFileAction = true
        }
        answers.open()
    }

    func redo(holding answers: AsyncGate) async {
        answers.close()
        await send(.redoButtonTapped) {
            $0.$redoStack.withLock { $0 = [] }
            $0.isPerformingFileAction = true
        }
        answers.open()
    }
}

/// Builders the `BrowseFeature` reducer tests share: items, state, and a store whose unlisted
/// dependencies fail the test when touched.
enum BrowseFixtures {
    /// What a screen hands the app shell, for the tests that follow requests upward.
    static let upload = PendingUpload(
        id: UUID(0),
        fileURL: URL(fileURLWithPath: TestPath.tmpAText),
        fileName: TestFile.aText,
        destination: TestFolder.docs
    )
    static let textFile = FileItem(
        name: TestFile.aText,
        path: TestFolder.docs,
        dateModified: MockDate.date,
        size: 1,
        kind: TestKind.text
    )
    #if os(macOS)
        static let saveRequest = DownloadSaveRequest(item: textFile, target: .into(URL(fileURLWithPath: TestPath.tmp)))
    #else
        static let saveRequest = DownloadSaveRequest(item: textFile, target: .device(.files))
    #endif

    /// Can write and delete but not share: what the transfer tests need from a folder.
    static let writableAccess = FileAccess(
        canRead: true,
        canWrite: true,
        canUpload: true,
        canDelete: true,
        canShare: false,
        canDownload: true
    )

    /// The kind is the file extension unless given, which is how the server labels files.
    /// The server's hit below the photos folder that no local listing holds.
    static let deepSearchHit = SearchResultItem(
        name: TestSearch.deepHitName,
        path: TestSearch.deepHitPath,
        kind: SearchResultItem.fileKind
    )

    static func file(
        _ name: String,
        in path: String = "",
        kind: String? = nil,
        size: Int64 = 0,
        modified: Date = MockDate.date
    ) -> FileItem {
        FileItem(
            name: name,
            path: path,
            dateModified: modified,
            size: size,
            kind: kind ?? (name as NSString).pathExtension
        )
    }

    static func folder(_ name: String, in path: String = "") -> FileItem {
        FileItem(name: name, path: path, dateModified: MockDate.date, size: 0, kind: FileItem.directoryKind)
    }

    static func favorite(_ path: String, position: Int = 0) -> Favorite {
        Favorite(
            id: "\(position)", path: path, label: nil, icon: "folder", color: nil,
            position: position, createdAt: MockDate.date, updatedAt: MockDate.date
        )
    }

    /// What the server answers to a copy or move: each source lands in `destination` under its own
    /// name, or under `renamedTo` when the server numbered it, and `skipped` ones are reported unmoved.
    static func transferResult(
        _ sources: [FileItem],
        to destination: String,
        renamedTo: [String: String] = [:],
        skipping skipped: [FileItem] = []
    ) -> TransferResult {
        TransferResult(
            destination: destination,
            items: sources.map { .init(from: $0.id, to: "\(destination)/\(renamedTo[$0.name] ?? $0.name)") }
                + skipped.map { .init(from: $0.id, to: $0.id, isSkipped: true) }
        )
    }

    static func onScreenTransferMessage(_ message: String) -> String? {
        #if os(macOS)
            nil
        #elseif os(iOS)
            message
        #endif
    }

    static func onScreenTransferToast(_ message: String) -> BrowseToastSlot.Kind? {
        onScreenTransferMessage(message).map { .transferred($0, canUndo: true) }
    }

    @MainActor
    static func noteOnScreenTransfer(_ state: inout BrowseFeature.State, _ message: String) {
        state.transfer.transferSuccessMessage = onScreenTransferMessage(message)
        if let toast = onScreenTransferToast(message) {
            state.toast.raise(toast)
        }
    }

    /// The transfer answer of a copy into the folder on screen, as the reducer applies it: the copies
    /// join the listing (unless `alreadyListed`, a name the folder held before) and are recorded for
    /// undo, and the listing waits for them to show up.
    @MainActor
    static func receiveCopyIntoOpenFolder(
        _ store: TestStoreOf<BrowseFeature>,
        listed: [FileItem],
        alreadyListed: [FileItem] = [],
        message: String,
        clearsClipboard: Bool
    ) async {
        let copies = alreadyListed + listed
        await store.receive(\.transfer.transferResponse.success) {
            $0.isPerformingFileAction = false
            $0.transfer.phase = .idle
            $0.$undoStack.withLock { $0.record(FileUndoEntry(.created(copies))) }
            if clearsClipboard {
                $0.$clipboard.withLock { $0 = nil }
            }
        }
        await store.receive(\.transfer.delegate.transferred) {
            $0.transfer.transferSuccessMessage = onScreenTransferMessage(message)
            if let toast = onScreenTransferToast(message) {
                $0.toast.raise(toast)
            }
            for item in listed {
                $0.items.append(item)
            }
            $0.selectedItemIDs = Set(copies.map(\.id))
            $0.scrollTargetID = copies.first?.id
            $0.awaitedArrivalIDs = Set(copies.map(\.id))
            $0.arrivalChecksLeft = 3
        }
        await store.receive(.delegate(.directoryContentsChanged))
        await store.receive(.delegate(.contentsChanged(.everything)))
    }

    @MainActor
    static func state(
        _ path: String = "",
        title: String = "Browse",
        items: [FileItem] = [],
        access: FileAccess? = nil
    ) -> BrowseFeature.State {
        var state = BrowseFeature.State(serverURL: BrowseTestSupport.serverURL, directoryPath: path, title: title)
        state.items = IdentifiedArray(uniqueElements: items)
        state.access = access
        return state
    }

    /// A state that finished loading its listing, the starting point for anything that acts on rows.
    @MainActor
    static func loadedState(
        _ path: String = "",
        items: [FileItem] = [],
        access: FileAccess = BrowseTestSupport.fullAccess
    ) -> BrowseFeature.State {
        var state = state(path, items: items, access: access)
        state.phase = .loaded
        return state
    }

    @MainActor
    static func runningStore(
        _ state: BrowseFeature.State? = nil,
        configure: @escaping (inout DependencyValues) -> Void
    ) -> StoreOf<BrowseFeature> {
        Store(initialState: state ?? self.state()) {
            BrowseFeature()
        } withDependencies: { deps in
            deps.date = .constant(MockDate.date)
            configure(&deps)
        }
    }

    @MainActor
    static func store(
        _ state: BrowseFeature.State? = nil,
        configure: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<BrowseFeature> {
        TestStore(initialState: state ?? self.state()) {
            BrowseFeature()
        } withDependencies: { deps in
            deps.date = .constant(MockDate.date)
            configure(&deps)
        }
    }
}

extension BrowseFeature.TransferPhase {
    var keepingBoth: Self {
        guard case let .running(retry, progress) = self else { return self }
        return .running(retry.resolved(.keepBoth), progress: progress)
    }
}
