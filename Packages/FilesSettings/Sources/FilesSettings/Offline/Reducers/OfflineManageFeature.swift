import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import Foundation

/// Lists what the user has pinned for offline use, with each pinned root's size, and lets them remove
/// any one of them. Reads and mutates the offline store directly (no network); a removal emits a
/// delegate so Settings can refresh its offline size.
@Reducer
public struct OfflineManageFeature {
    @ObservableState
    public struct State: Equatable {
        public var usages: IdentifiedArrayOf<OfflinePinnedRootUsage> = []
        public var phase: DataPhase = .idle
        public var removal: OfflineRemovalRequest?

        public init() {}

        var totalBytes: Int64? {
            let roots = usages.map(\.root)
            let separate = usages.filter { roots.coveringRoot(of: $0.root.path) == nil }
            let measured = separate.compactMap(\.sizeBytes)
            return measured.count == separate.count ? measured.reduce(0, +) : nil
        }

        public var isEmpty: Bool {
            usages.isEmpty
        }

        /// Asks to remove the pinned items at `paths`; paths that are not listed are ignored.
        mutating func requestRemoval(of paths: [String]) {
            let listed = paths.compactMap { usages[id: $0] }
            guard !listed.isEmpty else { return }
            removal = OfflineRemovalRequest(
                paths: listed.map(\.root.path),
                names: listed.map { usage in
                    let name = (usage.root.path as NSString).lastPathComponent
                    return name.isEmpty ? usage.root.path : name
                }
            )
        }
    }

    public enum Action: Equatable, Sendable {
        case onAppear
        case usagesLoaded([OfflinePinnedRootUsage])
        case offlineRunPhaseChanged(OfflineDownloadProgress.Phase)
        /// Asks first: removing deletes the copy on this device.
        case removeButtonTapped(path: String)
        /// The Mac table removes several rows at once; one confirmation covers them all.
        case removeSelectionButtonTapped(paths: [String])
        case removeConfirmed
        case selectionRemoved(paths: [String])
        case removeCancelled
        case chooseFilesButtonTapped
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            /// The pinned set changed; Settings should reread its offline size.
            case changed
            case pickerRequested
        }
    }

    @Dependency(\.offlineFileStore) var offlineFileStore

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                let known = state.usages
                state.usages = IdentifiedArrayOf.firstWins(offlineFileStore.pinnedRoots().map { root in
                    known[id: root.path] ?? offlineFileStore.unmeasuredUsage(of: root)
                })
                state.phase = .loaded
                return load()

            case let .offlineRunPhaseChanged(phase):
                return phase.hasEnded ? load() : .none

            case let .usagesLoaded(usages):
                state.usages = IdentifiedArrayOf.firstWins(usages)
                state.phase = .loaded
                return .none

            case let .removeButtonTapped(path):
                state.requestRemoval(of: [path])
                return .none

            case let .removeSelectionButtonTapped(paths):
                state.requestRemoval(of: paths)
                return .none

            case .removeCancelled:
                state.removal = nil
                return .none

            case .removeConfirmed:
                guard let request = state.removal else { return .none }
                state.removal = nil
                return remove(request.paths, &state)

            case let .selectionRemoved(paths):
                return remove(paths, &state)

            case .chooseFilesButtonTapped:
                return .send(.delegate(.pickerRequested))

            case .delegate:
                return .none
            }
        }
    }

    private func remove(_ paths: [String], _ state: inout State) -> Effect<Action> {
        for path in paths {
            state.usages.remove(id: path)
        }
        let offlineFileStore = offlineFileStore
        // The change is announced once the roots are gone, so what refreshes reads the final state.
        return .concatenate(
            .cancel(id: CancelID.load),
            .run { send in
                paths.forEach(offlineFileStore.removeRoot)
                await send(.delegate(.changed))
            },
            load()
        )
    }

    private func load() -> Effect<Action> {
        let offlineFileStore = offlineFileStore
        return .run { send in
            // Sizing walks the slot directory, so keep it off the main actor.
            let usages = await Task.detached(priority: .userInitiated) { offlineFileStore.pinnedRootUsages() }.value
            await send(.usagesLoaded(usages))
        }
        .cancellable(id: CancelID.load, cancelInFlight: true)
    }

    private enum CancelID { case load }
}
