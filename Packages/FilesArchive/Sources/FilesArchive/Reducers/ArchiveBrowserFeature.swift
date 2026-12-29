import ComposableArchitecture
import CoreModels
import FilesArchiveReader
import FilesClient
import FilesSupport
import Foundation
import Localization
import NetworkClient
import NXTFoundation

@Reducer
public struct ArchiveBrowserFeature {
    @ObservableState
    public struct State: Equatable, Sendable {
        public let archive: FileItem
        public let serverURL: URL
        public var source: Source
        var path: [String] = []
        var levels: [String: [ArchiveListingEntry]] = [:]
        var phase: DataPhase = .idle
        var entry: OpenedEntry?
        var thumbnails: [String: ArchiveThumbnail] = [:]
        var sortOption = SortOption.name
        var sortDirection = SortDirection.ascending

        public init(archive: FileItem, serverURL: URL, localFileURL: URL? = nil) {
            self.archive = archive
            self.serverURL = serverURL
            source = localFileURL.map(Source.local) ?? .unresolved
        }

        var inside: String {
            path.joined(separator: "/")
        }

        var entries: [ArchiveListingEntry] {
            levels[inside] ?? []
        }

        var crumbs: [String] {
            [archive.name] + path + (entry.map { [($0.path as NSString).lastPathComponent] } ?? [])
        }

        var isAtRoot: Bool {
            path.isEmpty && entry == nil
        }

        var canExtract: Bool {
            source == .server && openedIndex.map { !files[$0].isEncrypted } ?? true
        }

        var extractPaths: [String]? {
            entry.map { [$0.path] } ?? (path.isEmpty ? nil : [inside])
        }
    }

    public enum Source: Equatable, Sendable {
        case unresolved
        case server
        case local(URL)
    }

    struct OpenedEntry: Equatable {
        let path: String
        var phase: Phase
        var text = ArchiveEntryText.loading
        var assets: [String: URL] = [:]

        enum Phase: Equatable {
            case loading
            case loaded(URL)
            case failed(String)
        }
    }

    public struct Failure: Error, Equatable {
        let message: String
    }

    public enum Action: Equatable, Sendable {
        case task
        case sourceResolved(Result<Source, Failure>)
        case levelResponse(inside: String, Result<[ArchiveListingEntry], Failure>)
        case folderOpened(String)
        case crumbButtonTapped(Int)
        case backButtonTapped
        case sortColumnTapped(SortOption)
        case fileOpened(ArchiveListingEntry)
        case stepped(Int)
        case entryResponse(path: String, Result<URL, Failure>)
        case thumbnailRequested(ArchiveListingEntry)
        case thumbnailLoaded(path: String, ArchiveThumbnail?)
        case textRequested(rendersMarkdown: Bool)
        case textResponse(path: String, ArchiveEntryText)
        case textRetryButtonTapped(rendersMarkdown: Bool)
        case assetRequested(String)
        case assetResolved(entry: String, relativePath: String, URL?)
        case retryButtonTapped
        case closed
    }

    enum CancelID: Hashable {
        case source
        case level
        case entry
        case text
        case thumbnails
        case thumbnail(String)
        case asset
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.archiveReader) var archiveReader
    @Dependency(\.sessionScratchStore) var sessionScratchStore

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .task:
                return start(&state)

            case let .sourceResolved(.success(source)):
                state.source = source
                return loadLevel(&state)

            case let .sourceResolved(.failure(failure)):
                state.phase = .failed(failure.message)
                return .none

            case let .levelResponse(inside, .success(entries)):
                state.levels[inside] = entries
                if inside == state.inside {
                    state.phase = .loaded
                }
                return .none

            case let .levelResponse(inside, .failure(failure)):
                guard inside == state.inside else { return .none }
                state.phase = .failed(failure.message)
                return .none

            case let .folderOpened(name):
                state.entry = nil
                state.path.append(name)
                return .merge(.cancel(id: CancelID.entry), loadLevel(&state))

            case let .crumbButtonTapped(index):
                guard index <= state.path.count else { return .none }
                state.entry = nil
                state.path = Array(state.path.prefix(index))
                return .merge(.cancel(id: CancelID.entry), loadLevel(&state))

