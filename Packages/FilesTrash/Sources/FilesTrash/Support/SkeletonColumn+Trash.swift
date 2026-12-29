import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

extension SkeletonColumn {
    static func trash(width: CGFloat) -> [Self] {
        let fit = TrashSortOption.fit(width: width, sortedBy: .deletedOn)
        return TrashSortOption.displayOrder.filter { $0 == .name || fit.shows($0) }.map { column in
            switch column {
            case .name:
                name(minWidth: TrashColumnMetrics.nameColumnMinWidth)
            case .location:
                Self(
                    id: .location,
                    title: column.title,
                    minWidth: TrashColumnMetrics.locationColumnMinWidth,
                    isFixed: false,
                    text: { _ in locationText }
                )
            case .deletedBy:
                Self(
                    id: .deletedBy,
                    title: column.title,
                    minWidth: TrashColumnMetrics.deletedByColumnWidth,
                    isFixed: false,
                    text: { _ in "MMMMMM" }
                )
            case .deletedOn:
                fixed(.deletedOn, column.title, TrashColumnMetrics.dateColumnWidth) {
                    $0.dateModified.formatted(date: .abbreviated, time: .omitted)
                }
            case .removed:
                fixed(.removed, column.tableTitle, TrashColumnMetrics.removedColumnWidth) { _ in "MM" }
            case .size:
                size()
            }
        }
    }
}
