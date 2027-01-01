import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSettings
import FilesSupport
import FolderPickerFeature
import Foundation
import Localization
import PhotosUI
import SampleData
import SwiftUI

private enum Constants {
    static let contentSpacing: CGFloat = .space24
    static let listSpacing: CGFloat = .space16
    static let cellVerticalPadding: CGFloat = .space16
    static let cellHorizontalPadding: CGFloat = .space16
    static let rowSpacing: CGFloat = .space12
    static let horizontalPadding: CGFloat = .space24
    static let verticalPadding: CGFloat = .space24
}

public struct UploadReviewView<Preview: View, Rename: View>: View {
    @Bindable var store: StoreOf<UploadReviewFeature>
    let preview: ([URL], [String], Int, @escaping () -> Void) -> Preview
    let rename: (PickedFile, @escaping (String) -> Void, @escaping () -> Void) -> Rename

    @State private var photosSelection: [PhotosPickerItem] = []
    @Environment(\.isRegularLayout) private var isRegularLayout

    public init(
        store: StoreOf<UploadReviewFeature>,
        @ViewBuilder preview: @escaping ([URL], [String], Int, @escaping () -> Void) -> Preview,
        @ViewBuilder rename: @escaping (PickedFile, @escaping (String) -> Void, @escaping () -> Void) -> Rename
    ) {
        self.store = store
        self.preview = preview
        self.rename = rename
    }

    private func rowIcon(_ image: Image) -> some View {
        image
            .resizable()
            .scaledToFit()
            .foregroundStyle(Color.secondaryDS)
            .frame(width: .size16, height: .size16)
    }

    /// "Add more files": opens the same camera / Photos / Files menu the browse `+` uses,
    /// streaming the new pick into this same sheet. An outlined DS button that sits
    /// in the bottom bar below Upload (not a list cell, which would clip its border). Disabled
    /// mid preparation so two picks can't overlap.
    private var addMoreButton: some View {
        UploadSourceMenu(
            label: { DSButtonLabel(L10n.Uploads.reviewAddMore, icon: IconKit.plus) },
            picker: $store.picker.sending(\.pickerChanged)
        )
        .menuStyle(.button)
        .buttonStyle(.ds(.secondary, width: .full))
        .disabled(store.isPreparing)
    }

