import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Foundation
import Localization
import SwiftUI

/// Every file that has a history, for an administrator: where the space of earlier versions has
/// gone, including the histories of files that no longer exist. Mirrors the web client's
/// `SettingsFileVersions.vue`: filter, page, open a history, tick versions, delete them.
@Reducer
public struct VersionedFilesFeature {
    /// What the admin asked to delete and has not yet confirmed.
    enum Confirmation: Equatable, Sendable {
        case selected(fileID: String, versionIDs: [String])
        case all(fileID: String, versionIDs: [String])

        var fileID: String {
            switch self {
            case let .selected(fileID, _), let .all(fileID, _): fileID
            }
        }

        var versionIDs: [String] {
            switch self {
            case let .selected(_, versionIDs), let .all(_, versionIDs): versionIDs
            }
        }
    }

    enum Operation: Sendable {
        case reloading, writing
    }

    enum ListFailure: Equatable {
        case loading(String), deleting(String)

        var message: String {
            switch self {
            case let .loading(message), let .deleting(message): message
            }
        }

        var title: String? {
            switch self {
            case .loading: L10n.Common.loadFailedTitle
            case .deleting: nil
            }
        }
    }

    @ObservableState
    public struct State: Equatable {
        let serverURL: URL
        var filter = VersionedFilesFilter()
        var submittedFilter = VersionedFilesFilter()
        var page: VersionedFilesPage?
        var offset = 0
        public var phase: DataPhase = .idle
        var running: Set<Operation> = []
        public var isNoAccess: Bool {
            if case .failed(_, .noAccess) = phase { true } else { false }
        }

        var isReloading: Bool {
            running.contains(.reloading)
        }

        var listFailure: ListFailure?

        var expanded: Set<String> = []
        var details: [String: VersionedFileDetail] = [:]
        var detailErrors: [String: String] = [:]
        var selection: [String: Set<String>] = [:]
        var confirmation: Confirmation?
        var isWorking: Bool {
            running.contains(.writing)
        }

        init(serverURL: URL) {
            self.serverURL = serverURL
        }

        var files: [VersionedFile] {
            page?.files ?? []
        }

        var isFilterDisabled: Bool {
            page?.total == 0 && filter.query.isEmpty && filter.zoneID == nil && filter.state == nil
        }

        func chosen(_ fileID: String) -> Set<String> {
            selection[fileID] ?? []
        }
    }

    public enum Action: Equatable, Sendable {
        case onAppear
        case pageResponse(Result<VersionedFilesPage, FilesClientError>)
        case queryChanged(String)
        case searchSubmitted
        case refreshButtonTapped
        case zoneFilterChanged(String?)
        case stateFilterChanged(VersionedFileState?)
        case sortChanged(VersionedFileSort)
        case filtersReset
        case previousPageButtonTapped
        case nextPageButtonTapped
        case fileToggled(String)
        case detailResponse(fileID: String, Result<VersionedFileDetail, FilesClientError>)
        case versionToggled(fileID: String, versionID: String)
        case deleteSelectedButtonTapped(fileID: String)
        case deleteAllButtonTapped(fileID: String)
        case confirmationCancelled
        case confirmationConfirmed
        case deleteResponse(fileID: String, Result<VersionsDeletion, FilesClientError>)
    }

    @Dependency(\.filesClient) var filesClient

    private enum CancelID: Hashable { case page, detail(String), delete }

    init() {}

    private func loadPage(_ state: inout State, at requestedOffset: Int? = nil) -> Effect<Action> {
        if state.phase == .loaded {
            state.running.insert(.reloading)
        } else {
            state.phase = .loading
        }
        state.listFailure = nil
        let serverURL = state.serverURL
        let filter = state.submittedFilter
        let offset = requestedOffset ?? state.offset
        let filesClient = filesClient
        let knownNames = ZoneOwners.known(in: state.page?.zones ?? [])
        return .api(
            cancelID: CancelID.page,
            operation: {
                async let fetched = filesClient.fetchVersionedFiles(
                    serverURL,
                    filter,
                    offset,
                    VersionedFilesPage.defaultPageSize
                )
                var names = knownNames.isEmpty ? await ZoneOwners.names(filesClient, serverURL) : knownNames
                var page = try await fetched
                if !knownNames.isEmpty, page.zones.contains(where: { $0.kind == .personal && names[$0.name] == nil }) {
                    names = await ZoneOwners.names(filesClient, serverURL)
                }
                page.zones = page.zones.compactMap { ZoneOwners.named($0, names) }
                page.files = page.files.map { file in
                    var file = file
                    file.zone = ZoneOwners.named(file.zone, names)
                    return file
                }
                return page
            },
            response: { .pageResponse($0) }
        )
    }

    private func loadDetail(_ state: State, fileID: String) -> Effect<Action> {
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .api(
            cancelID: CancelID.detail(fileID),
            operation: { try await filesClient.fetchVersionedFile(serverURL, fileID) },
            response: { .detailResponse(fileID: fileID, $0) }
        )
    }

    /// A filter changed: back to the first page with every row closed, or the list shows page four
    /// of a different search.
    private func refilter(_ state: inout State) -> Effect<Action> {
        state.submittedFilter = state.filter
        state.offset = 0
        state.expanded = []
        return loadPage(&state)
    }

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                guard state.phase.shouldLoadOnAppear else { return .none }
                return loadPage(&state)

