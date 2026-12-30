import AppStorageKeys
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

private enum Constants {
    static let valueLines = 2
    static let factColumns = 2
    static let cardSpacing: CGFloat = .space12
    static let cardPadding: CGFloat = .space16
    static let cardVerticalPadding: CGFloat = .space16
    static let rowVerticalPadding: CGFloat = .space8
    static let rowMinimumGap: CGFloat = .space32
    static let stackedGroupVerticalPadding: CGFloat = .space4
}

/// The body of "Get Info": everything `GET /api/metadata/*` returns, as grouped cards. Shared by
/// the iOS sheet (`FileInfoSheet`) and the Mac inspector (`FileInspector`).
struct FileInfoDetails: View {
    let metadata: FileMetadata
    /// Server disk figures for a directory, when the server reported them.
    var usage: StorageUsage?
    /// Label above value instead of side by side: the narrow Mac inspector column has no room
    /// for both on one line.
    var shouldStackValues = false
    var pendingRows: [String]?

    @Environment(\.screen) private var screen
    @AppStorage(AppStorageKeys.dateDisplayFormat) private var dateFormatRaw = DateDisplayFormat.system.rawValue
    @AppStorage(AppStorageKeys.includeTimeInDates) private var shouldIncludeTime = false

    private var dateFormat: DateDisplayFormat {
        DateDisplayFormat(rawValue: dateFormatRaw) ?? .system
    }

