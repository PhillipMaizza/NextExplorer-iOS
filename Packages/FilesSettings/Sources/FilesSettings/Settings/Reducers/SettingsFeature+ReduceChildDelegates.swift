import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization
import NetworkClient
import ShareUploads
import TipJarFeature

extension SettingsFeature {
    func reduceChildDelegates(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .storage(.delegate(.allDownloadsRemoved)):
            .send(.delegate(.allDownloadsRemoved))

        case let .offline(.delegate(request)):
            .send(.delegate(.offline(request)))

        case .macCategorySelected, .categoryLeft, .selectionDiscardConfirmed, .selectionDiscardCancelled,
             .selectionSaveConfirmed, .leaveSaveConfirmed, .macWindowAppeared, .macWindowDisappeared,
             .discardPromptRequested, .licensesButtonTapped,
             .promptDismissed:
            reduceMacWindow(&state, action)

        case .serverInfo, .preferences, .storage, .offline, .security, .account, .admin:
            .none

        default:
            reduceTipJarButtonAndPagesChanged(&state, action)
        }
    }

    func reduceTipJarButtonAndPagesChanged(
        _ state: inout State,
        _ action: Action
    ) -> Effect<Action> {
        switch action {
        case .tipJarButtonTapped:
            state.tipJar = TipJarFeature.State()
            return .none

        case let .pagesChanged(pages):
            state.pages = pages
            return .none

        case .clientCertificateRequested:
            state.pages = [.serverInfo]
            return .concatenate(
                .send(.macCategorySelected(.accounts)),
                .send(.security(.clientCertificateButtonTapped))
            )

        case .serverCertificateRequested:
            state.pages = [.serverInfo]
            return .concatenate(
                .send(.macCategorySelected(.accounts)),
                .send(.serverInfo(.certificate(.checkButtonTapped)))
            )

        default:
            return reduceTipJar(&state, action)
        }
    }

    func reduceTipJar(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .tipJar(.presented(.delegate(.tipped))), .tipThanked:
            state.tipJar = nil
            state.tipToast = DSToastNotice(L10n.TipJar.toastThanks, after: state.tipToast)
            return .none

        case .tipJar:
            return .none

        case let .userChanged(user):
            state.user = user
            let changed = Effect<Action>.send(.admin(.userChanged(user)))
            guard state.windowOwnerAccountID == state.accountID else { return changed }
            return .merge(changed, open(state.visibleMacCategory, in: state))

        case .tipToastDismissed:
            state.tipToast = nil
            return .none

        default:
            return reduceOnAppear(&state, action)
        }
    }
}
