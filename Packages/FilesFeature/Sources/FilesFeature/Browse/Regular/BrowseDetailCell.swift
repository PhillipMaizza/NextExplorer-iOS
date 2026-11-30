import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct BrowseDetailCell: View {
    let column: BrowseColumn
    let item: FileItem
    var isPersonalSpace = false
    var folderSize: Int64?
    let dateFormat: DateDisplayFormat

    var body: some View {
        Text(text)
            .foregroundStyle(.secondary)
            .lineLimit(1)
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
            item.isDirectory ? L10n.FileInfo.navigationTitleFolder : item.kind.uppercased()
        }
    }
}

#Preview("Detail cells") {
    let item = FileItem(name: "report.pdf", path: "", dateModified: .distantPast, size: 182_000, kind: "pdf")
    HStack(spacing: .space16) {
        ForEach([BrowseColumn.date, .size, .kind], id: \.self) { column in
            BrowseDetailCell(column: column, item: item, dateFormat: .system)
        }
    }
    .padding()
}
