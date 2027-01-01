import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Localization
import NXTSwiftUI
import SwiftUI

private typealias Metrics = UserDetailMetrics

/// Assign or edit a user volume: label, access mode, and (for a new volume) a drill down
/// admin directory picker. Presented from `UserDetailView`'s Volumes tab.
struct VolumeAssignSheet: View {
    @Bindable var store: StoreOf<UserVolumesFeature>
    @Environment(\.dismiss) private var dismiss

    private var sheet: UserVolumesFeature.VolumeSheetState? {
        store.sheet
    }

    var body: some View {
        DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction) {
            VStack(alignment: .leading, spacing: Metrics.volumeSheetSpacing) {
                DSSheetHeader(
                    icon: IconKit.drive,
                    title: sheet?.isEditing == true
                        ? L10n.UserDetail.volumeSheetTitleEdit
                        : L10n.UserDetail.volumeSheetTitleNew,
                    closeAccessibilityLabel: L10n.Common.close,
                    onClose: { dismiss() }
                )

                if let sheet {
                    if let error = sheet.errorMessage {
                        DSNote(error, kind: .error)
                    }

                    VStack(alignment: .leading, spacing: .space4) {
                        DSFieldLabel(L10n.UserDetail.volumeSheetDirectory)
                        if sheet.isEditing {
                            Text(sheet.selectedPath)
                                .type(.body2(.regular))
                                .foregroundStyle(Color.secondaryDS)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .leftToRightText()
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text(L10n.UserDetail.volumeEditFolderHint)
                                .type(.body3(.regular), style: .tertiary)
                        } else {
                            directoryBrowser(selectedPath: sheet.selectedPath)
                            if let error = sheet.pathError {
                                DSNote(error, kind: .error, surface: .text)
                            }
                        }
                    }

                    LabeledField(L10n.UserDetail.volumeSheetLabelField) {
                        DSTextField(
                            L10n.UserDetail.volumeSheetLabelField,
                            text: $store.volumeLabel,
                            prompt: Text(L10n.UserDetail.volumeSheetLabelPlaceholder),
                            error: sheet.labelError
                        )
                        .autocorrectionDisabled()
                        .submitLabel(.go)
                        .onSubmit { store.send(.volumeSubmitButtonTapped) }
                    }

                    VStack(alignment: .leading, spacing: .space4) {
                        DSFieldLabel(L10n.UserDetail.volumeSheetAccessMode)
                        DSSegmentedControl(
                            options: ShareAccessMode.allCases,
                            selection: $store.volumeAccessMode,
                            label: { $0.title }
                        )
                    }
                }
            }
            .padding(.horizontal, Metrics.volumeSheetSpacing)
            .padding(.vertical, Metrics.volumeSheetSpacing)
        } footer: {
            DSSheetFooter {
                Button(
                    (sheet?.isEditing ?? false)
                        ? L10n.UserDetail.volumeSheetSaveEdit
                        : L10n.UserDetail.volumeSheetSaveNew
                ) {
                    store.send(.volumeSubmitButtonTapped)
                }
                .buttonStyle(.ds(.primary, width: .full, isLoading: sheet?.isSubmitting ?? false))
                .disabled(!(sheet?.isSubmitEnabled ?? false))
            }
        }
        .dsDiscardGuard(isDirty: store.isSheetDirty)
        .task { store.send(.volumeBrowseRequested(nil)) }
    }

    private func listingHeader(_ listing: AdminDirectoryListing) -> some View {
        HStack(spacing: .space8) {
            if let parent = listing.parent {
                Button {
                    store.send(.volumeBrowseRequested(parent))
                } label: {
                    IconKit.back.resizable().scaledToFit()
                        .foregroundStyle(Color.primaryDS)
                        .frame(width: .size12, height: .size12)
                        .dsMinimumHitTarget()
                }
                .buttonStyle(DSPressableButtonStyle())
                .accessibilityLabel(L10n.UserDetail.directoryPickerGoUp)
            }
            Text(listing.current)
                .type(.body3(.semibold), style: .primaryOnSurface)
                .lineLimit(1)
                .truncationMode(.head)
                .leftToRightText()
            if sheet?.browsePhase == .loading {
                Spacer(minLength: .space8)
                DSSpinner(size: .small)
            }
        }
    }

    private func directoryRows(_ listing: AdminDirectoryListing, selectedPath: String) -> some View {
        ForEach(listing.directories) { directory in
            Divider()
            HStack(spacing: .space8) {
                Button {
                    store.send(.volumePathSelected(directory.path))
                } label: {
                    HStack(spacing: .space8) {
                        rowLabel(directory.name)
                        Spacer(minLength: .space8)
                        DSSelectionIndicator(isSelected: selectedPath == directory.path, mark: .radio)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(DSPressableButtonStyle())
                .accessibilityAddTraits(selectedPath == directory.path ? .isSelected : [])
                Button {
                    store.send(.volumeBrowseRequested(directory.path))
                } label: {
                    IconKit.chevronRight.resizable().scaledToFit()
                        .foregroundStyle(Color.tertiaryDS)
                        .frame(width: .size12, height: .size12)
                        .dsMinimumHitTarget()
                }
                .buttonStyle(DSPressableButtonStyle())
                .accessibilityLabel(L10n.UserDetail.directoryPickerOpen(directory.name))
            }
        }
    }

    @ViewBuilder
    private func directoryBrowser(selectedPath: String) -> some View {
        if sheet?.listing == nil, sheet?.browsePhase != .loading, let browseError = sheet?.browsePhase.errorMessage {
            DSNote(browseError, kind: .error)
            Button(L10n.Common.retry) { store.send(.volumeBrowseRequested(nil)) }
                .buttonStyle(.ds(.secondary, width: .full))
        } else {
            directoryCard(selectedPath: selectedPath)
        }
    }

    private func directoryCard(selectedPath: String) -> some View {
        VStack(alignment: .leading, spacing: .space8) {
            if let listing = sheet?.listing {
                listingHeader(listing)
                Button {
                    store.send(.volumePathSelected(listing.current))
                } label: {
                    let isSelected = selectedPath == listing.current
                    HStack(spacing: .space8) {
                        rowLabel(L10n.UserDetail.directoryPickerUseThis)
                        Spacer(minLength: .space8)
                        DSSelectionIndicator(isSelected: isSelected, mark: .radio)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(DSPressableButtonStyle())

                directoryRows(listing, selectedPath: selectedPath)
            } else if sheet?.browsePhase == .loading {
                DSSpinner().frame(maxWidth: .infinity).padding(.vertical, .space8)
            }
        }
        .padding(Metrics.cardPadding)
        .background(RoundedRectangle(cornerRadius: Metrics.cardCornerRadius).fill(Color.backgroundSecondary))
    }

    private func rowLabel(_ text: String) -> some View {
        HStack(spacing: .space8) {
            FolderTile(size: .size24)
            Text(text)
                .type(.body3(.regular), style: .primaryOnSurface)
                .lineLimit(1)
        }
        .padding(.vertical, .space12)
        .contentShape(Rectangle())
    }
}

@MainActor
private func volumeSheetPreview(_ sheet: UserVolumesFeature.VolumeSheetState) -> some View {
    Color.clear.dsSheet(isPresented: .constant(true)) {
        VolumeAssignSheet(
            store: Store(
                initialState: previewDetailState(userID: "u2") { $0.volumes.sheet = sheet }
                    .volumes
            ) {
                UserVolumesFeature()
            } withDependencies: {
                $0.filesClient = .previewValue
            }
        )
    }
}

#Preview("New volume") {
    volumeSheetPreview(UserVolumesFeature.VolumeSheetState(userID: "u2"))
}

#Preview("Editing volume") {
    volumeSheetPreview(UserVolumesFeature.VolumeSheetState(
        userID: "u2",
        editingVolumeID: "v1",
        label: "Media",
        selectedPath: "/mnt/media",
        accessMode: .readonly
    ))
}

#Preview("Reserved label") {
    volumeSheetPreview(UserVolumesFeature.VolumeSheetState(userID: "u2", label: "Share", selectedPath: "/mnt/media"))
}