            case let .sortColumnTapped(option):
                state.sortDirection = state.sortDirection.afterTapping(option, current: state.sortOption)
                state.sortOption = option
                return .none

            case .backButtonTapped:
                if state.entry != nil {
                    state.entry = nil
                    return .cancel(id: CancelID.entry)
                }
                guard !state.path.isEmpty else { return .none }
                state.path.removeLast()
                return loadLevel(&state)

            case let .fileOpened(file):
                guard !file.isDirectory else { return .send(.folderOpened(file.name)) }
                guard !file.isEncrypted else {
                    state.entry = OpenedEntry(path: file.path, phase: .failed(L10n.Archive.entryEncrypted))
                    return .cancel(id: CancelID.entry)
                }
                state.entry = OpenedEntry(path: file.path, phase: .loading)
                return openEntry(file, in: state)

            case let .stepped(offset):
                guard let index = state.openedIndex, state.files.indices.contains(index + offset) else {
                    return .none
                }
                return .send(.fileOpened(state.files[index + offset]))

            case let .entryResponse(path, result):
                guard state.entry?.path == path else { return .none }
                switch result {
                case let .success(url): state.entry?.phase = .loaded(url)
                case let .failure(failure): state.entry?.phase = .failed(failure.message)
                }
                return .none

            case let .thumbnailRequested(entry):
                guard state.thumbnails[entry.path] == nil, state.archive.isZip, state.source != .unresolved,
                      Self.wantsThumbnail(entry)
                else { return .none }
                let archive = state.archive
                let serverURL = state.serverURL
                let source = state.source
                return .run { send in
                    let thumbnail = await Self.thumbnail(for: entry, of: archive, serverURL: serverURL, source: source)
                    guard !Task.isCancelled else { return }
                    await send(.thumbnailLoaded(path: entry.path, thumbnail))
                }
                .cancellable(id: CancelID.thumbnail(entry.path), cancelInFlight: true)
                .cancellable(id: CancelID.thumbnails)

            case let .thumbnailLoaded(path, thumbnail):
                state.thumbnails[path] = thumbnail
                return .none

            case let .textRequested(rendersMarkdown):
                return requestText(state, rendersMarkdown: rendersMarkdown)

            case let .textResponse(path, text):
                guard state.entry?.path == path else { return .none }
                state.entry?.text = text
                return .none

            case let .textRetryButtonTapped(rendersMarkdown):
                state.entry?.text = .loading
                return requestText(state, rendersMarkdown: rendersMarkdown)

            case let .assetRequested(relativePath):
                return requestAsset(relativePath, in: state)

            case let .assetResolved(path, relativePath, url):
                guard state.entry?.path == path else { return .none }
                state.entry?.assets[relativePath] = url
                return .none

            case .retryButtonTapped:
                if let entry = state.entry, let file = state.files.first(where: { $0.path == entry.path }) {
                    return .send(.fileOpened(file))
                }
                state.levels[state.inside] = nil
                return state.source == .unresolved ? start(&state) : loadLevel(&state)

