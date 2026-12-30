import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum ShareFormPage {
    case form
    case people
}

struct CreateShareLinkDialog: View {
    @Bindable var store: StoreOf<CreateShareLinkFeature>
    var onViewShares: (() -> Void)?
    @Environment(\.dismiss) private var dismiss
    @State private var page = ShareFormPage.form

    var body: some View {
        Group {
            if let created = store.createdShare {
                createdSheet(created)
            } else if page == .people {
                peoplePage
            } else {
                formSheet
            }
        }
        .task { store.send(.onAppear) }
    }

    private var peoplePage: some View {
        SharePeoplePage(
            users: Array(store.shareableUsers),
            selectedUserIDs: store.selectedUserIDs,
            usersPhase: store.usersPhase,
            onToggleUser: { store.send(.userToggled($0)) },
            onClose: { page = .form }
        )
    }

    private var formSheet: some View {
        FormSheet(
            title: L10n.CreateShare.title,
            confirmTitle: L10n.CreateShare.submit,
            isConfirmEnabled: store.isCreateEnabled,
            phase: FormSheetPhase(isWorking: store.isCreating),
            errorMessage: store.fieldError?.message ?? store.errorMessage ?? store.usersPhase.errorMessage,
            width: ShareFormMetrics.sheetWidth,
            layout: .stacked,
            onCancel: { dismiss() },
            onConfirm: { store.send(.createButtonTapped) }
        ) {
            ShareFormFields(
                itemName: store.itemName,
                isDirectory: store.isDirectory,
                label: $store.label.sending(\.labelChanged),
                accessChoice: $store.accessChoice.sending(\.accessChoiceChanged),
                permissions: $store.permissions.sending(\.permissionsChanged),
                target: $store.target.sending(\.targetChanged),
                users: Array(store.shareableUsers),
                selectedUserIDs: store.selectedUserIDs,
                usersPhase: store.usersPhase,
                onToggleUser: { store.send(.userToggled($0)) },
                onOpenPeople: { page = .people },
                isPasswordOn: $store.isPasswordEnabled.sending(\.passwordEnabledChanged),
                password: $store.password.sending(\.passwordChanged),
                hasSavedPassword: false,
                isExpiryOn: $store.isExpiryEnabled.sending(\.expiryEnabledChanged),
                expiresAt: $store.expiresAt.sending(\.expiresAtChanged),
                isWritable: store.isWritable
            )
        }
    }

    private func createdSheet(_ created: CreatedShare) -> some View {
        let directLink = store.directLink ?? created.directFileUrl
        let shareLink = store.shareLink ?? created.shareUrl
        return FormSheet(
            title: L10n.CreateShare.titleCreated,
            confirmTitle: L10n.Common.done,
            phase: .succeeded,
            cancelTitle: nil,
            secondaryTitle: onViewShares == nil ? nil : L10n.CreateShare.viewInShared,
            onSecondary: {
                dismiss()
                onViewShares?()
            },
            layout: .stacked,
            onCancel: { dismiss() },
            onConfirm: { dismiss() }
        ) {
            HStack(spacing: .space8) {
                CopyField(shareLink.absoluteString) { PlatformPasteboard.copy(shareLink.absoluteString) }
                ShareLink(item: shareLink) { IconKit.share }
                    .buttonStyle(.ds(.secondary))
                    .accessibilityLabel(L10n.Common.share)
            }
            ShareSettingsChips(share: created.share, expiryText: store.expiryChipText)
            DialogField(L10n.CreateShare.summarySharedWith) {
                ShareAudienceRow(target: created.share.sharingType, recipients: store.recipients)
            }
            if !created.share.directLinkChoices.isEmpty {
                DialogField(
                    created.share.isDirectory
                        ? L10n.CreateShare.directFolderLink
                        : L10n.CreateShare.directFileLink
                ) {
                    ShareDirectLinkRow(
                        share: created.share,
                        link: directLink,
                        mode: $store.directLinkMode.sending(\.directLinkModeChanged)
                    )
                }
            }
        }
    }
}

