import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

enum ShareFormMetrics {
    static let sheetWidth: CGFloat = 760
    static let columnSpacing: CGFloat = .space24
}

/// The fields Create Share Link and Edit Share have in common, stacked in a `FormSheet`:
/// what is shared, its label, access, who can open it, password and expiry.
struct ShareFormFields<Link: View>: View {
    let itemName: String
    let isDirectory: Bool
    let location: String
    let label: Binding<String>
    let accessChoice: Binding<ShareAccessChoice>
    let permissions: Binding<SharePermissions>
    let target: Binding<ShareTarget>
    let users: [User]
    let selectedUserIDs: Set<User.ID>
    let usersPhase: DataPhase
    let onRetryUsers: () -> Void
    let onToggleUser: (User.ID) -> Void
    let isPasswordOn: Binding<Bool>
    let password: Binding<String>
    let hasSavedPassword: Bool
    let isExpiryOn: Binding<Bool>
    let expiresAt: Binding<Date>
    var isWritable = true
    @ViewBuilder var link: () -> Link

    var body: some View {
        SheetSubject(name: itemName, isDirectory: isDirectory, location: location, label: label)
        link()
        HStack(alignment: .top, spacing: ShareFormMetrics.columnSpacing) {
            ShareAccessField(
                isDirectory: isDirectory,
                isWritable: isWritable,
                choice: accessChoice,
                permissions: permissions
            )
            .frame(maxWidth: .infinity, alignment: .topLeading)
            VStack(alignment: .leading, spacing: FormSheetMetrics.spacing) {
                DialogField(L10n.CreateShare.sectionWhoCanAccess) {
                    DSSegmentedControl(
                        L10n.CreateShare.sectionWhoCanAccess,
                        options: ShareTarget.allCases,
                        selection: target,
                        isFullWidth: true
                    ) { $0.title }
                    Text(target.wrappedValue.hint)
                        .type(.caption(.regular), style: .secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .animation(nil, value: target.wrappedValue)
                }
                VStack(alignment: .leading, spacing: FormSheetMetrics.spacing) {
                    #if os(macOS)
                        if target.wrappedValue == .users {
                            ShareUserSearch(
                                users: users,
                                selectedUserIDs: selectedUserIDs,
                                usersPhase: usersPhase,
                                onRetry: onRetryUsers,
                                onToggleUser: onToggleUser
                            )
                        }
                    #endif
                    FormGroup {
                        #if os(iOS)
                            if target.wrappedValue == .users {
                                SharePeopleCardRow(
                                    users: users,
                                    selectedUserIDs: selectedUserIDs,
                                    usersPhase: usersPhase,
                                    onRetry: onRetryUsers,
                                    onToggleUser: onToggleUser
                                )
                                .padding(.horizontal, .space16)
                                .padding(.vertical, .space12)
                            }
                        #endif
                        ShareVersionsOptions(permissions: permissions)
                        passwordOption
                        ToggleOption(L10n.CreateShare.fieldExpires, isDetailTrailing: true, isOn: isExpiryOn) {
                            DatePopup(L10n.CreateShare.fieldExpires, date: expiresAt, in: Date()...)
                        }
                    }
                }
                .animation(nil, value: target.wrappedValue)
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }

    private var passwordOption: some View {
        let isAvailable = target.wrappedValue == .anyone
        return ToggleOption(
            L10n.CreateShare.togglePasswordProtect,
            subtitle: isAvailable ? nil : L10n.CreateShare.passwordNeedsLink,
            isOn: isAvailable ? isPasswordOn : .constant(false)
        ) {
            VStack(alignment: .leading, spacing: .space8) {
                DSSecureField(L10n.Common.password, text: password, prompt: Text(L10n.Common.password))
                    .textContentType(.newPassword)
                if hasSavedPassword {
                    DSNote(L10n.EditShare.passwordKeepHint, kind: .info)
                }
            }
        }
        .disabled(!isAvailable)
        .dsDimmed(!isAvailable)
    }
}

extension ShareFormFields where Link == EmptyView {
    init(
        itemName: String,
        isDirectory: Bool,
        location: String = "",
        label: Binding<String>,
        accessChoice: Binding<ShareAccessChoice>,
        permissions: Binding<SharePermissions>,
        target: Binding<ShareTarget>,
        users: [User],
        selectedUserIDs: Set<User.ID>,
        usersPhase: DataPhase,
        onRetryUsers: @escaping () -> Void,
        onToggleUser: @escaping (User.ID) -> Void,
        isPasswordOn: Binding<Bool>,
        password: Binding<String>,
        hasSavedPassword: Bool,
        isExpiryOn: Binding<Bool>,
        expiresAt: Binding<Date>,
        isWritable: Bool = true
    ) {
        self.init(
            itemName: itemName,
            isDirectory: isDirectory,
            location: location,
            label: label,
            accessChoice: accessChoice,
            permissions: permissions,
            target: target,
            users: users,
            selectedUserIDs: selectedUserIDs,
            usersPhase: usersPhase,
            onRetryUsers: onRetryUsers,
            onToggleUser: onToggleUser,
            isPasswordOn: isPasswordOn,
            password: password,
            hasSavedPassword: hasSavedPassword,
            isExpiryOn: isExpiryOn,
            expiresAt: expiresAt,
            isWritable: isWritable
        ) { EmptyView() }
    }
}

@MainActor
private func shareFieldsPreview(target: ShareTarget, usersPhase: DataPhase = .loaded) -> some View {
    VStack(alignment: .leading, spacing: .space16) {
        ShareFormFields(
            itemName: "Electricity",
            isDirectory: true,
            location: "Documents/Bills",
            label: .constant(""),
            accessChoice: .constant(.canDownload),
            permissions: .constant(SharePermissions()),
            target: .constant(target),
            users: User.previewManagedUsers,
            selectedUserIDs: [],
            usersPhase: usersPhase,
            onRetryUsers: {},
            onToggleUser: { _ in },
            isPasswordOn: .constant(true),
            password: .constant(""),
            hasSavedPassword: true,
            isExpiryOn: .constant(false),
            expiresAt: .constant(Date())
        )
    }
    .padding(.space24)
    .frame(width: ShareFormMetrics.sheetWidth)
    .background(Color.regularCard)
}

#Preview("Anyone") {
    shareFieldsPreview(target: .anyone)
}

#Preview("Users") {
    shareFieldsPreview(target: .users)
}

#Preview("Users loading") {
    shareFieldsPreview(target: .users, usersPhase: .loading)
}
