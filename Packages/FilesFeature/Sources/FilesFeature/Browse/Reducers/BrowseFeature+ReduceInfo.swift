import ComposableArchitecture
import CoreModels
import FilesClient
import FilesPermissions
import Foundation
import Localization
import SwiftUI

extension BrowseFeature {
    func reduceInfo(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        #if os(iOS)
            case let .versionsButtonTapped(item):
                guard state.isVersionsEnabled, !item.isDirectory else { return .none }
                state.versionsItem = item
                return closeInfo()

            case .versionsClosed:
                state.versionsItem = nil
                return .none
        #endif

        case let .permissionsButtonTapped(item):
            guard state.actions(for: item).canEditPermissions else { return .none }
            state.permissions = PermissionsFeature.State(serverURL: state.serverURL, item: item)
            return .none

        case .permissions:
            return .none

        case let .inspector(.delegate(.tapped(item))):
            if state.isSearching, let hit = state.searchResults?[id: item.id] {
                return .send(.inspector(.sourceSet(.search(hit))))
            }
            return state.previewItem == nil ? .none : .send(.inspector(.sourceSet(.preview)))

        case .inspector(.delegate(.loadStarted)):
            return state.previewItem == nil ? .none : .send(.inspector(.sourceSet(.preview)))

        default:
            return reducePreviewClose(&state, action)
        }
    }

    func reducePreviewClose(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .previewDismissed:
            if state.hasOpenOfficeEditor {
                return .concatenate(
                    .send(.preview(.chromeReset)),
                    .send(.officeEditor(.presented(.closeButtonTapped)))
                )
            }
            state.officeEditor = nil
            return .send(.preview(.dismissed))

        case .officeEditor(.presented(.delegate(.closed))):
            guard let editor = state.officeEditor,
                  editor.sessionID != nil,
                  state.items[id: editor.item.id] != nil
            else { return .send(.previewDismissed) }
            return .merge(.send(.previewDismissed), load(&state))

        case .officeEditor(.presented(.delegate(.unavailableOffline))):
            state.officeEditor = nil
            state.toast.raise(.warning(L10n.OfficeEditor.offlineCopy))
            return .send(.preview(.reloadRequested))

        case .preview(.delegate(.dismissRequested)):
            return .send(.previewDismissed)

        case let .preview(.delegate(.saveRequested(text))):
            guard let item = state.previewItem, state.actions(for: item).canEditText else { return .none }
            return .send(.preview(.textSaveConfirmed(text)))

        case let .preview(.delegate(.saved(path, dateModified, size))):
            if let saved = state.items[id: path] {
                state.items[id: path] = saved.changing(dateModified: dateModified, size: size)
            }
            return .none

        case let .preview(.delegate(.saveFailed(message))):
            state.fileActionErrorMessage = message
            return .none

        default:
            return .none
        }
    }
}
