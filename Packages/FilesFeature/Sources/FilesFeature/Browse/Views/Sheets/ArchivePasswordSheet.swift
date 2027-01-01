#if os(iOS)
    import DesignSystem
    import Localization
    import SwiftUI

    private enum Metrics {
        static let contentSpacing: CGFloat = .space24
        static let fieldSpacing: CGFloat = .space8
        static let padding: CGFloat = .space24
    }

    struct ArchivePasswordSheet: View {
        let prompt: BrowseFeature.ArchivePasswordPrompt
        let isBusy: Bool
        let onSubmit: (String) -> Void
        let onCancel: () -> Void
        @State private var password = ""
        @FocusState private var isFocused: Bool

        var body: some View {
            DSDynamicHeightSheet {
                VStack(alignment: .leading, spacing: Metrics.contentSpacing) {
                    DSSheetHeader(
                        icon: IconKit.lock,
                        title: L10n.Browse.archivePasswordTitle,
                        closeAccessibilityLabel: L10n.Common.cancel,
                        onClose: { onCancel() }
                    )
                    Text(L10n.Browse.archivePasswordMessage)
                        .type(.body2(.regular), style: .secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading, spacing: Metrics.fieldSpacing) {
                        DSSecureField(
                            L10n.Browse.archivePasswordPlaceholder,
                            text: $password,
                            prompt: Text(L10n.Browse.archivePasswordPlaceholder)
                        )
                        .focused($isFocused)
                        .submitLabel(.go)
                        .onSubmit(submit)
                        if prompt.isInvalid {
                            DSNote(L10n.Browse.archivePasswordInvalid, kind: .error)
                                .transition(.opacity)
                        }
                    }
                    .animation(DSMotion.quickFade, value: prompt.invalidAttempts)
                    DSButton(L10n.Browse.actionExtract, style: .primary, isLoading: isBusy, action: submit)
                        .disabled(password.isEmpty)
                }
                .padding(Metrics.padding)
            }
            .task { isFocused = true }
            .onChange(of: prompt.invalidAttempts) { password = "" }
        }

        private func submit() {
            guard !password.isEmpty, !isBusy else { return }
            onSubmit(password)
        }
    }

    #Preview("Archive password, wrong") {
        Color.clear.sheet(isPresented: .constant(true)) {
            ArchivePasswordSheet(
                prompt: BrowseFeature.ArchivePasswordPrompt(
                    item: browsePreviewItems[0],
                    destination: .newFolder,
                    invalidAttempts: 1
                ),
                isBusy: false,
                onSubmit: { _ in },
                onCancel: {}
            )
        }
    }
#endif
