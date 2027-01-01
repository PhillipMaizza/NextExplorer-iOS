import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesTrash
import Foundation
import Localization

extension BrowseTabFeature {
    static func navigation(toGoToPath path: String, metadata: FileMetadata?) -> Action {
        guard let metadata else {
            return .navigateToItem(folder: path, title: PersonalSpace.folderTitle(path), revealing: nil)
        }
        guard !metadata.isDirectory else {
            return .navigateToItem(
                folder: metadata.path,
                title: PersonalSpace.folderTitle(metadata.path),
                revealing: nil
            )
        }
        let folder = (metadata.path as NSString).deletingLastPathComponent
        return .navigateToItem(folder: folder, title: PersonalSpace.folderTitle(folder), revealing: metadata.path)
    }

    static func carryInspector(
        _ state: State,
        from old: VisibleInspector,
        to new: VisibleInspector,
        isBackAllowed: Bool
    ) -> Effect<Action> {
        #if os(macOS)
            guard old.isOpen, !new.isOpen else { return .none }
            var effects: [Effect<Action>] = []
            if let cameFrom = state.visibleFolder.items[id: old.directoryPath] {
                guard isBackAllowed else { return .none }
                effects.append(sendToVisibleFolder(state, .tableSelectionChanged([cameFrom.id])))
                effects.append(sendToVisibleFolder(state, .inspector(.infoButtonTapped(cameFrom))))
            } else if let entered = ([state.root] + Array(state.path))
                .lazy
                .compactMap({ $0.items[id: new.directoryPath] })
                .first
            {
                effects.append(sendToVisibleFolder(state, .inspector(.infoButtonTapped(entered))))
            }
            if new.screenID != nil, state.root.isInspectorOpen {
                effects.append(.send(.root(.inspector(.infoDismissed))))
            }
            for id in state.path.ids.dropLast() where state.path[id: id]?.isInspectorOpen == true {
                effects.append(.send(.path(.element(id: id, action: .inspector(.infoDismissed)))))
            }
            return .concatenate(effects)
        #else
            return .none
        #endif
    }

    static func sendToVisibleFolder(_ state: State, _ action: BrowseFeature.Action) -> Effect<Action> {
        if let id = state.path.ids.last {
            return .send(.path(.element(id: id, action: action)))
        }
        return .send(.root(action))
    }

    func askRootForFeatures(_ state: State) -> Effect<Action> {
        let serverURL = state.root.serverURL
        let filesClient = filesClient
        return .run { send in
            guard let features = try? await filesClient.serverFeatures(serverURL) else { return }
            await send(.root(.serverFeaturesResponse(features)))
        }
    }

    func goBackOneScreen(_ state: inout State) -> Effect<Action> {
        if state.trash != nil {
            state.trash = nil
            return .none
        }
        #if os(macOS)
            if let id = state.path.ids.last, state.path[id: id]?.isInspectorOpen == true,
               !state.inspectorLeftOpenPaths.contains(state.backDestinationPath)
            {
                let clock = clock
                return .run { send in
                    await send(
                        .path(.element(id: id, action: .inspector(.infoDismissed))),
                        animation: DSMotion.quickFade
                    )
                    try await clock.sleep(for: .seconds(DSMotion.quickFadeDuration))
                    await send(.inspectorClosedForBack(id))
                }
            }
        #endif
        if state.isAtReceivedShareRoot {
            state.goBack()
            return .send(.delegate(.openSharedWithMe))
        }
        state.goBack()
        return .none
    }

    func runCommand(_ command: FolderCommand, in state: State) -> Effect<Action> {
        switch command {
        case .cut:
            return Self.sendToVisibleFolder(state, .cutSelectionButtonTapped)
        case .copy:
            return Self.sendToVisibleFolder(state, .copySelectionButtonTapped)
        case let .paste(keepItemsAfterCopy):
            return Self.sendToVisibleFolder(state, .pasteButtonTapped(keepItemsAfterCopy: keepItemsAfterCopy))
        case .delete:
            return Self.sendToVisibleFolder(state, .deleteSelectionButtonTapped)
        case .selectAll:
            let folder = state.visibleFolder
            let selectAll = Self.sendToVisibleFolder(state, .selectAllButtonTapped)
            if folder.isSelecting {
                return selectAll
            }
            guard folder.canSelectItems else { return .none }
            return .concatenate(Self.sendToVisibleFolder(state, .selectModeToggled), selectAll)
        case .closeInspector:
            return Self.sendToVisibleFolder(state, .inspector(.infoDismissed))
        }
    }
}