    private static let durationFormatter: DateComponentsFormatter = {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute, .second]
        formatter.unitsStyle = .positional
        formatter.zeroFormattingBehavior = .dropLeading
        return formatter
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: Constants.cardSpacing) {
            switch layout {
            case .facts:
                facts
            case .phone:
                factsCard {
                    row(L10n.FileInfo.rowKind, kindTitle(for: metadata))
                    if !metadata.isDirectory {
                        row(sizeOrLocation.0, sizeOrLocation.1)
                    }
                    ForEach(metadata.knownDates, id: \.title) { row($0.title, formatted($0.date)) }
                }
            case .rows:
                card {
                    row(L10n.FileInfo.rowKind, kindTitle(for: metadata))
                    if metadata.directory == nil {
                        row(L10n.FileInfo.rowSize, FileSizeFormat.string(metadata.size))
                    }
                    row(L10n.FileInfo.rowLocation, location)
                    ForEach(metadata.knownDates, id: \.title) { row($0.title, formatted($0.date)) }
                }
            }

            if let directory = metadata.directory {
                factsCard {
                    row(L10n.FileInfo.rowFiles, atLeast(directory.fileCount.formatted(), in: directory))
                    row(L10n.FileInfo.rowFolders, atLeast(directory.dirCount.formatted(), in: directory))
                    row(
                        L10n.FileInfo.rowTotalSize,
                        atLeast(FileSizeFormat.string(directory.totalSize), in: directory)
                    )
                    if directory.isTruncated {
                        Text(L10n.FileInfo.partialScan)
                            .type(.body3(.regular), style: .secondary)
                            .padding(.top, .space4)
                    }
                }
            }

            if let pendingRows, !pendingRows.isEmpty {
                factsCard {
                    ForEach(pendingRows, id: \.self) { row($0, $0) }
                }
                .skeletonPage()
            }

            if let usage, usage.isMeaningful {
                factsCard {
                    VStack(alignment: .leading, spacing: .space8) {
                        DSFieldLabel(L10n.FileInfo.sectionServerDisk)
                        DSUsageBar(fraction: usage.fraction)
                            .padding(.vertical, .space4)
                        Text(L10n.FileInfo.diskFreeOf(
                            FileSizeFormat.string(usage.free),
                            FileSizeFormat.string(usage.capacity)
                        ))
                        .type(.body3(.regular), style: .secondary)
                    }
                }
            }

            if let image = metadata.image {
                mediaCard(L10n.FileInfo.sectionPhoto) {
                    if let width = image.width, let height = image.height {
                        row(L10n.FileInfo.rowDimensions, "\(width) × \(height)")
                    }
                    if let make = image.cameraMake, let model = image.cameraModel {
                        row(L10n.FileInfo.rowCamera, "\(make) \(model)")
                    } else if let model = image.cameraModel {
                        row(L10n.FileInfo.rowCamera, model)
                    }
                    if let lensModel = image.lensModel {
                        row(L10n.FileInfo.rowLens, lensModel)
                    }
                    if let dateTaken = image.dateTaken {
                        row(
                            L10n.FileInfo.rowDateTaken,
                            dateFormat.string(from: dateTaken, includeTime: shouldIncludeTime)
                        )
                    }
                    if let gps = image.gps {
                        coordinates(gps)
                    }
                }
            }

            if let video = metadata.video {
                mediaCard(L10n.FileInfo.sectionVideo) {
                    if let width = video.width, let height = video.height {
                        row(L10n.FileInfo.rowDimensions, "\(width) × \(height)")
                    }
                    if let duration = video.duration {
                        row(L10n.FileInfo.rowDuration, Self.durationFormatter.string(from: duration) ?? "-")
                    }
                }
            }
        }
    }

    private func redaction(of label: String) -> RedactionReasons {
        pendingRows != nil && [L10n.FileInfo.rowCreated, L10n.FileInfo.rowDateCreated].contains(label)
            ? .placeholder
            : []
    }

    private func atLeast(_ value: String, in directory: FileMetadata.DirectorySummary) -> String {
        directory.isTruncated ? value + "+" : value
    }

    @ViewBuilder
    private func coordinates(_ gps: FileMetadata.ImageMetadata.GPSCoordinate) -> some View {
        let text = String(format: "%.4f, %.4f", gps.lat, gps.lon)
        if let map = URL(string: "https://maps.apple.com/?ll=\(gps.lat),\(gps.lon)") {
            Link(destination: map) {
                row(L10n.FileInfo.rowCoordinates, text, valueColor: .accentText)
            }
        } else {
            row(L10n.FileInfo.rowCoordinates, text)
        }
    }

    private var location: String {
        InspectorLocation.trail(parent: (metadata.path as NSString).deletingLastPathComponent)
    }

    private var sizeOrLocation: (String, String) {
        metadata.directory == nil
            ? (L10n.FileInfo.rowSize, FileSizeFormat.string(metadata.size))
            : (L10n.FileInfo.rowLocation, location)
    }

    private enum Layout { case facts, phone, rows }

    private var layout: Layout {
        #if os(iOS)
            if shouldStackValues { return .rows }
            return screen.isRegular ? .facts : .phone
        #else
            return .rows
        #endif
    }

    private func stackedValue(
        _ label: String,
        _ value: String,
        labelTrait: Typography.Trait = .regular
    ) -> some View {
        VStack(alignment: .leading, spacing: .space2) {
            Text(label)
                .type(.body3(labelTrait), style: .secondary)
            Text(value)
                .type(.body2(.regular), style: .primaryOnSurface)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Constants.rowVerticalPadding / 2)
    }

    private func formatted(_ date: Date) -> String {
        dateFormat.string(from: date, includeTime: shouldIncludeTime)
    }

    private var facts: some View {
        let values = factValues
        return Grid(horizontalSpacing: Constants.cardSpacing, verticalSpacing: Constants.cardSpacing) {
            ForEach(Array(stride(from: 0, to: values.count, by: Constants.factColumns)), id: \.self) { start in
                GridRow {
                    let row = values[start...].prefix(Constants.factColumns)
                    ForEach(row, id: \.0) {
                        fact($0.0, $0.1)
                            .gridCellColumns(Constants.factColumns / row.count)
                    }
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var factValues: [(String, String)] {
        [(L10n.FileInfo.rowKind, FileItem.kindTitle(for: metadata.kind, isDirectory: metadata.isDirectory))]
            + (metadata.directory == nil && !metadata.isDirectory
                ? [(L10n.FileInfo.rowSize, FileSizeFormat.string(metadata.size))]
                : [])
                + [(L10n.FileInfo.rowWhere, location)]
                + metadata.knownDates.map { ($0.shortTitle, formatted($0.date)) }
    }

    private func fact(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: .space2) {
            Text(label)
                .type(.body3(.regular), style: .secondary)
            Text(value)
                .type(.body2(.semibold), style: .primaryOnSurface)
                .lineLimit(Constants.valueLines)
                .truncationMode(.middle)
        }
        .redacted(reason: redaction(of: label))
        .accessibilityHidden(!redaction(of: label).isEmpty)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(Constants.cardPadding)
        .background(Color.backgroundSecondary, in: RoundedRectangle(cornerRadius: .radiusCard))
    }

    @ViewBuilder
    private func factsCard(@ViewBuilder _ content: () -> some View) -> some View {
        if layout == .phone {
            DSFactCard(content: content)
        } else {
            card(content)
        }
    }

    @ViewBuilder
    private func mediaCard(_ title: String, @ViewBuilder _ content: () -> some View) -> some View {
        if layout == .phone {
            VStack(alignment: .leading, spacing: .space8) {
                DSFieldLabel(title)
                    .cardTitleEdge()
                    .accessibilityAddTraits(.isHeader)
                factsCard(content)
            }
            .padding(.top, .space8)
        } else {
            factsCard(content)
        }
    }

    /// A grouped card; in the stacked Mac panel, a plain group flush with the panel's header,
    /// since the panel already has the card's fill.
    @ViewBuilder
    private func card(@ViewBuilder _ content: () -> some View) -> some View {
        if shouldStackValues {
            VStack(alignment: .leading, spacing: .space8) {
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, Constants.stackedGroupVerticalPadding)
        } else {
            VStack(alignment: .leading, spacing: .space8) {
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Constants.cardPadding)
            .padding(.vertical, Constants.cardVerticalPadding)
            .background(Color.backgroundSecondary, in: RoundedRectangle(cornerRadius: .radiusCard))
        }
    }

    private func kindTitle(for metadata: FileMetadata) -> String {
        metadata.isDirectory
            ? L10n.FileInfo.navigationTitleFolder
            : FileKindName.title(metadata.kind)
    }

    @ViewBuilder
    private func row(_ label: String, _ value: String, valueColor: Color = .primaryDS) -> some View {
        if shouldStackValues {
            stackedValue(label, value, labelTrait: .semibold)
        } else if layout == .phone {
            DSFactRow(label, value, style: .custom(valueColor))
                .redacted(reason: redaction(of: label))
                .accessibilityHidden(!redaction(of: label).isEmpty)
        } else {
            sideBySideRow(label, value, valueColor: valueColor)
        }
    }

    private func sideBySideRow(_ label: String, _ value: String, valueColor: Color) -> some View {
        HStack(spacing: Constants.rowMinimumGap) {
            Text(label)
                .type(.body2(.regular), style: .secondary)
                .fixedSize(horizontal: true, vertical: false)
            Spacer(minLength: Constants.rowMinimumGap)
            Text(value)
                .type(.body2(.regular))
                .foregroundStyle(valueColor)
                .multilineTextAlignment(.trailing)
                .lineLimit(Constants.valueLines)
        }
        .padding(.vertical, Constants.rowVerticalPadding)
    }
}

#Preview("File") {
    ScrollView {
        FileInfoDetails(metadata: FileMetadata(
            path: "Docs/report.pdf",
            name: SampleName.reportPDF,
            kind: "pdf",
            size: 2_400_000,
            dateModified: Date(),
            dateCreated: Date().addingTimeInterval(-86_400 * 7)
        ))
        .padding()
    }
}

#Preview("Location in the grid") {
    FileInfoDetails(metadata: FileMetadata(
        path: "Projects/Website/Assets/Images/Header/budget.xlsx",
        name: "budget.xlsx",
        kind: "xlsx",
        size: 2_400_000,
        dateModified: Date(),
        dateCreated: FileItem.unknownDate
    ))
    .padding()
}

#Preview("Folder with disk usage") {
    let sample = FolderInfoSample(
        name: SampleName.media,
        usedBytes: 41 * Int64(ByteSize.gibibyte),
        fileCount: 1_200,
        dirCount: 60,
        isTruncated: true
    )
    return ScrollView {
        FileInfoDetails(metadata: sample.metadata, usage: sample.usage)
            .padding()
    }
}