/// Edit Share as a native Mac dialog. The password can only be kept, changed or removed,
/// since its current value can't be read back.
public struct EditShareDialog: View {
    @Bindable var store: StoreOf<EditShareFeature>
    @Environment(\.dismiss) private var dismiss
    @State private var page = ShareFormPage.form

    public init(store: StoreOf<EditShareFeature>) {
        self.store = store
    }

    public var body: some View {
        Group {
            switch page {
            case .form: formSheet
            case .people: peoplePage
            }
        }
        .task { store.send(.task) }
    }

    private var peoplePage: some View {
        SharePeoplePage(
            users: Array(store.shareableUsers),
            selectedUserIDs: store.selectedUserIDs,
            usersPhase: store.usersPhase,
            onToggleUser: { store.send(.userToggled($0)) },
            onClose: { page = .form }
        )
    }

    private var formSheet: some View {
        FormSheet(
            title: L10n.EditShare.title,
            confirmTitle: L10n.EditShare.save,
            isConfirmEnabled: store.isSaveEnabled,
            phase: FormSheetPhase(isWorking: store.isSaving),
            errorMessage: store.fieldError?.message ?? store.errorMessage ?? store.usersPhase.errorMessage,
            width: ShareFormMetrics.sheetWidth,
            layout: .stacked,
            onCancel: { dismiss() },
            onConfirm: { store.send(.saveButtonTapped) }
        ) {
            ShareFormFields(
                itemName: store.share.itemName,
                isDirectory: store.share.isDirectory,
                location: store.share.itemLocation,
                label: $store.label.sending(\.labelChanged),
                accessChoice: $store.accessChoice.sending(\.accessChoiceChanged),
                permissions: $store.permissions.sending(\.permissionsChanged),
                target: $store.target.sending(\.targetChanged),
                users: Array(store.shareableUsers),
                selectedUserIDs: store.selectedUserIDs,
                usersPhase: store.usersPhase,
                onToggleUser: { store.send(.userToggled($0)) },
                onOpenPeople: { page = .people },
                isPasswordOn: $store.isPasswordEnabled.sending(\.wantsPasswordChanged),
                password: $store.newPassword.sending(\.newPasswordChanged),
                hasSavedPassword: store.share.hasPassword,
                isExpiryOn: $store.isExpiryEnabled.sending(\.expiryEnabledChanged),
                expiresAt: $store.expiresAt.sending(\.expiresAtChanged)
            ) {
                let link = store.share.shareLink(serverURL: store.serverURL)
                CopyField(link) { PlatformPasteboard.copy(link) }
            }
        }
    }
}

#Preview("Create") {
    CreateShareLinkDialog(store: Store(initialState: CreateShareLinkFeature.State(
        serverURL: sharedPreviewServerURL,
        itemName: "Electricity",
        itemPath: "Documents/Bills",
        isDirectory: true,
        now: .now
    )) { CreateShareLinkFeature() } withDependencies: { $0.filesClient = .previewValue })
}

#Preview("Created") {
    var state = CreateShareLinkFeature.State(
        serverURL: sharedPreviewServerURL,
        itemName: "Electricity",
        itemPath: "Documents/Bills",
        isDirectory: true,
        now: .now
    )
    let link = sharedPreviewServerURL.appending(path: "share/toks5")
    state.step = .created(CreatedShare(
        share: .previewCard(hasPassword: true, expiresAt: Date().addingTimeInterval(86_400 * 7)),
        shareUrl: link,
        directFileUrl: link.appending(path: "file")
    ))
    return CreateShareLinkDialog(store: Store(initialState: state) { CreateShareLinkFeature() })
}

#Preview("Edit") {
    EditShareDialog(store: Store(initialState: EditShareFeature.State(
        serverURL: sharedPreviewServerURL,
        share: .previewCard(hasPassword: true, expiresAt: Date().addingTimeInterval(86_400 * 7)),
        now: .now
    )) { EditShareFeature() } withDependencies: { $0.filesClient = .previewValue })
}
