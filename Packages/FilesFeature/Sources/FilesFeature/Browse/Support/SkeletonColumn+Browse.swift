import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

extension SkeletonColumn {
    static func browse(width: CGFloat) -> [Self] {
        BrowseTableColumns(width: width).visible.map { column in
            switch column {
            case .name:
                name(minWidth: BrowseTableMetrics.nameColumnCompactWidth)
            case .date:
                Self(
                    id: .date,
                    title: column.title,
                    minWidth: BrowseTableMetrics.dateColumnWidth,
                    isFixed: true,
                    text: { $0.dateModified.formatted() }
                )
            case .size:
                size()
            case .kind:
                Self(
                    id: .kind,
                    title: column.title,
                    minWidth: BrowseTableMetrics.kindColumnWidth,
                    maxWidth: BrowseTableMetrics.kindColumnMaxWidth,
                    isFixed: true,
                    text: { _ in "MMMM" }
                )
            }
        }
    }
}
