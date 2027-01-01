import AppStorageKeys
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI
import UniformTypeIdentifiers

private enum Constants {
    static let valueLines = 2
    static let cardSpacing: CGFloat = .space12
    static let cardPadding: CGFloat = .space16
    static let firstColumnShare: CGFloat = 0.4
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
                if metadata.directory == nil {
                    card { row(L10n.FileInfo.rowLocation, location) }
                }
            case .phone:
                card {
                    if metadata.isDirectory {
                        stackedValue(L10n.FileInfo.rowKind, kindTitle(for: metadata))
                    } else {
                        stackedPair((L10n.FileInfo.rowKind, kindTitle(for: metadata)), sizeOrLocation)
                    }
                    phoneDates
                }
            case .rows:
                card {
                    row(L10n.FileInfo.rowKind, kindTitle(for: metadata))
                    if metadata.directory == nil {
                        row(L10n.FileInfo.rowSize, FileSizeFormat.string(metadata.size))
                    }
                    row(L10n.FileInfo.rowLocation, location)
                    row(L10n.FileInfo.rowDateModified, formatted(metadata.dateModified))
                    row(L10n.FileInfo.rowDateCreated, formatted(metadata.dateCreated))
                }
            }

            if let directory = metadata.directory {
                card {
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

            if let usage, usage.isMeaningful {
                card {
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

            if let image = metadata.image {
                card {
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
                card {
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

    private func atLeast(_ value: String, in directory: FileMetadata.DirectorySummary) -> String {
        directory.isTruncated ? value + "+" : value
    }

    @ViewBuilder
    private var phoneDates: some View {
        let dates = [
            (L10n.FileInfo.rowDateModified, metadata.dateModified),
            (L10n.FileInfo.rowDateCreated, metadata.dateCreated),
        ].filter { $0.1 != FileItem.unknownDate }
        if let first = dates.first, let last = dates.last {
            Divider()
            if dates.count == 1 {
                stackedValue(first.0, formatted(first.1))
            } else {
                stackedPair((first.0, formatted(first.1)), (last.0, formatted(last.1)))
            }
        }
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

    private func stackedPair(_ first: (String, String), _ second: (String, String)) -> some View {
        InfoColumnsLayout(firstShare: Constants.firstColumnShare, spacing: Constants.cardPadding) {
            stackedValue(first.0, first.1)
            Color.secondaryDS.opacity(.opacityFaint).frame(width: .borderWidthHairline)
            stackedValue(second.0, second.1)
        }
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
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: Constants.cardSpacing), count: 2),
            spacing: Constants.cardSpacing
        ) {
            fact(L10n.FileInfo.rowKind, kindTitle(for: metadata))
            fact(sizeOrLocation.0, sizeOrLocation.1)
            fact(L10n.FileInfo.rowDateModified, formatted(metadata.dateModified))
            fact(L10n.FileInfo.rowDateCreated, formatted(metadata.dateCreated))
        }
    }

    private func fact(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: .space2) {
            Text(label)
                .type(.body3(.regular), style: .secondary)
            Text(value)
                .type(.body2(.semibold), style: .primaryOnSurface)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Constants.cardPadding)
        .background(Color.backgroundSecondary, in: RoundedRectangle(cornerRadius: .radiusCard))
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
            : UTType(filenameExtension: metadata.kind).flatMap(\.localizedDescription) ?? metadata.kind.uppercased()
    }

    @ViewBuilder
    private func row(_ label: String, _ value: String, valueColor: Color = .primaryDS) -> some View {
        if shouldStackValues {
            stackedValue(label, value, labelTrait: .semibold)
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
