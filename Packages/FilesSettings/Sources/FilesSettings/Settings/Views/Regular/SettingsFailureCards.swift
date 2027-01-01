import ComposableArchitecture
import DesignSystem
import FilesServerSettings
import Localization
import SwiftUI

struct SettingsFailureCards: ViewModifier {
    let store: StoreOf<SettingsFeature>
    @Environment(\.isRegularLayout) private var isRegularLayout

    func body(content: Content) -> some View {
        content
            .dsToast(.presented(isRegularLayout ? saveFailure : nil) {
                store.send(.admin(.saveFailureDismissed))
            })
            .dsToast(.presented(isRegularLayout ? tokenFailure : nil) {
                store.send(.security(.apiTokens(.presented(.changeFailureDismissed))))
            })
            .dsToast(.presented(isRegularLayout ? userFailure : nil) {
                sendToUser(.failureDismissed)
            })
    }

    private var saveFailure: DSToastMessage? {
        store.admin.saveFailure.map { failure in
            .failure(
                failure.message,
                actionTitle: failure.retry == nil ? nil : L10n.Common.retry,
                id: failure.message,
                action: failure.retry.map { retry in { store.send(.admin(retry)) } }
            )
        }
    }

    private var tokenFailure: DSToastMessage? {
        store.security.apiTokens?.changeFailure.map { message in
            .failure(message, actionTitle: L10n.Common.retry, id: message) {
                store.send(.security(.apiTokens(.presented(.retryChangeButtonTapped))))
            }
        }
    }

    private var userFailure: DSToastMessage? {
        store.admin.userManagement?.actionFailure.map { failure in
            .failure(
                failure.title,
                detail: failure.reason,
                actionTitle: failure.retry == nil ? nil : L10n.Common.retry,
                id: failure.title + failure.reason,
                action: failure.retry.map { retry in { sendToUser(retry) } }
            )
        }
    }

    private func sendToUser(_ action: UserDetailFeature.Action) {
        store.send(.admin(.userManagement(.presented(.detail(.presented(action))))))
    }
}

#Preview("Nothing failed") {
    Color.regularCard
        .modifier(SettingsFailureCards(store: Store(initialState: .preview) { SettingsFeature() }))
}
