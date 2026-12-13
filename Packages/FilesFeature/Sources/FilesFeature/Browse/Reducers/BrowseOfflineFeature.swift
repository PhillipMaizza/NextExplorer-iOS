import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSettings
import FilesSupport
import Foundation

@Reducer
public struct BrowseOfflineFeature {
    public struct State: Equatable, Sendable {
        var offlineItemIDs: Set<String> = []
        var offlinePinnedItemIDs: Set<String> = []
        var offlineRemoval: OfflineRemovalRequest?
        let cacheScope: String
        let directoryPath: String
        var previewHitID: FileItem.ID?

        init(cacheScope: String, directoryPath: String, pinned: Set<String> = []) {
            self.cacheScope = cacheScope
            self.directoryPath = directoryPath
            offlineItemIDs = pinned
            offlinePinnedItemIDs = pinned
        }
    }

    public enum Action: Equatable, Sendable {
        case availabilityRequested([FileItem])
        case offlineAvailabilityComputed(all: Set<String>, pinned: Set<String>)
        case previewHitChanged(FileItem.ID?)
        case kept(Set<String>, isPinned: Bool)
        case keptItemsRemoved(paths: [String])
        case removalRequested(OfflineRemovalRequest?)
        case offlineRemovalConfirmed
        case offlineRemovalCancelled
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case takenOff(paths: [String])
            case keptFolderEmptied(paths: [String])
        }
    }

    @Dependency(\.offlineFileStore) var offlineFileStore

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce(reduceOffline)
    }

    /// Recomputes which of `items` are available offline, off the main actor (a per item disk
    /// `stat`, too much for a large listing on the main thread), then commits the ids. An item
    /// counts as available when it is a pinned root or sits under one, or a file has a stored copy.
    /// `pinned` is the part the user pinned directly.
    func availability(of items: [FileItem], _ state: inout State) -> Effect<Action> {
        guard !items.isEmpty else {
            state.offlineItemIDs = []
            state.offlinePinnedItemIDs = []
            return .none
        }
        // A detached task drops the account pinned on this task, so the store is bound to it here.
        let offlineFileStore = offlineFileStore.pinned(to: state.cacheScope)
        return .run { send in
            let (all, pinned) = await Task.detached(priority: .utility) {
                OfflineAvailability.classify(
                    items,
                    roots: offlineFileStore.pinnedRoots(),
                    id: \.id,
                    isDirectory: \.isDirectory,
                    hasCopy: { offlineFileStore.localURL($0) != nil }
                )
            }.value
            await send(.offlineAvailabilityComputed(all: all, pinned: pinned))
        }
        .cancellable(id: state.cancelID, cancelInFlight: true)
    }

    func reduceOffline(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .availabilityRequested(items):
            return availability(of: items, &state)

        case let .offlineAvailabilityComputed(all, pinned):
            // A search hit open in the preview is not in the listing this was worked out from:
            // its marks stay, or its preview would offer to keep a file that already is.
            var all = all
            var pinned = pinned
            if let hit = state.previewHitID {
                if state.offlineItemIDs.contains(hit) {
                    all.insert(hit)
                }
                if state.offlinePinnedItemIDs.contains(hit) {
                    pinned.insert(hit)
                }
            }
            state.offlineItemIDs = all
            state.offlinePinnedItemIDs = pinned
            return .none

        case let .previewHitChanged(id):
            state.previewHitID = id
            return .none

        case let .kept(ids, isPinned):
            state.offlineItemIDs.formUnion(ids)
            if isPinned {
                state.offlinePinnedItemIDs.formUnion(ids)
            }
            return .none

        case let .keptItemsRemoved(paths):
            state.offlineItemIDs = state.offlineItemIDs.filter { !BrowseFeature.isTakenOff($0, by: paths) }
            state.offlinePinnedItemIDs = state.offlinePinnedItemIDs.filter { !BrowseFeature.isTakenOff($0, by: paths) }
            return .none

        default:
            return reduceRemoval(&state, action)
        }
    }

    func reduceRemoval(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .removalRequested(request):
            state.offlineRemoval = request
            return .none

        case .offlineRemovalCancelled:
            state.offlineRemoval = nil
            return .none

        case .offlineRemovalConfirmed:
            guard let request = state.offlineRemoval else { return .none }
            state.offlineRemoval = nil
            state.offlineItemIDs.subtract(request.paths)
            state.offlinePinnedItemIDs.subtract(request.paths)
            // A removed folder takes the files kept through it off the device too, except one
            // pinned on its own, which stays.
            state.offlineItemIDs = state.offlineItemIDs.filter { id in
                state.offlinePinnedItemIDs.contains(id) || !request.paths.contains { id.hasPrefix($0 + "/") }
            }
            return request.emptiedFolderName == nil
                ? .send(.delegate(.takenOff(paths: request.paths)))
                : .send(.delegate(.keptFolderEmptied(paths: request.paths)))

        case .availabilityRequested, .offlineAvailabilityComputed, .previewHitChanged, .kept, .keptItemsRemoved,
             .delegate:
            return .none
        }
    }
}

extension BrowseOfflineFeature.State {
    var cancelID: BrowseFeature.ScreenCancelID {
        BrowseFeature.ScreenCancelID(directoryPath: directoryPath, id: .offlineAvailability)
    }
}
