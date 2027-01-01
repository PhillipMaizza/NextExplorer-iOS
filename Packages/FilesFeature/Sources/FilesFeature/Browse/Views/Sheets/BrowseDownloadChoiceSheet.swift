#if os(iOS)
    import DesignSystem
    import FilesTransfers
    import Localization
    import SwiftUI

    private enum Metrics {
        static let contentSpacing: CGFloat = .space24
        static let sectionSpacing: CGFloat = .space8
        static let padding: CGFloat = .space24
    }

    private enum SaveTarget: CaseIterable, Hashable {
        case files
        case share

        var title: String {
            switch self {
            case .files: L10n.Browse.downloadToFilesApp
            case .share: L10n.Common.share
            }
        }

        var destination: DeviceSaveDestination {
            switch self {
            case .files: .files
            case .share: .share
            }
        }
    }

    struct BrowseDownloadChoiceSheet: View {
        let count: Int
        let archiveName: String
        let onSave: (BrowseFeature.BulkDownloadChoice, DeviceSaveDestination) -> Void
        let onCancel: () -> Void

        @State private var choice = BrowseFeature.BulkDownloadChoice.oneArchive
        @State private var target = SaveTarget.files
        @Environment(\.isRegularLayout) private var isRegularLayout

        var body: some View {
            if isRegularLayout {
                regularBody
            } else {
                phoneBody
            }
        }

        private var regularBody: some View {
            FormSheet(
                title: L10n.Browse.downloadAsTitle(count),
                confirmTitle: L10n.Common.download,
                onCancel: onCancel,
                onConfirm: { onSave(choice, target.destination) }
            ) {
                VStack(spacing: .space16) {
                    options
                        .padding(.horizontal, .space16)
                        .regularGroupedRows()
                    FormSheetRow(L10n.Browse.downloadSaveTo) {
                        DSSegmentedControl(
                            L10n.Browse.downloadSaveTo,
                            options: SaveTarget.allCases,
                            selection: $target,
                            isFullWidth: true
                        ) { $0.title }
                    }
                }
                .padding(.bottom, .space8)
            }
        }

        private var options: some View {
            VStack(spacing: 0) {
                DSRadioRow(
                    title: L10n.Browse.downloadOneArchive,
                    subtitle: archiveName,
                    icon: IconKit.archiveDocument,
                    isSelected: choice == .oneArchive
                ) { choice = .oneArchive }
                Divider()
                DSRadioRow(
                    title: L10n.Browse.downloadSeparateFiles,
                    subtitle: L10n.Browse.downloadSeparateFilesHint,
                    icon: IconKit.document,
                    isSelected: choice == .separateFiles
                ) { choice = .separateFiles }
            }
        }

        private var phoneBody: some View {
            DSDynamicHeightSheet {
                VStack(alignment: .leading, spacing: Metrics.contentSpacing) {
                    DSSheetHeader(
                        icon: IconKit.download,
                        title: L10n.Browse.downloadAsTitle(count),
                        closeAccessibilityLabel: L10n.Common.cancel,
                        onClose: onCancel
                    )
                    options
                        .padding(.horizontal, .space16)
                        .dsCard(padding: .zero)
                    VStack(alignment: .leading, spacing: Metrics.sectionSpacing) {
                        DSFieldLabel(L10n.Browse.downloadSaveTo)
                            .accessibilityAddTraits(.isHeader)
                        DSSegmentedControl(
                            L10n.Browse.downloadSaveTo,
                            options: SaveTarget.allCases,
                            selection: $target,
                            isFullWidth: true
                        ) { $0.title }
                    }
                    Button {
                        onSave(choice, target.destination)
                    } label: {
                        DSButtonLabel(L10n.Common.download, icon: IconKit.download)
                    }
                    .buttonStyle(.ds(.primary, size: .large, width: .full))
                }
                .padding(Metrics.padding)
            }
        }
    }

    #Preview {
        Color.clear
            .sheet(isPresented: .constant(true)) {
                BrowseDownloadChoiceSheet(
                    count: 5,
                    archiveName: "Projects.zip",
                    onSave: { _, _ in },
                    onCancel: {}
                )
            }
    }
#endif