    /// What stays put while the file list scrolls: the title with the total size, the destination
    /// and the same name note.
    private var pinnedHeader: some View {
        VStack(alignment: .leading, spacing: Constants.contentSpacing) {
            DSSheetHeader(
                icon: IconKit.upload,
                title: store.title,
                closeAccessibilityLabel: L10n.Common.close,
                onClose: { store.send(.cancelButtonTapped) }
            )
            VStack(alignment: .leading, spacing: Constants.listSpacing) {
                pathRow
                if !store.duplicateFileIDs.isEmpty {
                    DSNote(L10n.Uploads.reviewSameNameNote, kind: .warning)
                }
            }
        }
        .padding(.horizontal, Constants.horizontalPadding)
        .padding(.top, Constants.verticalPadding)
        .padding(.bottom, Constants.listSpacing)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The file list and its notes: the scrolling part of the sheet.
    private var content: some View {
        VStack(alignment: .leading, spacing: Constants.contentSpacing) {
            if store.isServerConnectionInsecure {
                DSNote(L10n.Uploads.reviewInsecureNetworkNotice, kind: .warning)
            }
            if store.skippedCount > 0, !store.files.isEmpty {
                DSNote(L10n.Uploads.stagingSkipped(store.skippedCount), kind: .warning)
            }
            filesSection
        }
        .padding(.horizontal, Constants.horizontalPadding)
        .padding(.bottom, Constants.contentSpacing)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Pinned below the scrolling list so Upload is always reachable, however many files.
    private var footer: some View {
        DSSheetFooter {
            VStack(spacing: Constants.rowSpacing) {
                HStack {
                    Text(store.countSummary).type(.body3(.regular), style: .secondary)
                    Spacer()
                    Text(FileSizeFormat.string(store.totalSize)).type(.body3(.regular), style: .secondary)
                }
                Button {
                    store.send(.uploadButtonTapped)
                } label: {
                    DSButtonLabel(L10n.Uploads.reviewUploadButton, icon: IconKit.upload)
                }
                .buttonStyle(.ds(.primary, width: .full, isLoading: store.isPreparing))
                .disabled(!store.canUpload)
                addMoreButton
            }
        }
    }

    private func infoRow(@ViewBuilder content: () -> some View) -> some View {
        HStack(spacing: Constants.rowSpacing, content: content)
            .contentShape(Rectangle())
    }

    private var destinationName: String {
        store.hasDestination ? (store.destination as NSString).lastPathComponent : L10n.Uploads.reviewChooseFolder
    }

    private var pathRow: some View {
        Button { store.send(.pathButtonTapped) } label: {
            infoRow {
                rowIcon(IconKit.folder)
                Text(destinationName)
                    .type(.body2(.semibold), style: store.hasDestination ? .primaryOnSurface : .secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: Constants.rowSpacing)
                if store.hasDestination {
                    Text(L10n.Common.change)
                        .type(.body2(.regular), style: .secondary)
                        .fixedSize()
                }
                DSChevron()
            }
        }
        .buttonStyle(DSPressableButtonStyle())
        .accessibilityLabel(L10n.Uploads.reviewSectionPath)
        .accessibilityValue(destinationName)
        .tint(.primaryDS)
        .padding(.vertical, Constants.cellVerticalPadding)
        .padding(.horizontal, Constants.cellHorizontalPadding)
        .frame(maxWidth: .infinity)
        .background(Color.backgroundSecondary, in: RoundedRectangle(cornerRadius: .radiusCard))
    }

    @ViewBuilder
    private var filesSection: some View {
        if !store.isEmpty {
            VStack(alignment: .leading, spacing: .zero) {
                ForEach(Array(store.files.enumerated()), id: \.element.id) { index, file in
                    if index > 0 {
                        rowDivider
                    }
                    UploadFileRow(
                        file: file,
                        isDuplicate: store.duplicateFileIDs.contains(file.id),
                        onPreview: { store.send(.previewChanged(file.id)) },
                        onRename: { store.send(.renameChanged(file)) },
                        onRemove: { store.send(.removeFileButtonTapped(id: file.id), animation: DSMotion.listDiff) }
                    )
                }
                if store.isPreparing {
                    if !store.files.isEmpty {
                        rowDivider
                    }
                    HStack(spacing: Constants.rowSpacing) {
                        DSSpinner()
                        Text(L10n.Uploads.reviewPreparing(store.preparingCount))
                            .type(.body3(.regular), style: .secondary)
                    }
                    .frame(minHeight: .size72)
                }
            }
            .padding(.horizontal, Constants.cellHorizontalPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.backgroundSecondary, in: RoundedRectangle(cornerRadius: .radiusCard))
        }
        if store.isShowingStagingFailure {
            DSNote(L10n.Uploads.stagingFailed, kind: .error)
        }
    }

    private var rowDivider: some View {
        Divider().padding(.leading, .size40 + Constants.rowSpacing)
    }

    @ViewBuilder
    private var sheetBody: some View {
        #if os(macOS)
            regularSheet
        #else
            if isRegularLayout {
                regularSheet
            } else {
                // The sheet fits its content but never exceeds this fraction of the screen: past that
                // the file list scrolls and `.large` is a drag away.
                DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction) {
                    content
                } header: {
                    pinnedHeader
                } footer: {
                    footer
                }
            }
        #endif
    }

    private var regularSheet: some View {
        RegularUploadReviewSheet(
            store: store,
            onAddFiles: { store.send(.pickerChanged(.files)) }
        )
    }

    private var isPreviewing: Binding<Bool> {
        Binding(
            get: { store.previewedFileID != nil },
            set: {
                if !$0 {
                    store.send(.previewChanged(nil))
                }
            }
        )
    }

    public var body: some View {
        sheetBody
            .task {
                #if os(macOS)
                    let asksForFolderFirst = true
                #else
                    let asksForFolderFirst = isRegularLayout
                #endif
                if asksForFolderFirst, !store.hasDestination, store.folderPicker == nil {
                    store.send(.pathButtonTapped)
                }
            }
            .interactiveDismissDisabled(!store.files.isEmpty || store.isPreparing)
            .dsAlert(isShown: store.isConfirmingCancel) {
                DSAlertSheet(
                    icon: .delete,
                    title: L10n.Uploads.discardTitle,
                    message: L10n.Uploads.discardMessage,
                    confirmTitle: L10n.Uploads.discardConfirm,
                    dismissTitle: L10n.Dialog.keepFiles,
                    role: .destructive,
                    onConfirm: { store.send(.confirmCancelButtonTapped) },
                    onDismiss: { store.send(.cancelConfirmationDismissed) }
                )
            }
            .dsSheet(item: $store.renamingFile.sending(\.renameChanged)) { file in
                rename(
                    file,
                    { store.send(.renameConfirmed($0)) },
                    { store.send(.renameChanged(nil)) }
                )
            }
            .sheet(item: $store.scope(state: \.folderPicker, action: \.folderPicker)) { pickerStore in
                DestinationPickerView(store: pickerStore)
            }
            .fullScreenCover(isPresented: isPreviewing) {
                preview(
                    store.files.map(\.fileURL),
                    store.files.map(\.fileName),
                    store.files.firstIndex(where: { $0.id == store.previewedFileID }) ?? 0
                ) { store.send(.previewChanged(nil)) }
            }
            .modifier(UploadPickers(
                picker: $store.picker.sending(\.pickerChanged),
                photosSelection: $photosSelection,
                onDocumentsPicked: { urls in
                    guard !urls.isEmpty else { return }
                    store.send(.stage(.documents(urls)))
                },
                onPhotosPicked: { items in
                    guard !items.isEmpty else { return }
                    store.send(.stage(.photos(items)))
                    photosSelection = []
                },
                onCameraCaptured: { url in
                    store.send(.stage(.camera(url)))
                }
            ))
    }
}

private func previewFile(_ name: String, size: Int64) -> PickedFile {
    PickedFile(fileURL: URL(fileURLWithPath: "/tmp/\(name)"), fileName: name, size: size)
}

#Preview("Ready") {
    Color.clear.sheet(isPresented: .constant(true)) {
        UploadReviewView(
            store: Store(
                initialState: UploadReviewFeature.State(
                    serverURL: SampleServer.exampleURL,
                    files: [
                        previewFile(SampleName.beachJPG, size: 2_400_000),
                        previewFile("itinerary.pdf", size: 180_000),
                        previewFile(SampleName.notesText, size: 1_200),
                    ],
                    startingDestination: "Documents/Trips"
                )
            ) { UploadReviewFeature() }
        ) { _, _, _, _ in
            EmptyView()
        } rename: { _, _, _ in
            EmptyView()
        }
    }
}

