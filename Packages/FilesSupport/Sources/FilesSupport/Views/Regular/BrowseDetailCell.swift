import CoreModels
import DesignSystem
import Localization
import SwiftUI

public struct BrowseDetailCell: View {
    let column: BrowseColumn
    let item: FileItem
    var isPersonalSpace = false
    var folderSize: Int64?
    let dateFormat: DateDisplayFormat

    public init(
        column: BrowseColumn,
        item: FileItem,
        isPersonalSpace: Bool = false,
        folderSize: Int64? = nil,
        dateFormat: DateDisplayFormat
    ) {
        self.column = column
        self.item = item
        self.isPersonalSpace = isPersonalSpace
        self.folderSize = folderSize
        self.dateFormat = dateFormat
    }

    public var body: some View {
        Text(text)
            .foregroundStyle(.tableDetail)
            .lineLimit(1)
            .minimumScaleFactor(RegularTableMetrics.textMinimumScale)
            .monospacedDigit()
    }

    private var text: String {
        switch column {
        case .name:
            item.name
        case .date:
            isPersonalSpace || !item.hasKnownDate
                ? L10n.Browse.noValue
                : dateFormat.tableString(from: item.dateModified, now: .now)
        case .size:
            FileSizeFormat.string(for: item, folderSize: folderSize)
        case .kind:
            item.kindTitle
        }
    }
}

#Preview("Detail cells") {
    let item = FileItem(name: SampleName.reportPDF, path: "", dateModified: .distantPast, size: 182_000, kind: "pdf")
    HStack(spacing: .space16) {
        ForEach([BrowseColumn.date, .size, .kind], id: \.self) { column in
            BrowseDetailCell(column: column, item: item, dateFormat: .system)
        }
    }
    .padding()
}