            case .closed:
                let cancels = Effect<Action>.merge(
                    [CancelID.source, .level, .entry, .text, .thumbnails, .asset].map { .cancel(id: $0) }
                )
                let scratch = Self.scratchDirectory(for: state.archive)
                let sessionScratchStore = sessionScratchStore
                return .merge(
                    cancels,
                    Self.release(state.source),
                    .run { _ in sessionScratchStore.remove(scratch) }
                )
            }
        }
    }

    public static func release<A>(_ source: Source) -> Effect<A> {
        @Dependency(\.archiveReader) var archiveReader
        guard case let .local(url) = source else { return .none }
        return .run { _ in await archiveReader.release(url) }
    }

    private func start(_ state: inout State) -> Effect<Action> {
        guard state.source == .unresolved else { return loadLevel(&state) }
        state.phase = .loading
        let archive = state.archive
        let serverURL = state.serverURL
        return .run { [filesClient] send in
            await send(.sourceResolved(Self.attempt {
                let extensions = try? await filesClient.serverFeatures(serverURL).archiveExtensions
                if extensions?.contains(archive.kind.lowercased()) == true {
                    return Source.server
                }
                return try await .local(filesClient.downloadRawFile(serverURL, archive))
            }))
        }
        .cancellable(id: CancelID.source, cancelInFlight: true)
    }

    private func loadLevel(_ state: inout State) -> Effect<Action> {
        let inside = state.inside
        guard state.levels[inside] == nil else {
            state.phase = .loaded
            return .cancel(id: CancelID.level)
        }
        state.phase = .loading
        let source = state.source
        let archive = state.archive
        let serverURL = state.serverURL
        return .run { [filesClient, archiveReader] send in
            await send(.levelResponse(inside: inside, Self.attempt {
                switch source {
                case .unresolved: []
                case .server: try await filesClient.listArchive(serverURL, archive, inside).entries
                case let .local(url): try await archiveReader.list(url, archive.kind, inside).entries
                }
            }))
        }
        .cancellable(id: CancelID.level, cancelInFlight: true)
    }

    private func openEntry(_ file: ArchiveListingEntry, in state: State) -> Effect<Action> {
        let source = state.source
        let archive = state.archive
        let serverURL = state.serverURL
        return .run { send in
            await send(.entryResponse(path: file.path, Self.attempt {
                guard let destination = SafeDestination.within(Self.scratchDirectory(for: archive), file.path) else {
                    throw Failure(message: L10n.Archive.openFailed)
                }
                try await source.write(file.path, of: archive, serverURL: serverURL, to: destination)
                return destination
            }))
        }
        .cancellable(id: CancelID.entry, cancelInFlight: true)
    }

    static func scratchDirectory(for archive: FileItem) -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(SessionScratchLocation.archiveBrowser, isDirectory: true)
            .appendingPathComponent(CacheAccountScope.scopedFileName(archive.id.sha256Hex()), isDirectory: true)
    }

    private static func attempt<Value>(_ operation: () async throws -> Value) async -> Result<Value, Failure> {
        do {
            return try await .success(operation())
        } catch {
            return .failure(failure(for: error))
        }
    }

    static func failure(for error: any Error) -> Failure {
        if let failure = error as? Failure {
            return failure
        }
        if let readerError = error as? ArchiveReaderError {
            return switch readerError {
            case .entryTooLarge: Failure(message: L10n.Archive.entryTooLarge)
            case .entryNotFound: Failure(message: L10n.Archive.openFailed)
            case .unsupportedFormat: Failure(message: L10n.Archive.unreadable)
            }
        }
        guard let filesError = error as? FilesClientError else {
            return Failure(message: L10n.Archive.openArchiveFailed)
        }
        noteSessionExpiry(filesError)
        let status: Int? = switch filesError {
        case let .server(code), let .serverMessage(code, _): code
        default: nil
        }
        return switch status {
        case HTTPStatus.conflict.rawValue: Failure(message: L10n.Archive.passwordProtected)
        case HTTPStatus.payloadTooLarge.rawValue: Failure(message: L10n.Archive.tooManyEntries)
        case HTTPStatus.unprocessableContent.rawValue: Failure(message: L10n.Archive.unreadable)
        default: Failure(message: filesError.userMessage)
        }
    }
}

extension ArchiveBrowserFeature.State {
    var openingFailure: String? {
        guard let reason = phase.errorMessage else { return nil }
        let headline = L10n.Archive.openArchiveFailed
        return reason == headline ? headline : headline + " " + reason
    }
}

extension ArchiveListingEntry {
    var fileItem: FileItem {
        FileItem(
            name: name,
            path: (path as NSString).deletingLastPathComponent,
            dateModified: dateModified ?? .distantPast,
            size: size ?? 0,
            kind: kind
        )
    }
}

extension ArchiveBrowserFeature.Source {
    func write(_ entryPath: String, of archive: FileItem, serverURL: URL, to destination: URL) async throws {
        @Dependency(\.filesClient) var filesClient
        @Dependency(\.archiveReader) var archiveReader
        @Dependency(\.sessionScratchStore) var sessionScratchStore
        switch self {
        case .unresolved:
            throw ArchiveBrowserFeature.Failure(message: L10n.Archive.openFailed)
        case .server:
            let downloaded = try await filesClient.downloadArchiveEntry(serverURL, archive, entryPath)
            try sessionScratchStore.move(downloaded, destination)
        case let .local(url):
            try await archiveReader.extract(url, archive.kind, entryPath, destination)
        }
    }
}