#Preview("Preparing") {
    Color.clear.sheet(isPresented: .constant(true)) {
        UploadReviewView(
            store: Store(
                initialState: UploadReviewFeature.State(
                    serverURL: SampleServer.exampleURL,
                    startingDestination: "",
                    preparingCount: 3
                )
            ) { UploadReviewFeature() }
        ) { _, _, _, _ in
            EmptyView()
        } rename: { _, _, _ in
            EmptyView()
        }
    }
}

#Preview("All failed") {
    Color.clear.sheet(isPresented: .constant(true)) {
        UploadReviewView(
            store: Store(
                initialState: {
                    var state = UploadReviewFeature.State(
                        serverURL: SampleServer.exampleURL,
                        startingDestination: SampleName.documents
                    )
                    state.staging = .failed
                    return state
                }()
            ) { UploadReviewFeature() }
        ) { _, _, _, _ in
            EmptyView()
        } rename: { _, _, _ in
            EmptyView()
        }
    }
}

#Preview("HTTP server notice") {
    Color.clear.sheet(isPresented: .constant(true)) {
        UploadReviewView(
            store: Store(
                initialState: UploadReviewFeature.State(
                    serverURL: URL(string: "http://192.168.1.50:3000")!,
                    files: [
                        previewFile(SampleName.beachJPG, size: 2_400_000),
                        previewFile(SampleName.notesText, size: 1_200),
                    ],
                    startingDestination: "Documents/Trips"
                )
            ) { UploadReviewFeature() }
        ) { _, _, _, _ in
            EmptyView()
        } rename: { _, _, _ in
            EmptyView()
        }
    }
}
