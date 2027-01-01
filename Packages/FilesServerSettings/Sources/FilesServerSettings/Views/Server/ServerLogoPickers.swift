import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import NXTSwiftUI
import PhotosUI
import SwiftUI

extension View {
    func serverLogoPickers(_ store: StoreOf<ServerDetailsFeature>) -> some View {
        modifier(ServerLogoPickers(store: store))
    }
}

private struct ServerLogoPickers: ViewModifier {
    @Bindable var store: StoreOf<ServerDetailsFeature>

    func body(content: Content) -> some View {
        content
        #if os(iOS)
            .fullScreenCover(isPresented: isShowing(.camera)) {
                PhotoCapturePicker { image in
                    store.send(.pickerClosed)
                    if let image {
                        store.send(.logoImageChosen(PickedLogoImage(image)))
                    }
                }
                .ignoresSafeArea()
            }
        #endif
            .photosPicker(isPresented: isShowing(.gallery), selection: $store.galleryItem, matching: .images)
            .dsAlert(isPresented: isShowing(.cameraDenied)) {
                DSAlertSheet(
                    icon: .camera,
                    title: L10n.ServerDetails.cameraDeniedTitle,
                    message: L10n.ServerDetails.cameraDeniedMessage,
                    confirmTitle: L10n.Common.openSettings,
                    dismissTitle: L10n.Dialog.notNow,
                    onConfirm: {
                        store.send(.pickerClosed)
                        #if os(iOS)
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        #endif
                    },
                    onDismiss: { store.send(.pickerClosed) }
                )
            }
    }

    private func isShowing(_ shown: ServerDetailsFeature.Picker) -> Binding<Bool> {
        .shown(store.picker == shown, onDismiss: { store.send(.pickerDismissed(shown)) })
    }
}
