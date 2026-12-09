#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FolderPickerFeature
    import Localization
    import SwiftUI

    private enum Metrics {
        static let tileSize: CGFloat = .size24
        static let rowHeight: CGFloat = .size40
        static let rowPadding: CGFloat = .space16
        static let rowContent = tileSize + 2 * rowPadding
        static let scrollHintRows: CGFloat = 3.5
        static let destinationTile: CGFloat = .size36
    }

    /// The upload review as a Mac sheet: where the files go and their total size, the files in a
    /// card (each with its remove button) with Add more files at its foot, then Cancel and Upload.
    struct MacUploadReviewSheet: View {
        let store: StoreOf<UploadReviewFeature>
        let title: String
        let isServerConnectionInsecure: Bool
        let onAddFiles: () -> Void

        private var filesStack: AnyView? {
            store.files.isEmpty ? nil : AnyView(PickerItemStack(items: store.files.map(\.pickerItem)))
        }

        var body: some View {
            FormSheet(
                title: title,
                titleAccessory: filesStack,
                confirmTitle: L10n.Uploads.reviewUploadButton,
                isConfirmEnabled: store.canUpload,
                errorMessage: store.isShowingStagingFailure ? L10n.Uploads.stagingFailed : nil,
                footnote: L10n.Uploads.reviewTotal(FileSizeFormat.string(store.totalSize)),
                layout: .stacked,
                onCancel: { store.send(.cancelTapped) },
                onConfirm: { store.send(.uploadTapped) }
            ) {
                destinationCard
                filesBox
            } below: {
                if isServerConnectionInsecure {
                    hint(L10n.Uploads.reviewInsecureNetworkNotice)
                }
                if store.skippedCount > 0 {
                    DSNote(L10n.Uploads.stagingSkipped(store.skippedCount), kind: .warning, surface: .plain)
                        .regularDialogReveal()
                }
            }
        }

        private var destinationCard: some View {
            HStack(spacing: .space12) {
                if store.hasDestination {
                    ItemTile(kind: "", isDirectory: true, size: Metrics.destinationTile)
                }
                VStack(alignment: .leading, spacing: .space2) {
                    Text(store.hasDestination
                        ? PersonalSpace.folderTitle(store.destination)
                        : L10n.Uploads.reviewChooseFolder)
                        .type(.body2(.semibold), style: store.hasDestination ? .primaryOnSurface : .secondary)
                        .lineLimit(1)
                    Text(store.hasDestination
                        ? PersonalSpace.trail(store.destination)
                        : L10n.Uploads.reviewPickFolderHint)
                        .type(.body3(.regular), style: .secondary)
                        .lineLimit(1)
                        .truncationMode(.head)
                }
                Spacer(minLength: .space8)
                Button(store.hasDestination ? L10n.Common.change : L10n.MacSettings.choose) { store.send(.pathTapped) }
                    .buttonStyle(.regularDS(store.hasDestination ? .outline : .primary, size: .small))
            }
            .padding(.space12)
            .background(Color.regularRow, in: RoundedRectangle(cornerRadius: .radiusControl, style: .continuous))
            .animation(DSMotion.stateFade, value: store.hasDestination)
        }

        private var filesBox: some View {
            let rows = store.files.count + (store.isPreparing ? 1 : 0)
            return VStack(spacing: .zero) {
                ScrollView {
                    LazyVStack(spacing: .zero) {
                        ForEach(Array(store.files.enumerated()), id: \.element.id) { index, file in
                            if index > 0 {
                                Divider().padding(.horizontal, .space12)
                            }
                            fileRow(file)
                        }
                        if store.isPreparing {
                            if !store.files.isEmpty {
                                Divider().padding(.horizontal, .space12)
                            }
                            HStack(spacing: .space8) {
                                DSSpinner(size: .small)
                                Text(L10n.Uploads.reviewPreparing(store.preparingCount))
                                    .type(.body2(.regular), style: .secondary)
                                Spacer(minLength: .zero)
                            }
                            .frame(minHeight: Metrics.rowContent)
                            .regularListRow(isSelected: false)
                            .regularDialogReveal()
                        }
                    }
                    .animation(DSMotion.stateFade, value: store.files.count)
                }
                .frame(height: min(
                    CGFloat(rows) * Metrics.rowContent + CGFloat(max(rows - 1, 0)),
                    Metrics.rowContent * Metrics.scrollHintRows
                ))
                if rows > 0 {
                    Divider().padding(.horizontal, .space12)
                }
                Button(action: onAddFiles) {
                    Label { Text(L10n.Uploads.reviewAddMore) } icon: { IconKit.plus }
                        .frame(maxWidth: .infinity, minHeight: Metrics.rowContent, alignment: .leading)
                }
                .buttonStyle(.regularDS(.tertiary, size: .small))
                .padding(.horizontal, .space12)
                .disabled(store.isPreparing)
            }
            .background(Color.regularRow, in: RoundedRectangle(cornerRadius: .radiusControl, style: .continuous))
        }

        private func fileRow(_ file: PickedFile) -> some View {
            HStack(spacing: .space8) {
                ItemTile(
                    kind: (file.fileName as NSString).pathExtension.lowercased(),
                    isDirectory: false,
                    size: Metrics.tileSize
                )
                Text(file.fileName)
                    .type(.body2(.regular))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: .space8)
                Text(FileSizeFormat.string(file.size))
                    .type(.body3(.regular), style: .secondary)
                    .monospacedDigit()
                DSIconButton(IconKit.close, label: L10n.Common.remove, size: .tiny, tint: .secondaryDS) {
                    store.send(.removeFileTapped(id: file.id), animation: DSMotion.listDiff)
                }
            }
            .foregroundStyle(Color.regularChromeText)
            .padding(.vertical, Metrics.rowPadding)
            .frame(minHeight: Metrics.rowHeight)
            .regularListRow(isSelected: false)
        }

        private func hint(_ text: String) -> some View {
            Text(text)
                .type(.body3(.regular), style: .secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @MainActor
    private func uploadReviewPreview(_ state: UploadReviewFeature.State, isInsecure: Bool = false) -> some View {
        MacUploadReviewSheet(
            store: Store(initialState: state) { UploadReviewFeature() },
            title: "Upload 3 files",
            isServerConnectionInsecure: isInsecure,
            onAddFiles: {}
        )
    }

    #Preview("Ready") {
        uploadReviewPreview(UploadReviewFeature.State(
            serverURL: SampleServer.cloudURL,
            files: [
                PickedFile(
                    fileURL: URL(fileURLWithPath: "/tmp/beach.jpg"),
                    fileName: SampleName.beachJPG,
                    size: 2_400_000
                ),
                PickedFile(
                    fileURL: URL(fileURLWithPath: "/tmp/itinerary.pdf"),
                    fileName: "itinerary.pdf",
                    size: 180_000
                ),
            ],
            startingDestination: "Documents/Trips"
        ))
    }

    #Preview("Preparing") {
        uploadReviewPreview(UploadReviewFeature.State(
            serverURL: SampleServer.cloudURL,
            startingDestination: "",
            preparingCount: 3
        ))
    }

    #Preview("Insecure server") {
        uploadReviewPreview(UploadReviewFeature.State(
            serverURL: URL(string: "http://192.168.1.10") ?? URL(fileURLWithPath: "/"),
            files: [PickedFile(
                fileURL: URL(fileURLWithPath: "/tmp/notes.txt"),
                fileName: SampleName.notesText,
                size: 1_200
            )],
            startingDestination: SampleName.documents
        ), isInsecure: true)
    }
#endif
