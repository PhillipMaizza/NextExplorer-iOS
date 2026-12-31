import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SampleData
import SwiftUI

private enum Metrics {
    static let gridColumnWidth: CGFloat = .size72
    static let numericWidth: CGFloat = 84
    #if os(iOS)
        static let rowIcon: CGFloat = .size16
    #else
        static let rowIcon: CGFloat = .size12
    #endif
}

/// Permissions as a native Mac dialog: owner and group, the read, write and execute checkboxes
/// with the numeric mode, then Save, which applies whichever of the two changed.
package struct PermissionsDialog: View {
    @Bindable var store: StoreOf<PermissionsFeature>

    package init(store: StoreOf<PermissionsFeature>) {
        self.store = store
    }

    @Environment(\.dismiss) private var dismiss

    package var body: some View {
        FormSheet(
            title: L10n.Permissions.titleFor(store.item.name),
            confirmTitle: L10n.Common.save,
            isConfirmEnabled: store.isDirty,
            phase: FormSheetPhase(isWorking: store.saveStep.isBusy),
            errorMessage: store.actionError ?? store.phase.errorMessage,
            onRetry: store.permissions == nil && store.phase.errorMessage != nil
                ? { store.send(.retryButtonTapped) }
                : nil,
            layout: .stacked,
            onCancel: { dismiss() },
            onConfirm: { store.send(.saveButtonTapped) }
        ) {
            if store.permissions != nil || store.phase.errorMessage == nil {
                Group {
                    ownership
                    accessGrid
                    numericRow
                    if store.item.isDirectory {
                        Toggle(isOn: $store.recursive.sending(\.recursiveChanged)) {
                            rowLabel(L10n.Permissions.applyToEnclosed, icon: IconKit.folder)
                        }
                        .toggleStyle(.regularSwitch)
                    }
                }
                .redacted(reason: store.permissions == nil ? .placeholder : [])
                .disabled(store.permissions == nil)
            }
        }
        .task { store.send(.onAppear) }
    }

    private var accessGrid: some View {
        Grid(horizontalSpacing: .zero, verticalSpacing: .space16) {
            GridRow {
                Text(FilePermissions.symbolicString(from: store.grid))
                    .type(.body3(.semibold), style: .secondary)
                    .monospaced()
                    .frame(maxWidth: .infinity, alignment: .leading)
                ForEach(PermissionRight.allCases, id: \.self) { right in
                    Text(right.macTitle(isDirectory: store.item.isDirectory))
                        .type(.caption(.semibold), style: .secondary)
                        .frame(width: Metrics.gridColumnWidth)
                }
            }
            ForEach(PermissionScope.allCases, id: \.self) { scope in
                GridRow {
                    Text(scope.macTitle)
                        .type(.body2(.regular))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    ForEach(PermissionRight.allCases, id: \.self) { right in
                        Toggle(isOn: Binding(
                            get: { store.grid[scope]?.contains(right) ?? false },
                            set: { _ in store.send(.toggle(scope, right)) }
                        )) { EmptyView() }
                            .toggleStyle(.regularCheckbox)
                            .frame(width: Metrics.gridColumnWidth)
                            .accessibilityLabel(L10n.Common.pair(
                                scope.macTitle,
                                right.macTitle(isDirectory: store.item.isDirectory)
                            ))
                    }
                }
            }
        }
        .padding(.horizontal, .space16)
        .padding(.vertical, .space12)
        .regularGroupedRows()
    }

    private func rowLabel(_ title: String, icon: Image) -> some View {
        HStack(spacing: .space8) {
            icon.iconFrame(Metrics.rowIcon).foregroundStyle(Color.secondaryDS)
            Text(title).type(.body2(.regular))
        }
    }

    private var numericRow: some View {
        HStack {
            rowLabel(L10n.Permissions.numericLabel, icon: IconKit.number)
            Spacer()
            DSTextField(
                L10n.Permissions.numericLabel,
                text: $store.numericDraft.sending(\.numericChanged)
            )
            .keyboardType(.numberPad)
            .environment(\.hasOuterFieldLabel, true)
            .monospaced()
            .multilineTextAlignment(.center)
            .frame(width: Metrics.numericWidth)
        }
    }

    private var ownership: some View {
        VStack(alignment: .leading, spacing: .space4) {
            ownershipFields
            DSFieldError(message: store.ownershipError)
        }
    }

    private var ownershipFields: some View {
        HStack(spacing: .space12) {
            DialogField(L10n.Permissions.fieldOwner) {
                DSTextField(L10n.Permissions.fieldOwner, text: $store.ownerDraft.sending(\.ownerDraftChanged))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            DialogField(L10n.Permissions.fieldGroup) {
                DSTextField(L10n.Permissions.fieldGroup, text: $store.groupDraft.sending(\.groupDraftChanged))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
        }
    }
}

@MainActor
private func permissionsPreview(
    _ permissions: FilePermissions?,
    isDirectory: Bool = false,
    ownerDraft: String? = nil
) -> some View {
    let item = FileItem(
        name: isDirectory ? SampleName.projects : SampleName.reportPDF,
        path: "Files/Developer",
        dateModified: Date(),
        size: 1_024,
        kind: isDirectory ? FileItem.directoryKind : "pdf"
    )
    var state = PermissionsFeature.State(
        serverURL: SampleServer.cloudURL,
        item: item
    )
    if let permissions {
        state.permissions = permissions
        state.grid = permissions.grid
        state.numericDraft = permissions.octalString
        state.ownerDraft = permissions.owner
        state.groupDraft = permissions.group
    }
    if let ownerDraft {
        state.ownerDraft = ownerDraft
    }
    return PermissionsDialog(store: Store(initialState: state) { PermissionsFeature() } withDependencies: {
        $0.filesClient = .previewValue
    })
}

#Preview("File") {
    permissionsPreview(FilePermissions(
        path: SampleName.reportPDF,
        mode: 0o100_644,
        owner: "phillip",
        group: "staff",
        uid: 501,
        gid: 20,
        isDirectory: false
    ))
}

#Preview("Folder") {
    permissionsPreview(
        FilePermissions(
            path: SampleName.projects,
            mode: 0o40_755,
            owner: "phillip",
            group: "staff",
            uid: 501,
            gid: 20,
            isDirectory: true
        ),
        isDirectory: true
    )
}

#Preview("Invalid owner") {
    permissionsPreview(
        FilePermissions(
            path: SampleName.reportPDF,
            mode: 0o100_644,
            owner: "phillip",
            group: "staff",
            uid: 501,
            gid: 20,
            isDirectory: false
        ),
        ownerDraft: "-phillip"
    )
}

#Preview("Loading") {
    permissionsPreview(nil)
}
