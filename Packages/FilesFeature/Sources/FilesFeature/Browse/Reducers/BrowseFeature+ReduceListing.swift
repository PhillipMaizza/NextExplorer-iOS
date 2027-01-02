import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Foundation
import Localization
import SwiftUI

extension BrowseFeature {
    /// Loading a folder, its offline copy and the listing responses.
    func reduceListing(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .onAppear:
            // Guard on the phase, not `items.isEmpty`: a folder that is genuinely empty
            // would otherwise refetch on every return to it. A failed load stays put too
            // (retry is the refresh button), so only `.idle` triggers a fetch.
            guard state.phase == .idle else { return .none }
            return load(&state)

        case .failureDetailsButtonTapped:
            state.failureDetails.toggle()
            return .none

        case .refreshButtonTapped:
            return .merge(load(&state), refreshSearch(state))

        case .offlineAvailabilityRequested:
            return offlineAvailabilityEffect(&state)

        default:
            return reduceOfflineRemoval(&state, action)
        }
    }

    private func unpins(_ paths: [String], _ state: inout State) -> Effect<Action> {
        let unpinRequests = paths.map { Effect<Action>.send(.delegate(.tab(.offlineUnpinRequested(path: $0)))) }
        let search: [Effect<Action>] = state.searchOnDeviceIDs.isEmpty
            ? []
            : [.send(.search(.onDeviceTakenOff(paths: paths)))]
        return .merge(search + unpinRequests)
    }

    func reduceOfflineRemoval(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .offline(.delegate(.keptFolderEmptied(paths))):
            // The folder on screen came off with its last items: back to where it was opened from.
            return .concatenate(
                unpins(paths, &state),
                .send(.delegate(.keptFolderEmptied(removedPaths: paths)))
            )

        case let .offline(.delegate(.takenOff(paths))):
            let unpins = unpins(paths, &state)
            if state.isKeptOffline {
                Self.dropTakenOff(paths, keeping: state.offlineItemIDs, from: &state)
                return .merge(listingChanged(state), unpins)
            }
            return unpins

        case let .keptItemsRemoved(paths):
            guard state.isKeptOffline else { return .none }
            Self.dropTakenOff(
                paths,
                keeping: state.offlineItemIDs.filter { !Self.isTakenOff($0, by: paths) },
                from: &state
            )
            return .merge(listingChanged(state), .send(.offline(.keptItemsRemoved(paths: paths))))

        default:
            return reduceOfflineToggle(&state, action)
        }
    }

    func reduceOfflineToggle(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .offlineToggleButtonTapped(item):
            if state.offlineItemIDs.contains(item.id) || state.searchOnDeviceIDs.contains(item.id) {
                return .send(.offline(.removalRequested(offlineRemoval(of: [item], state: state))))
            }
            guard state.actions(for: item).canKeepOffline else { return .none }
            let markOnDevice: Effect<Action> = state.searchHit(id: item.id) != nil
                ? .send(.search(.onDeviceMarked(item.id)))
                : .none
            return .concatenate(
                markOnDevice,
                .send(.offline(.kept([item.id], isPinned: true))),
                .send(.delegate(.tab(.offlinePinRequested([item]))))
            )

        default:
            return reduceItemsResponse(&state, action)
        }
    }

    func reduceItemsResponse(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .itemsResponse(.success(result)):
            state.phase = .loaded
            state.dataSource = .live
            state.refreshFailure = nil
            state.isShowingCachePaint = false
            state.items = IdentifiedArrayOf.firstWins(FileItem.sortedAlphabetically(result.items))
            state.access = Self.shownAccess(result.access, isNarrowed: state.isKeptOffline)
            state.shareName = result.shareInfo?.name
            let isShareRoot = PersonalSpace.receivedShareRoot(of: state.directoryPath) == state.directoryPath
            if isShareRoot, let shareName = state.shareName {
                state.title = shareName
            }
            return .merge(
                listingChanged(state),
                recheckArrivals(&state),
                offlineAvailabilityEffect(&state),
                folderSizesAfterListing(state),
                prefetch(
                    serverURL: state.serverURL,
                    paths: result.items.filter(\.isDirectory).map(\.id),
                    scope: state.cacheScope,
                    preferred: state.favoritePaths,
                    shouldIncludePinnedRoots: true,
                    limit: Constants.maxPrefetchedFolders,
                    cancelID: state.cancelID(.prefetchChildren)
                )
            )

        default:
            return reduceItemsResponseFailure(&state, action)
        }
    }

    func reduceItemsResponseFailure(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .itemsResponse(.failure(error)):
            state.listingFailure = ListingFailure(error)
            guard error == .offline || state.listingFailure?.shouldKeepSavedCopy == true else {
                return failItemsLoad(&state, error)
            }
            let directoryCacheStore = directoryCacheStore.bound(to: state.cacheScope)
            let offlineFileStore = offlineFileStore.pinned(to: state.cacheScope)
            let serverURL = state.serverURL
            let directoryPath = state.directoryPath
            return .run { send in
                // The saved copy plus whatever is kept on the device, so nothing kept goes missing
                // from a saved copy older than the download.
                let roots = offlineFileStore.pinnedRoots()
                let cached = CachedDirectory.merging(
                    saved: directoryCacheStore.read(serverURL: serverURL, path: directoryPath),
                    kept: offlineFileStore.listing(directoryPath)?.keeping(roots.keeps)
                )
                await send(.offlineListingResolved(cached, error))
            }
            .cancellable(id: state.cancelID(.load))

        default:
            return reduceResolvedListings(&state, action)
        }
    }

    func reduceResolvedListings(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .offlineListingResolved(cached, error):
            // Offline (server unreachable) with a copy to show: keep it on screen under the
            // "saved copy" banner rather than a blocking error overlay. Prefer the disk copy for its
            // fetched at stamp; otherwise keep whatever the cache first paint (or a prior load this
            // session) already put in `state.items`. Only a real server error, or offline with
            // nothing cached, falls through to the error path.
            state.isShowingCachePaint = false
            state.refreshFailure = nil
            if let cached {
                state.phase = .loaded
                state.items = IdentifiedArrayOf.firstWins(FileItem.sortedAlphabetically(cached.items))
                state.access = Self.shownAccess(cached.access, isNarrowed: true)
                state.dataSource = .cached(fetchedAt: cached.fetchedAt)
                return .merge(listingChanged(state), offlineAvailabilityEffect(&state))
            } else if !state.items.isEmpty {
                state.phase = .loaded
                state.access = state.access.map { Self.shownAccess($0, isNarrowed: true) }
                state.dataSource = .cached(fetchedAt: date.now)
                return offlineAvailabilityEffect(&state)
            }
            return failItemsLoad(&state, error)

        case let .keptListingResolved(kept):
            // No kept listing for this folder (not downloaded yet): ask the server like any screen.
            guard let kept else { return load(&state, fromDevice: false) }
            state.phase = .loaded
            state.refreshFailure = nil
            state.isShowingCachePaint = false
            state.items = IdentifiedArrayOf.firstWins(FileItem.sortedAlphabetically(kept.items))
            state.access = Self.shownAccess(kept.access, isNarrowed: true)
            return .merge(listingChanged(state), offlineAvailabilityEffect(&state))

        default:
            return reduceCachedListingPaint(&state, action)
        }
    }

    func reduceCachedListingPaint(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .cachedListingPainted(cached):
            guard state.phase == .loading, state.items.isEmpty else { return .none }
            state.items = IdentifiedArrayOf.firstWins(FileItem.sortedAlphabetically(cached.items))
            state.access = Self.shownAccess(cached.access, isNarrowed: state.isKeptOffline)
            state.isShowingCachePaint = true
            return listingChanged(state)

        default:
            return reduceServerFeatures(&state, action)
        }
    }

    func reduceServerFeatures(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .serverFeaturesResponse(features):
            applyServerFeatures(&state, features)

        default:
            reduceSpaceShortcuts(&state, action)
        }
    }

    func reduceSpaceShortcuts(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .personalSpaceButtonTapped:
            return .send(.delegate(.openPath(path: PersonalSpace.rootPath, title: L10n.Browse.myFiles)))

        case .trashButtonTapped:
            if case .movedToTrash = state.toast.kind {
                state.toast.dismiss()
            }
            return .send(.delegate(.openTrashButtonTapped))

        case let .favoritesRemoved(paths):
            state.favoritePaths.subtract(paths)
            return .none

        case let .favoritesResponse(favorites):
            state.favoritePaths = Set(favorites.map(\.path))
            state.hasLoadedFavorites = true
            // Browse is the default tab, so its favorites load doubles as a launch time
            // "keep the folders you care about ready offline" pass.
            return prefetch(
                serverURL: state.serverURL,
                paths: Self.favoriteFolderPaths(favorites, knownItems: state.items),
                scope: state.cacheScope,
                limit: Constants.maxPrefetchedFavorites,
                cancelID: state.cancelID(.prefetchFavorites)
            )

        default:
            return .none
        }
    }

    func applyServerFeatures(_ state: inout State, _ features: ServerFeatures) -> Effect<Action> {
        state.adoptServerFeatures(features)
        let archiveExtensions = state.archiveExtensions
        let jsonCacheStore = jsonCacheStore
        let serverURL = state.serverURL
        let cacheScope = state.cacheScope
        return .merge(
            .send(.delegate(.serverFeaturesLoaded(features))),
            .run { _ in
                func save(_ namespace: String, _ value: some Encodable) {
                    ListCache.save(jsonCacheStore, namespace, serverURL: serverURL, scope: cacheScope, value: value)
                }
                save(Self.personalSpaceCacheNamespace, features.isPersonalEnabled)
                save(Self.userVolumesCacheNamespace, features.isUserVolumesEnabled)
                save(Self.versionsCacheNamespace, features.isVersionsEnabled)
                save(Self.archiveExtensionsCacheNamespace, archiveExtensions)
                save(Self.officeExtensionsCacheNamespace, features.officeExtensions)
            },
            .send(.folderSizes(.modeAdopted(features.folderSizeMode, state.folderSizeListing)))
        )
    }
}
