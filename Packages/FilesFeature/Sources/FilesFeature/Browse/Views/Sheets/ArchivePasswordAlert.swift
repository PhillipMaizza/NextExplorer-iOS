#if os(macOS) || os(iOS)
    import DesignSystem
    import Localization
    import SwiftUI

    struct ArchivePasswordAlert: View {
        let prompt: BrowseFeature.ArchivePasswordPrompt
        let isBusy: Bool
        let onSubmit: (String) -> Void
        let onCancel: () -> Void
        @State private var password = ""

        var body: some View {
            AlertDialog(
                icon: .lock,
                title: L10n.Browse.archivePasswordTitle,
                message: L10n.Browse.archivePasswordMessage,
                confirmTitle: L10n.Browse.actionExtract,
                isDestructive: false,
                confirmState: isBusy ? .loading : password.isEmpty ? .disabled : .ready,
                onConfirm: submit,
                onCancel: { onCancel() },
                accessory: {
                    VStack(alignment: .leading, spacing: .space12) {
                        DSSecureField(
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
            onSubmit(password)
        }
    }

    #if os(macOS)
        #Preview("Archive password, wrong") {
            ArchivePasswordAlert(
                prompt: BrowseFeature.ArchivePasswordPrompt(
                    item: browsePreviewItems[0],
                    destination: .newFolder,
                    invalidAttempts: 1
                ),
                isBusy: false,
                onSubmit: { _ in },
                onCancel: {}
            )
            .background(Color.regularCard)
        }
    #endif
#endif