            case let .pageResponse(.success(page)):
                state.phase = .loaded
                state.running.remove(.reloading)
                state.page = page
                state.offset = page.offset
                let shownIDs = Set(page.files.map(\.id))
                state.details = state.details.filter { shownIDs.contains($0.key) }
                state.selection = state.selection.filter { shownIDs.contains($0.key) }
                // A delete can leave the offset past the last row, which shows an empty page.
                if page.files.isEmpty, page.total > 0, state.offset > 0 {
                    let pageSize = VersionedFilesPage.defaultPageSize
                    state.offset = ((page.total - 1) / pageSize) * pageSize
                    return loadPage(&state)
                }
                return .none

            case let .pageResponse(.failure(error)):
                state.running.remove(.reloading)
                if state.phase.hasLoaded {
                    state.listFailure = .loading(error.userMessage)
                } else {
                    state.phase = .failed(error.userMessage, reason: error.loadFailure)
                }
                return .none

            case let .queryChanged(query):
                state.filter.query = query
                return .none

            case .searchSubmitted:
                return refilter(&state)

            case .refreshButtonTapped:
                state.details = [:]
                let openRows = state.expanded.sorted()
                return .merge([loadPage(&state)] + openRows.map { loadDetail(state, fileID: $0) })

            case let .zoneFilterChanged(zoneID):
                state.filter.zoneID = zoneID
                return refilter(&state)

            case let .stateFilterChanged(fileState):
                state.filter.state = fileState
                return refilter(&state)

            case let .sortChanged(sort):
                state.filter.sort = sort
                return refilter(&state)

            case .filtersReset:
                state.filter = VersionedFilesFilter(query: state.filter.query)
                return refilter(&state)

            case .previousPageButtonTapped:
                guard let page = state.page, page.hasPrevious else { return .none }
                state.expanded = []
                return loadPage(&state, at: max(0, page.offset - VersionedFilesPage.defaultPageSize))

            case .nextPageButtonTapped:
                guard let page = state.page, page.hasNext else { return .none }
                state.expanded = []
                return loadPage(&state, at: page.offset + VersionedFilesPage.defaultPageSize)

            case let .fileToggled(fileID):
                if state.expanded.contains(fileID) {
                    state.expanded.remove(fileID)
                    return .none
                }
                state.expanded.insert(fileID)
                guard state.details[fileID] == nil else { return .none }
                state.detailErrors[fileID] = nil
                return loadDetail(state, fileID: fileID)

            case let .detailResponse(fileID, .success(detail)):
                state.details[fileID] = detail
                state.detailErrors[fileID] = nil
                return .none

            case let .detailResponse(fileID, .failure(error)):
                state.detailErrors[fileID] = error.userMessage
                return .none

            case let .versionToggled(fileID, versionID):
                var chosen = state.chosen(fileID)
                if chosen.contains(versionID) {
                    chosen.remove(versionID)
                } else {
                    chosen.insert(versionID)
                }
                state.selection[fileID] = chosen.isEmpty ? nil : chosen
                return .none

            case let .deleteSelectedButtonTapped(fileID):
                let ids = (state.details[fileID]?.versions ?? []).map(\.id).filter { state.chosen(fileID).contains($0) }
                guard !ids.isEmpty, !state.isWorking else { return .none }
                state.confirmation = .selected(fileID: fileID, versionIDs: ids)
                return .none

            case let .deleteAllButtonTapped(fileID):
                guard let versions = state.details[fileID]?.versions, !versions.isEmpty,
                      !state.isWorking else { return .none }
                state.confirmation = .all(fileID: fileID, versionIDs: versions.map(\.id))
                return .none

            case .confirmationCancelled:
                state.confirmation = nil
                return .none

            case .confirmationConfirmed:
                guard let confirmation = state.confirmation else { return .none }
                state.confirmation = nil
                state.running.insert(.writing)
                state.listFailure = nil
                let fileID = confirmation.fileID
                let ids = confirmation.versionIDs
                let serverURL = state.serverURL
                let filesClient = filesClient
                return .api(
                    cancelID: CancelID.delete,
                    operation: { try await filesClient.deleteVersionsOfFile(serverURL, fileID, ids) },
                    response: { .deleteResponse(fileID: fileID, $0) },
                    animation: DSMotion.listDiff
                )

            case let .deleteResponse(fileID, .success(outcome)):
                state.running.remove(.writing)
                state.selection[fileID] = nil
                let effect: Effect<Action>
                if outcome.remaining > 0 {
                    // Both, in this order: the row's own counts come from the list and the versions
                    // under it from the history, and reloading one alone would show a row that says
                    // three versions above a list of none.
                    let reloadDetail = state.expanded.contains(fileID)
                    if !reloadDetail {
                        state.details[fileID] = nil
                    }
                    effect = .merge(
                        loadPage(&state),
                        reloadDetail ? loadDetail(state, fileID: fileID) : .none
                    )
                } else {
                    // A history with nothing left drops off the list, and may no longer exist to ask
                    // about, so it closes instead of being read again.
                    state.expanded.remove(fileID)
                    state.details[fileID] = nil
                    effect = loadPage(&state)
                }
                // After the reload starts, which clears the message line.
                if outcome.failed > 0 {
                    state.listFailure = .deleting(L10n.VersionedFiles.deleteFailed)
                }
                return effect

            case let .deleteResponse(_, .failure(error)):
                state.running.remove(.writing)
                state.listFailure = .deleting(error.userMessage)
                return .none
            }
        }
    }
}
