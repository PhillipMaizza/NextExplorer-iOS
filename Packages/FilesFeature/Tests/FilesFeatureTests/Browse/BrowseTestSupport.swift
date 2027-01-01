import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Synchronization
import Testing
import TestUtils

enum BrowseTestSupport {
    static let serverURL: URL = {
        guard let url = URL(string: TestHost.exampleURLString) else {
            preconditionFailure("The test server URL literal is valid")
        }
        return url
    }()

    static let fullAccess = FileAccess(
        canRead: true,
        canWrite: true,
        canUpload: true,
        canDelete: true,
        canShare: true,
        canDownload: true
    )
    static let readOnlyAccess = FileAccess(
        canRead: true,
        canWrite: false,
        canUpload: false,
        canDelete: false,
        canShare: false,
        canDownload: true
    )
}

extension DependencyValues {
    /// Every folder answers with an empty read only listing, no favorites exist and the server
    /// reports no features, so a folder load ends after its two responses and starts nothing else.
    mutating func serveEmptyFolders() {
        filesClient
            .browse = { _, path in BrowseResult(items: [], access: BrowseTestSupport.readOnlyAccess, path: path) }
        filesClient.favorites = { _ in [] }
        filesClient.serverFeatures = { _ in throw FilesClientError.offline }
        filesClient.fetchPreferences = { _ in UserPreferences() }
    }

    /// Each listed folder answers with an empty read only listing once the test opens its gate, so
    /// reloads of several folders deliver one at a time, in the order the test chooses. Listing a
    /// folder without a gate is a test failure. Favorites and server features answer as in `serveEmptyFolders`.
    mutating func holdFolderListings(_ gates: [String: AsyncGate]) {
        filesClient.browse = { _, path in
            guard let gate = gates[path] else {
                Issue.record("Unexpected listing of \(path)")
                return BrowseResult(items: [], access: BrowseTestSupport.readOnlyAccess, path: path)
            }
            try await gate.wait()
            return BrowseResult(items: [], access: BrowseTestSupport.readOnlyAccess, path: path)
        }
        filesClient.favorites = { _ in [] }
        filesClient.serverFeatures = { _ in throw FilesClientError.offline }
    }
}

extension FilesClient {
    func with(_ change: (inout FilesClient) -> Void) -> FilesClient {
        var copy = self
        change(&copy)
        return copy
    }
}

/// Holds every caller of one fake endpoint until the test lets that call through, numbered in the
/// order the calls arrived. Calls that overlap on the same endpoint then answer in an order the
/// test chooses, and `arrival(_:)` tells the test a call is parked before it relies on its number.
final class NumberedCalls: Sendable {
    private let arrivals: [AsyncGate]
    private let releases: [AsyncGate]
    private let counter = Mutex(0)

    init(capacity: Int) {
        arrivals = (0 ..< capacity).map { _ in AsyncGate() }
        releases = (0 ..< capacity).map { _ in AsyncGate() }
    }

    /// Called by the fake: parks until the test releases this call.
    func park() async throws {
        let number = counter.withLock { value in
            defer { value += 1 }
            return value
        }
        arrivals[number].open()
        try await releases[number].wait()
    }

    /// Returns once call `number` is parked.
    func arrival(_ number: Int) async throws {
        try await arrivals[number].wait()
    }

    func release(_ number: Int) {
        releases[number].open()
    }
}

extension BrowseTestSupport {
    static let choiceFile = FileItem(
        name: TestFile.aText,
        path: TestFolder.docs,
        dateModified: MockDate.date,
        size: 1,
        kind: TestKind.text
    )
    static let choiceFolder = FileItem(
        name: SampleName.photos,
        path: TestFolder.docs,
        dateModified: MockDate.date,
        size: 0,
        kind: FileItem.directoryKind
    )

    static func selectingState(_ items: [FileItem]) -> BrowseFeature.State {
        var state = BrowseFeature.State(serverURL: serverURL, directoryPath: TestFolder.docs, title: TestFolder.docs)
        state.access = fullAccess
        state.items = IdentifiedArray(uniqueElements: items)
        state.isSelecting = true
        state.selectedItemIDs = Set(items.map(\.id))
        return state
    }
}

extension TestStoreOf<BrowseFeature> {
    func receiveSearchStart(_ update: ((inout BrowseFeature.State) -> Void)? = nil) async {
        await receive(\.search.delegate.inputsWanted)
        await receive(\.search.inputsProvided) {
            $0.search.inputs = $0.searchInputs
            update?(&$0)
        }
    }
}
