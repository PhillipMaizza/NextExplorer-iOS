#if os(macOS) || os(iOS)
    import ComposableArchitecture
    import DesignSystem
    import Localization
    import SwiftUI

    struct ArchivePasswordAlert: View {
        let store: StoreOf<BrowseFeature>
        let prompt: BrowseFeature.ArchivePasswordPrompt
        @State private var password = ""

        private var isBusy: Bool {
            store.isPerformingFileAction
        }

        var body: some View {
            AlertDialog(
                icon: .lock,
                title: L10n.Browse.archivePasswordTitle,
                message: L10n.Browse.archivePasswordMessage,
                confirmTitle: L10n.Browse.actionExtract,
                isDestructive: false,
                isConfirmLoading: isBusy,
                isConfirmDisabled: password.isEmpty,
                onConfirm: submit,
                onCancel: { store.send(.archivePasswordCancelled) },
                accessory: {
                    VStack(alignment: .leading, spacing: .space4) {
                        RegularSecureField(
                            L10n.Browse.archivePasswordPlaceholder,
                            text: $password,
                            prompt: Text(L10n.Browse.archivePasswordPlaceholder),
                            isInvalid: prompt.isInvalid
                        )
                        .onSubmit(submit)
                        if prompt.isInvalid {
                            DSNote(L10n.Browse.archivePasswordInvalid, kind: .error)
                        }
                    }
                }
            )
            .quietDismiss()
            .onChange(of: prompt.invalidAttempts) { password = "" }
        }

        private func submit() {
            guard !password.isEmpty, !isBusy else { return }
            store.send(.archivePasswordSubmitted(password))
        }
    }

    #if os(macOS)
        #Preview("Archive password, wrong") {
            ArchivePasswordAlert(
                store: Store(initialState: .preview(items: browsePreviewItems)) { BrowseFeature() },
                prompt: BrowseFeature.ArchivePasswordPrompt(
                    item: browsePreviewItems[0],
                    destination: .newFolder,
                    invalidAttempts: 1
                )
            )
            .background(Color.macCard)
        }
    #endif
#endif
