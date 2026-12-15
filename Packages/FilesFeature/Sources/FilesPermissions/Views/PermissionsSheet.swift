import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Localization
import NetworkClient
import SampleData
import SwiftUI

private enum Constants {
    static let contentSpacing: CGFloat = .space24
    static let sectionSpacing: CGFloat = .space8
    static let horizontalPadding: CGFloat = .space24
    static let verticalPadding: CGFloat = .space24
    static let cardCornerRadius: CGFloat = .radiusCard
    static let cardPadding: CGFloat = .space12
    static let checkboxSize: CGFloat = .iconSmall
}

/// The "Permissions" sheet: `GET /api/permissions/*` to view, `POST /api/permissions/chmod`
/// and `/chown` to change. A 3×3 read/write/execute grid maps to the octal mode; owner and
/// group are free text (chown usually needs root, so a failure is shown, not hidden).
package struct PermissionsSheet: View {
    @Bindable var store: StoreOf<PermissionsFeature>

    package init(store: StoreOf<PermissionsFeature>) {
        self.store = store
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.isRegularLayout) private var isRegularLayout

    package var body: some View {
        if isRegularLayout {
            PermissionsDialog(store: store)
        } else {
            phoneBody
        }
    }

    private var phoneBody: some View {
        DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction) {
            VStack(alignment: .leading, spacing: Constants.contentSpacing) {
                DSSheetHeader(
                    icon: IconKit.lock,
                    title: store.item.name,
                    closeAccessibilityLabel: L10n.Common.close,
                    onClose: { dismiss() }
                )
                content
            }
            .padding(.horizontal, Constants.horizontalPadding)
            .padding(.vertical, Constants.verticalPadding)
        } footer: {
            if store.permissions != nil {
                footer
            }
        }
        .task { store.send(.onAppear) }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: Constants.contentSpacing) {
            if let loadError = store.phase.errorMessage {
                DSNote(loadError, kind: .error)
                DSButton(L10n.Common.retry, style: .secondary) {
                    store.send(.retryButtonTapped)
                }
            }

            if store.phase == .loading, store.permissions == nil {
                HStack {
                    Spacer()
                    DSSpinner()
                    Spacer()
                }
                .padding(.vertical, .space24)
            } else if store.permissions != nil {
                ownershipSection
                modeSection
            }
        }
    }

    // MARK: Footer

    private var footer: some View {
        DSSheetFooter {
            VStack(spacing: .space8) {
                if let actionError = store.actionError {
                    DSNote(actionError, kind: .error)
                }
                DSButton(
                    L10n.Permissions.applyOwnership,
                    style: .secondary,
                    isLoading: store.saveStep.isSavingOwnership
                ) {
                    store.send(.applyOwnershipButtonTapped)
                }
                .disabled(!store.isOwnershipDirty || store.saveStep.isSavingMode)

                DSButton(L10n.Permissions.applyPermissions, style: .primary, isLoading: store.saveStep.isSavingMode) {
                    store.send(.applyModeButtonTapped)
                }
                .disabled(!store.isModeDirty || store.saveStep.isSavingOwnership)
            }
        }
    }

    // MARK: Mode

    private var modeSection: some View {
        VStack(alignment: .leading, spacing: Constants.sectionSpacing) {
            DSFieldLabel(L10n.Permissions.sectionMode)

            VStack(alignment: .leading, spacing: .space12) {
                grid
                Divider()
                HStack {
                    Text(L10n.Permissions.numericLabel).type(.body3(.regular), style: .secondary)
                    Spacer()
                    Text(store.octalString)
                        .type(.body2(.bold), style: .primaryOnSurface)
                        .monospaced()
                }
                if store.item.isDirectory {
                    DSToggleRow(
                        title: L10n.Permissions.applyToEnclosed,
                        icon: IconKit.folderFill,
                        isOn: $store.recursive.sending(\.recursiveChanged)
                    )
                }
            }
            .padding(Constants.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Constants.cardCornerRadius).fill(Color.backgroundSecondary))
        }
    }

    private var grid: some View {
        Grid(alignment: .center, horizontalSpacing: .space8, verticalSpacing: .space16) {
            GridRow {
                Color.clear.frame(width: 0, height: 0).gridCellUnsizedAxes([.horizontal, .vertical])
                ForEach(Self.rights, id: \.0) { _, title in
                    Text(title)
                        .type(.caption(.semibold), style: .secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            ForEach(Self.scopes, id: \.0) { scope, title in
                GridRow {
                    Text(title)
                        .type(.body3(.regular), style: .primaryOnSurface)
                        .gridColumnAlignment(.leading)
                    ForEach(Self.rights, id: \.0) { right, _ in
                        checkbox(scope, right)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func checkbox(_ scope: PermissionScope, _ right: PermissionRight) -> some View {
        let isOn = store.grid[scope]?.contains(right) ?? false
        return Button {
            store.send(.toggle(scope, right))
        } label: {
            DSSelectionIndicator(isSelected: isOn, size: Constants.checkboxSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(DSPressableButtonStyle())
        .hapticFeedback(.selection, trigger: isOn)
    }

    // MARK: Ownership

    private var ownershipSection: some View {
        VStack(alignment: .leading, spacing: Constants.sectionSpacing) {
            DSFieldLabel(L10n.Permissions.sectionOwnership)

            VStack(alignment: .leading, spacing: .space4) {
                DSFieldLabel(L10n.Permissions.fieldOwner, uppercased: false)
                DSTextField(
                    L10n.Permissions.fieldOwner,
                    text: $store.ownerDraft.sending(\.ownerDraftChanged)
                )
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            }
            .environment(\.hasOuterFieldLabel, true)

            VStack(alignment: .leading, spacing: .space4) {
                DSFieldLabel(L10n.Permissions.fieldGroup, uppercased: false)
                DSTextField(
                    L10n.Permissions.fieldGroup,
                    text: $store.groupDraft.sending(\.groupDraftChanged)
                )
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .onSubmit { store.send(.applyOwnershipButtonTapped) }
            }
            .environment(\.hasOuterFieldLabel, true)

            if let error = store.ownershipError {
                DSNote(error, kind: .error)
            }
            Text(L10n.Permissions.ownershipNote).type(.body3(.regular), style: .tertiary)
        }
    }

    // MARK: Column/row labels

    private static var scopes: [(PermissionScope, String)] {
        PermissionScope.allCases.map { ($0, $0.title) }
    }

    private static var rights: [(PermissionRight, String)] {
        PermissionRight.allCases.map { ($0, $0.title) }
    }
}

// MARK: - Previews

private let previewServerURL = SampleServer.cloudURL

@MainActor
private func permissionsPreview(
    _ state: PermissionsFeature.State,
    configureClient: @Sendable (inout FilesClient) -> Void = { _ in }
) -> some View {
    var client = FilesClient.previewValue
    configureClient(&client)
    return Color.clear.sheet(isPresented: .constant(true)) {
        PermissionsSheet(
            store: Store(initialState: state) {
                PermissionsFeature()
            } withDependencies: {
                $0.filesClient = client
            }
        )
    }
}

private let previewFile = FileItem(
    name: SampleName.reportPDF,
    path: SampleName.documents,
    dateModified: Date(),
    size: 1_024,
    kind: "pdf"
)
private let previewFolder = FileItem(
    name: SampleName.projects,
    path: "",
    dateModified: Date(),
    size: 0,
    kind: FileItem.directoryKind
)

private func previewState(
    item: FileItem = previewFile,
    permissions: FilePermissions? = nil,
    actionError: String? = nil,
    ownerDraft: String? = nil
) -> PermissionsFeature.State {
    var state = PermissionsFeature.State(serverURL: previewServerURL, item: item)
    if let permissions {
        state.permissions = permissions
        state.grid = permissions.grid
        state.ownerDraft = permissions.owner
        state.groupDraft = permissions.group
    }
    state.actionError = actionError
    if let ownerDraft {
        state.ownerDraft = ownerDraft
    }
    return state
}

private let filePermissions = FilePermissions(
    path: "Documents/report.pdf", mode: 0o100_644, owner: "phillip", group: "staff", uid: 501, gid: 20,
    isDirectory: false
)
private let folderPermissions = FilePermissions(
    path: SampleName.projects, mode: 0o40_755, owner: "phillip", group: "staff", uid: 501, gid: 20, isDirectory: true
)

#Preview("File") {
    permissionsPreview(previewState(permissions: filePermissions)) {
        $0.fetchPermissions = { _, _ in filePermissions }
    }
}

#Preview("Directory") {
    permissionsPreview(previewState(item: previewFolder, permissions: folderPermissions)) {
        $0.fetchPermissions = { _, _ in folderPermissions }
    }
}

#Preview("Invalid owner") {
    permissionsPreview(previewState(permissions: filePermissions, ownerDraft: "-phillip")) {
        $0.fetchPermissions = { _, _ in filePermissions }
    }
}

#Preview("Load error") {
    permissionsPreview(previewState()) {
        $0.fetchPermissions = { _, _ in
            throw FilesClientError.serverMessage(
                statusCode: HTTPStatus.forbidden.rawValue,
                message: "You don't have access to this path."
            )
        }
    }
}

#Preview("Ownership denied") {
    permissionsPreview(
        previewState(
            permissions: filePermissions,
            actionError: "Permission denied. Changing ownership typically requires root/admin privileges."
        )
    ) {
        $0.fetchPermissions = { _, _ in filePermissions }
        $0.changeOwnership = { _, _, _, _ in
            throw FilesClientError.serverMessage(
                statusCode: HTTPStatus.forbidden.rawValue,
                message: "Permission denied. Changing ownership typically requires root/admin privileges."
            )
        }
    }
}
