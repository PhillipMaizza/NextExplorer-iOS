#if os(iOS)
    import DesignSystem
    import FilesTransfers
    import Localization
    import SwiftUI

    private enum Metrics {
        static let contentSpacing: CGFloat = .space24
        static let sectionSpacing: CGFloat = .space8
        static let rowSpacing: CGFloat = .space12
        static let rowVerticalPadding: CGFloat = .space16
        static let padding: CGFloat = .space24
        static let radioSize: CGFloat = .iconSmall
    }

    private enum SaveTarget: CaseIterable, Hashable {
        case files
        case share

        var title: String {
            self == .files ? L10n.Browse.downloadToFilesApp : L10n.Common.share
        }

        var destination: DeviceSaveDestination {
            self == .files ? .files : .share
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
                VStack(spacing: Metrics.sectionSpacing) {
                    options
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
            }
        }

        private var options: some View {
            VStack(spacing: 0) {
                radioRow(
                    .oneArchive,
                    icon: IconKit.archiveDocument,
                    title: L10n.Browse.downloadOneArchive,
                    subtitle: archiveName
                )
                Divider()
                radioRow(
                    .separateFiles,
                    icon: IconKit.document,
                    title: L10n.Browse.downloadSeparateFiles,
                    subtitle: L10n.Browse.downloadSeparateFilesHint
                )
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

        private func radioRow(
            _ option: BrowseFeature.BulkDownloadChoice,
            icon: Image,
            title: String,
            subtitle: String
        ) -> some View {
            let isSelected = option == choice
            return Button {
                choice = option
            } label: {
                HStack(spacing: Metrics.rowSpacing) {
                    icon
                        .resizable()
                        .scaledToFit()
                        .foregroundStyle(Color.primaryDS)
                        .frame(width: Metrics.radioSize, height: Metrics.radioSize)
                    VStack(alignment: .leading, spacing: .space2) {
                        Text(title)
                            .type(.body1(isSelected ? .semibold : .regular), style: .primaryOnSurface)
                        Text(subtitle)
                            .type(.body3(.regular), style: .secondary)
                    }
                    Spacer()
                    (isSelected ? IconKit.radioSelected : IconKit.radioUnselected)
                        .resizable()
                        .foregroundStyle(isSelected ? Color.accent : Color.secondaryDS)
                        .frame(width: Metrics.radioSize, height: Metrics.radioSize)
                }
                .padding(.vertical, Metrics.rowVerticalPadding)
                .contentShape(Rectangle())
            }
            .buttonStyle(DSPressableButtonStyle())
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .animation(DSMotion.stateFade, value: isSelected)
            .hapticFeedback(.selection, trigger: isSelected)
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
